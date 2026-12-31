<script setup lang="ts">
import { Plane, Zap } from 'lucide-vue-next'
import { computed, useId } from 'vue'
import { usePhoneStore } from '@/stores/phone'
import { cellular } from '@/utils/cellular'

const phone = usePhoneStore()
const batteryMask = useId()

const props = withDefaults(
  defineProps<{
    airplaneMode?: boolean
    cellularEnabled?: boolean
    previewImei?: string
    wifiEnabled?: boolean
  }>(),
  {
    airplaneMode: false,
    cellularEnabled: true,
    wifiEnabled: true,
  },
)
const showBattery = computed(
  () =>
    phone.battery.enabled &&
    (!props.previewImei || props.previewImei === phone.battery.imei),
)
</script>

<template>
  <span class="phone-status-indicators" aria-hidden="true">
    <Plane
      v-if="airplaneMode"
      :size="18"
      :stroke-width="2.6"
      fill="currentColor"
    />
    <svg
      v-else-if="cellularEnabled"
      class="phone-status-indicators__signal"
      viewBox="0 0 20 16"
    >
      <rect
        x="0"
        y="11"
        width="3.5"
        height="5"
        rx="1.75"
        :opacity="cellular.bars >= 1 ? 1 : 0.28"
      />
      <rect
        x="5.5"
        y="8"
        width="3.5"
        height="8"
        rx="1.75"
        :opacity="cellular.bars >= 2 ? 1 : 0.28"
      />
      <rect
        x="11"
        y="4"
        width="3.5"
        height="12"
        rx="1.75"
        :opacity="cellular.bars >= 3 ? 1 : 0.28"
      />
      <rect
        x="16.5"
        width="3.5"
        height="16"
        rx="1.75"
        :opacity="cellular.bars >= 4 ? 1 : 0.28"
      />
    </svg>
    <svg
      v-if="wifiEnabled && !airplaneMode && cellular.hasSignal"
      class="phone-status-indicators__wifi"
      viewBox="0 0 22 17"
      fill="none"
    >
      <path d="M1.5 5.4a14.2 14.2 0 0 1 19 0" />
      <path d="M5 9.2a9 9 0 0 1 12 0" />
      <path d="M8.5 13a3.8 3.8 0 0 1 5 0" />
      <circle cx="11" cy="15.3" r="1.45" />
    </svg>
    <svg
      v-if="showBattery"
      class="phone-status-indicators__battery"
      :class="{
        charging: phone.battery.charging,
        low: !phone.battery.charging && phone.battery.level <= 20,
      }"
      viewBox="0 0 29 16"
    >
      <mask :id="batteryMask">
        <rect width="26" height="16" rx="4" fill="white" />
        <text x="13" y="12" text-anchor="middle" fill="black">
          {{ phone.battery.level }}
        </text>
      </mask>
      <g :mask="`url(#${batteryMask})`">
        <rect width="26" height="16" opacity="0.62" />
        <rect :width="(26 * phone.battery.level) / 100" height="16" />
      </g>
      <rect x="26.6" y="5" width="2.4" height="6" rx="1.2" />
    </svg>
    <svg v-else class="phone-status-indicators__battery" viewBox="0 0 29 16">
      <rect x="0.75" y="0.75" width="25" height="14.5" rx="4" />
      <rect x="3" y="3" width="14.5" height="10" rx="2.25" />
      <rect x="26.6" y="5" width="2.4" height="6" rx="1.2" />
    </svg>
    <Zap
      v-if="showBattery && phone.battery.charging"
      class="charging battery-bolt"
      :size="13"
      fill="currentColor"
    />
  </span>
</template>

<style scoped>
.phone-status-indicators {
  display: flex;
  align-items: center;
  gap: 5px;
  line-height: 0;
}

.phone-status-indicators > svg {
  display: block;
  flex: 0 0 auto;
  overflow: visible;
}

.phone-status-indicators__signal {
  width: 18px;
  height: 14px;
  fill: currentColor;
}

.phone-status-indicators__wifi {
  width: 19px;
  height: 15px;
  stroke: currentColor;
  stroke-width: 2.2;
  stroke-linecap: round;
}

.phone-status-indicators__wifi circle {
  fill: currentColor;
  stroke: none;
}

.phone-status-indicators__battery {
  width: 25px;
  height: 14px;
  fill: currentColor;
}

.phone-status-indicators__battery > rect:first-child {
  fill: none;
  stroke: currentColor;
  stroke-width: 1.5;
}

.phone-status-indicators__battery text {
  font-size: 11px;
  font-weight: 800;
  text-shadow: none;
}

.low {
  color: var(--sky-danger, #ff3b30);
}

.charging {
  color: var(--sky-success, #34c759);
}

.battery-bolt {
  margin-left: -5px;
}
</style>
