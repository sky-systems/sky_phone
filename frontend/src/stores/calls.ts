import { defineStore } from 'pinia'
import { onScopeDispose, ref, watch } from 'vue'

import { usePhoneStore } from '@/stores/phone'
import type { PhoneCall, PhoneContact, RecentCall } from '@/types/phone'
import { nuiCall, type NuiResponse } from '@/utils/nui'
import { findCustomPhoneTone, playCustomPhoneTone } from '@/utils/customTones'
import {
  isBuiltInRingtoneId,
  type BuiltInRingtoneId,
} from '@/utils/preferences'
import {
  playPhoneMediaTone,
  playPhoneTone,
  playPhoneVibration,
  type PhoneToneId,
} from '@/utils/tones'

const RINGTONE_TONES: Record<BuiltInRingtoneId, PhoneToneId> = {
  horizon: 'aurora',
  pulse: 'signal',
  skyline: 'apex',
}

export const useCallsStore = defineStore('calls', () => {
  const phone = usePhoneStore()
  const activeCall = ref<PhoneCall | null>(null)
  const elapsedSeconds = ref(0)
  let elapsedAtStart = 0
  let clockStartedAt = 0
  const contacts = ref<PhoneContact[]>([])
  const recents = ref<RecentCall[]>([])
  let lastEndedCallId: string | undefined
  let stopEndTone: (() => void) | undefined

  function stopCallEndTone(): void {
    stopEndTone?.()
    stopEndTone = undefined
  }

  onScopeDispose(stopCallEndTone)

  watch(
    [
      () => activeCall.value?.id,
      () => activeCall.value?.state,
      () => activeCall.value?.elapsedSeconds,
    ],
    ([id, state, serverElapsed], [previousId, previousState], onCleanup) => {
      if (state !== 'connected') {
        elapsedSeconds.value = 0
        return
      }

      // Server timestamps and the user's wall clock need not agree. Keep one
      // monotonic clock for every call view, including the Dynamic Island.
      const now = performance.now()
      const localElapsed =
        id === previousId && previousState === 'connected'
          ? elapsedAtStart + (now - clockStartedAt) / 1000
          : 0
      elapsedAtStart = Math.max(0, serverElapsed ?? 0, localElapsed)
      clockStartedAt = now
      elapsedSeconds.value = Math.floor(elapsedAtStart)
      const timer = setInterval(() => {
        elapsedSeconds.value = Math.floor(
          elapsedAtStart + (performance.now() - clockStartedAt) / 1000,
        )
      }, 500)
      onCleanup(() => clearInterval(timer))
    },
    { flush: 'sync' },
  )

  function playSelectedRingtone(volume: number): () => void {
    const selected = phone.preferences.settings.ringtone
    const customTone = findCustomPhoneTone(
      phone.customTones.ringtones,
      selected,
    )
    if (customTone) return playCustomPhoneTone(customTone, volume, true)

    return playPhoneTone(
      isBuiltInRingtoneId(selected) ? RINGTONE_TONES[selected] : 'apex',
      volume,
      true,
    )
  }

  watch(
    [
      () => activeCall.value?.id,
      () => activeCall.value?.direction,
      () => activeCall.value?.state,
    ],
    ([id, direction, state], [previousId, , previousState], onCleanup) => {
      if (state !== 'ringing' && state !== 'connected') {
        const endedId =
          id ??
          (previousState === 'ringing' || previousState === 'connected'
            ? previousId
            : undefined)
        if (endedId && endedId !== lastEndedCallId) {
          lastEndedCallId = endedId
          stopCallEndTone()
          // Keep the one-shot tone alive when a terminal state is cleared.
          stopEndTone = playPhoneMediaTone(
            `${import.meta.env.BASE_URL}sounds/endcall.mp3`,
            100,
            false,
          )
        }
        return
      }
      stopCallEndTone()
      if (state === 'connected') return
      if (direction === 'outgoing') {
        onCleanup(
          playPhoneMediaTone(
            `${import.meta.env.BASE_URL}sounds/calling.mp3`,
            100,
            true,
          ),
        )
        return
      }
      const alertsMuted =
        phone.preferences.settings.notificationVolume === 0 &&
        phone.preferences.settings.ringtoneVolume === 0
      onCleanup(
        alertsMuted
          ? playPhoneVibration('call', true)
          : playSelectedRingtone(phone.preferences.settings.ringtoneVolume),
      )
    },
    // Stop ringing before playing the end tone, including local hangup.
    { flush: 'sync' },
  )

  async function bootstrap(): Promise<void> {
    await Promise.all([loadContacts(), loadRecents()])
  }

  async function loadContacts(): Promise<void> {
    const response = await nuiCall<PhoneContact[]>('contacts:list')
    if (response.success && response.data) contacts.value = response.data
  }

  async function loadRecents(): Promise<void> {
    const response = await nuiCall<RecentCall[]>('calls:recents')
    if (response.success && response.data) recents.value = response.data
  }

  async function saveContact(contact: {
    avatarMediaId?: number | null
    email?: string
    id?: string
    name: string
    notes?: string
    organization?: string
    phoneNumber: string
  }): Promise<NuiResponse<PhoneContact>> {
    const response = await nuiCall<PhoneContact>('contacts:save', contact)
    if (response.success) await loadContacts()
    return response
  }

  async function deleteContact(id: string): Promise<boolean> {
    const response = await nuiCall('contacts:delete', { id })
    if (response.success) await loadContacts()
    return response.success
  }

  async function dial(
    phoneNumber: string,
    video = false,
  ): Promise<NuiResponse<PhoneCall>> {
    if (!phoneNumber) return { success: false, error: 'invalid_number' }
    await phone.flushDevicePersistence()
    const response = await nuiCall<PhoneCall>('calls:dial', {
      phoneNumber,
      video,
    })
    if (response.success && response.data) applyCallState(response.data)
    return response
  }

  function dialErrorText(error?: string): string {
    if (error === 'no_signal') return phone.t('Cellular.actionNeedsSignal')
    const path = `Apps.phone.errors.${error ?? 'default'}`
    const message = phone.t(path)
    return message === path ? phone.t('Apps.phone.errors.default') : message
  }

  async function videoAction(
    action: 'request' | 'accept' | 'decline' | 'stop',
  ): Promise<NuiResponse> {
    if (!activeCall.value) return { success: false, error: 'call_not_found' }
    return nuiCall('calls:video', { id: activeCall.value.id, action })
  }

  async function answer(video = false): Promise<NuiResponse> {
    const call = activeCall.value
    if (!call || call.state !== 'ringing' || call.direction !== 'incoming') {
      return { success: false, error: 'call_not_found' }
    }
    const response = await nuiCall<PhoneCall>('calls:answer', {
      id: call.id,
      video,
    })
    // A late response must not revive a hung-up call or overwrite a newer state.
    if (response.success && activeCall.value === call) {
      activeCall.value =
        response.data?.id === call.id
          ? response.data
          : {
              ...call,
              answeredAt: call.answeredAt ?? Date.now(),
              state: 'connected',
              video: call.video === true && video,
            }
    }
    return response
  }

  async function decline(): Promise<boolean> {
    if (!activeCall.value) return false
    const response = await nuiCall('calls:decline', { id: activeCall.value.id })
    if (response.success) activeCall.value = null
    return response.success
  }

  async function setContactFavorite(
    id: string,
    favorite: boolean,
  ): Promise<NuiResponse<{ favorite: boolean; id: string }>> {
    const response = await nuiCall<{ favorite: boolean; id: string }>(
      'contacts:favorite',
      { favorite, id },
    )
    if (response.success) await loadContacts()
    return response
  }

  async function hangup(): Promise<boolean> {
    if (!activeCall.value) return false
    const response = await nuiCall('calls:hangup', { id: activeCall.value.id })
    if (response.success) {
      activeCall.value = null
      await loadRecents()
    }
    return response.success
  }

  async function setSpeaker(
    enabled: boolean,
  ): Promise<NuiResponse<{ speakerEnabled: boolean }>> {
    const call = activeCall.value
    if (!call || call.state !== 'connected') {
      return { success: false, error: 'call_not_connected' }
    }
    if (!call.speakerSupported) {
      return { success: false, error: 'speaker_unavailable' }
    }

    const response = await nuiCall<{ speakerEnabled: boolean }>(
      'calls:set-speaker',
      { enabled, id: call.id },
    )
    if (response.success && response.data && activeCall.value?.id === call.id) {
      activeCall.value = {
        ...activeCall.value,
        speakerEnabled: response.data.speakerEnabled === true,
      }
    }
    return response
  }

  async function setMuted(
    enabled: boolean,
  ): Promise<NuiResponse<{ muted: boolean }>> {
    const call = activeCall.value
    if (!call || call.state !== 'connected') {
      return { success: false, error: 'call_not_connected' }
    }
    if (!call.muteSupported) {
      return { success: false, error: 'mute_unavailable' }
    }

    const response = await nuiCall<{ muted: boolean }>('calls:set-muted', {
      enabled,
      id: call.id,
    })
    if (response.success && response.data && activeCall.value?.id === call.id) {
      activeCall.value = {
        ...activeCall.value,
        muted: response.data.muted === true,
      }
    }
    return response
  }

  async function blockNumber(phoneNumber: string): Promise<NuiResponse> {
    const response = await nuiCall('calls:block', { phoneNumber })
    if (response.success && activeCall.value?.otherNumber === phoneNumber) {
      activeCall.value = null
      await loadRecents()
    }
    return response
  }

  function applyCallState(call: PhoneCall): void {
    if (phone.batteryEmpty) return
    activeCall.value = call
    if (!['ringing', 'connected'].includes(call.state)) {
      window.setTimeout(() => {
        if (activeCall.value?.id === call.id) activeCall.value = null
        void loadRecents()
      }, 1600)
    }
  }

  return {
    activeCall,
    videoAction,
    answer,
    applyCallState,
    bootstrap,
    blockNumber,
    contacts,
    decline,
    deleteContact,
    dial,
    dialErrorText,
    elapsedSeconds,
    hangup,
    loadContacts,
    loadRecents,
    recents,
    saveContact,
    setContactFavorite,
    setMuted,
    setSpeaker,
  }
})
