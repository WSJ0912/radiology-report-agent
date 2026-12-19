<script setup>
defineProps({
  title: { type: String, required: true },
  description: { type: String, default: '' },
  kicker: { type: String, default: '' },
})
</script>

<template>
  <header class="page-head">
    <div class="page-head-main">
      <div v-if="kicker" class="page-kicker">{{ kicker }}</div>
      <h1 class="page-title">{{ title }}</h1>
      <p v-if="description" class="page-desc">{{ description }}</p>
    </div>
    <div v-if="$slots.actions" class="page-actions">
      <slot name="actions" />
    </div>
  </header>
</template>

<style scoped>
.page-kicker { font-size: 11px; letter-spacing: 0.14em; color: var(--muted); margin-bottom: 5px; }
</style>
