<script setup>
import { computed } from 'vue'
import { statusMeta } from '@/utils/constants'

const props = defineProps({
  status: { type: String, default: '' },
  type: { type: String, default: 'study' },
})
const meta = computed(() => statusMeta(props.status, props.type))
</script>

<template>
  <span class="status-pill" :class="'tone-' + meta.tone">
    <span class="status-pill-dot" aria-hidden="true" />
    {{ meta.label }}
  </span>
</template>
