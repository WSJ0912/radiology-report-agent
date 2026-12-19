<script setup>
import { computed } from 'vue'

const props = defineProps({
  width: { type: [String, Number], default: '100%' },
  height: { type: [String, Number], default: 14 },
  radius: { type: String, default: '3px' },
})
function px(v) { return typeof v === 'number' ? v + 'px' : v }
const style = computed(() => ({ width: px(props.width), height: px(props.height), borderRadius: props.radius }))
</script>

<template>
  <span class="skeleton" :style="style" aria-hidden="true" />
</template>
