<script setup>
import { computed } from 'vue'
import { qcMeta } from '@/utils/constants'
import { fmtScore } from '@/utils/format'

const props = defineProps({
  score: { type: [Number, String], default: null },
  level: { type: String, default: '' },
})
const meta = computed(() => (props.level ? qcMeta(props.level) : { label: '', tone: 'muted' }))
const hasScore = computed(() => props.score !== null && props.score !== undefined && props.score !== '')
</script>

<template>
  <span class="qc-badge" :class="'tone-' + meta.tone" :title="hasScore ? '质控得分 ' + score + (meta.label ? ' · ' + meta.label : '') : '尚未质控'">
    <span class="qc-badge-score">{{ hasScore ? fmtScore(score) : '—' }}</span>
    <span v-if="meta.label" class="qc-badge-level">{{ meta.label }}</span>
  </span>
</template>

<style scoped>
.qc-badge {
  display: inline-flex; align-items: baseline; gap: 4px; white-space: nowrap;
  padding: 1px 7px; border-radius: 2px; line-height: 1.5;
  background: var(--paper-2);
}
.qc-badge-score { font-family: var(--serif); font-size: 17px; font-variant-numeric: tabular-nums; line-height: 1.2; }
.qc-badge-level { font-size: 11px; }
.qc-badge.tone-ok { background: var(--ok-soft); color: var(--ok); }
.qc-badge.tone-amber { background: var(--amber-soft); color: var(--amber); }
.qc-badge.tone-danger { background: var(--danger-soft); color: var(--danger); }
.qc-badge.tone-neutral { color: var(--ink-2); }
.qc-badge.tone-muted { color: var(--muted); }
</style>
