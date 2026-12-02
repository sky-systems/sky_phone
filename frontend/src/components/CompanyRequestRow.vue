<script setup lang="ts">
import { MessageCircle } from 'lucide-vue-next'

import { usePhoneStore } from '@/stores/phone'
import type { CompanyRequestSummary } from '@/types/companies'
import { SkyBadge, SkyListItem } from '@/ui'

defineProps<{
  audience: 'customer' | 'work'
  request: CompanyRequestSummary
  updatedLabel: string
}>()

const emit = defineEmits<{ click: [] }>()
const phone = usePhoneStore()
</script>

<template>
  <SkyListItem
    class="company-request-row"
    link
    link-component="button"
    :link-props="{ type: 'button' }"
    strong-title
    :subtitle="
      request.serviceName ?? phone.t('Apps.companies.requests.generalService')
    "
    @click="emit('click')"
  >
    <template #media>
      <span class="request-icon">
        <img
          v-if="audience === 'customer' && request.companyLogoUrl"
          :src="request.companyLogoUrl"
          :alt="request.companyName"
        />
        <MessageCircle v-else :size="23" aria-hidden="true" />
      </span>
    </template>
    <template #header>
      <span class="request-meta">
        <span v-if="audience === 'customer'" class="request-company">{{
          request.companyName
        }}</span>
        <SkyBadge v-else :class="`is-${request.status.replace('_', '-')}`">{{
          phone.t(`Apps.companies.requestStatuses.${request.status}`)
        }}</SkyBadge>
        <time>{{ updatedLabel }}</time>
      </span>
    </template>
    <template #title>
      <span class="request-subject">
        <span>{{ request.subject }}</span>
        <SkyBadge v-if="request.unreadCount" class="is-unread">{{
          request.unreadCount
        }}</SkyBadge>
      </span>
    </template>
    <template #footer>
      <SkyBadge
        v-if="audience === 'customer'"
        :class="`is-${request.status.replace('_', '-')}`"
        >{{
          phone.t(`Apps.companies.requestStatuses.${request.status}`)
        }}</SkyBadge
      >
      <span v-else class="request-assignment">{{
        phone.t(
          request.assignedLabel
            ? `Apps.companies.assignmentLabels.${request.assignedLabel}`
            : 'Apps.companies.work.unassigned',
        )
      }}</span>
    </template>
  </SkyListItem>
</template>

<style scoped>
.request-icon {
  width: 48px;
  height: 48px;
  display: grid;
  flex: none;
  place-items: center;
  overflow: hidden;
  border-radius: var(--sky-radius-control);
  color: var(--sky-app-accent);
  background: var(--sky-surface-muted);
}

.request-icon img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.request-meta,
.request-subject {
  min-width: 0;
  display: flex;
  align-items: flex-start;
  gap: var(--sky-space-2);
}

.request-meta {
  justify-content: space-between;
  align-items: center;
  margin-bottom: var(--sky-space-2);
}

.request-company,
.request-subject > span {
  min-width: 0;
  flex: 1;
  overflow-wrap: anywhere;
}

.request-meta time {
  flex: none;
  color: var(--sky-muted);
  font-size: 12px;
  line-height: 18px;
  white-space: nowrap;
}

.request-company {
  color: var(--sky-muted);
  font-size: 13px;
  line-height: 18px;
}

.request-assignment {
  color: var(--sky-muted);
  font-size: 13px;
  line-height: 19px;
}

.request-subject {
  width: 100%;
}

.request-subject :deep(.sky-badge) {
  flex: none;
}

.company-request-row :deep(.sky-list-item__title) {
  overflow: visible;
  font-size: 17px;
  line-height: 24px;
  white-space: normal;
}

.company-request-row :deep(.sky-list-item__subtitle) {
  margin-top: var(--sky-space-1);
  font-size: 14px;
  line-height: 20px;
}

.company-request-row :deep(.sky-list-item__footer) {
  margin-top: var(--sky-space-2);
}
</style>
