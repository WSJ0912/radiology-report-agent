<script setup>
import { computed } from 'vue'
import { CheckCircle2, Loader2, RefreshCw, ShieldCheck } from 'lucide-vue-next'
import { QC_LEVELS, SEVERITY, qcMeta } from '../../utils/constants'
import { fmtScore, formatDateTime, text } from '../../utils/format'

const props = defineProps({
  record: { type: Object, default: null },
  canRun: { type: Boolean, default: false },
  running: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  error: { type: String, default: '' },
  emptyHint: { type: String, default: '完成报告并保存后，可执行质控体检。' },
  readonlyHint: { type: String, default: '' },
})
defineEmits(['run'])

const RADIUS = 34
const CIRC = 2 * Math.PI * RADIUS

const score = computed(() => Math.max(0, Math.min(100, Number(props.record?.score ?? 0))))
const dashOffset = computed(() => CIRC * (1 - score.value / 100))
const levelMeta = computed(() => qcMeta(props.record?.level))

const sortedIssues = computed(() => {
  const order = { HIGH: 0, MEDIUM: 1, LOW: 2 }
  return [...(props.record?.issues || [])].sort((a, b) => (order[a.severity] ?? 9) - (order[b.severity] ?? 9))
})

function sevLabel(severity) {
  return (SEVERITY[severity] || {}).label || severity || '提示'
}
</script>

<template>
  <section class="qc-panel panel" aria-labelledby="qc-panel-title" :aria-busy="running">
    <header class="panel-head qc-head">
      <div class="panel-head-left">
        <h2 id="qc-panel-title" class="panel-title qc-title"><ShieldCheck :size="17" aria-hidden="true" />质控体检</h2>
      </div>
      <span v-if="record" class="status-pill" :class="'tone-' + levelMeta.tone">
        <span class="status-pill-dot" aria-hidden="true" />{{ levelMeta.label }}
      </span>
    </header>

    <div class="panel-body qc-body">
      <template v-if="record">
        <div class="qc-score-row">
          <div class="qc-ring-wrap">
            <svg class="qc-ring" viewBox="0 0 88 88" role="img" :aria-label="'质控得分 ' + fmtScore(record.score) + ' 分'">
              <circle class="ring-track" cx="44" cy="44" :r="RADIUS" />
              <circle
                class="ring-value"
                :class="'tone-' + levelMeta.tone"
                cx="44" cy="44" :r="RADIUS"
                :stroke-dasharray="CIRC.toFixed(1)"
                :stroke-dashoffset="dashOffset.toFixed(1)"
                transform="rotate(-90 44 44)"
              />
            </svg>
            <div class="qc-ring-center" aria-hidden="true">
              <span class="qc-score">{{ fmtScore(record.score) }}</span>
              <span class="qc-score-unit">分</span>
            </div>
          </div>
          <div class="qc-score-text">
            <p class="qc-level">{{ levelMeta.label }}</p>
            <p class="qc-summary">{{ text(record.summary, '已完成规则质控。') }}</p>
            <p class="qc-time">质控于 {{ formatDateTime(record.createdAt) }}</p>
          </div>
        </div>

        <ul v-if="sortedIssues.length" class="qc-issues" aria-label="质控问题列表">
          <li
            v-for="(issue, idx) in sortedIssues"
            :key="(issue.code || 'issue') + '-' + idx"
            class="qc-issue"
            :class="'sev-' + String(issue.severity || 'LOW').toLowerCase()"
          >
            <span class="qc-sev">{{ sevLabel(issue.severity) }}</span>
            <p class="qc-issue-text">{{ issue.message }}</p>
          </li>
        </ul>
        <p v-else class="qc-clear"><CheckCircle2 :size="15" aria-hidden="true" /> 未发现明显规范性问题。</p>
      </template>

      <div v-else class="qc-empty">
        <div class="qc-empty-mark" aria-hidden="true"><ShieldCheck :size="21" /></div>
        <p class="qc-empty-title">{{ running ? '正在执行质控检查…' : '尚未进行质控' }}</p>
        <p class="qc-empty-desc">{{ emptyHint }}</p>
      </div>

      <p v-if="error" class="alert alert-danger qc-error" role="alert">{{ error }}</p>
    </div>

    <footer class="qc-foot">
      <button
        v-if="canRun"
        type="button"
        class="btn btn-sm qc-run"
        :class="record ? 'btn-quiet' : 'btn-soft'"
        :disabled="running || disabled"
        @click="$emit('run')"
      >
        <Loader2 v-if="running" :size="15" class="spin" aria-hidden="true" />
        <RefreshCw v-else :size="15" aria-hidden="true" />
        {{ running ? '质控中…' : record ? '重新质控' : '开始质控' }}
      </button>
      <p v-else-if="readonlyHint" class="qc-foot-note">{{ readonlyHint }}</p>
      <p class="qc-threshold">合格线 85 · 70–84 需关注</p>
    </footer>
  </section>
</template>

<style scoped>
.qc-panel { overflow: hidden; }
.qc-head { padding: 14px 16px 11px; }
.qc-title { font-size: 16px; }
.qc-body { padding: 0 16px 4px; }
.qc-score-row { display: flex; align-items: center; gap: 13px; padding: 2px 0 8px; }
.qc-ring-wrap { position: relative; width: 84px; height: 84px; flex-shrink: 0; }
.qc-ring { width: 84px; height: 84px; display: block; }
.ring-track { fill: none; stroke: var(--paper-2); stroke-width: 6; }
.ring-value { fill: none; stroke-width: 6; stroke-linecap: round; transition: stroke-dashoffset 0.5s ease; }
.ring-value.tone-ok { stroke: var(--ok); }
.ring-value.tone-amber { stroke: var(--amber); }
.ring-value.tone-danger { stroke: var(--danger); }
.ring-value.tone-neutral { stroke: var(--muted); }
.qc-ring-center { position: absolute; inset: 0; display: flex; align-items: baseline; justify-content: center; padding-top: 27px; gap: 1px; }
.qc-score { font-family: var(--serif); font-size: 27px; font-weight: 600; line-height: 1; color: var(--ink); font-variant-numeric: tabular-nums; }
.qc-score-unit { font-size: 10.5px; color: var(--muted); }
.qc-score-text { min-width: 0; }
.qc-level { margin: 0 0 3px; font-size: 15px; font-weight: 600; color: var(--ink); font-family: var(--serif); letter-spacing: 0.03em; }
.qc-summary { margin: 0; font-size: 12px; line-height: 1.6; color: var(--ink-2); }
.qc-time { margin: 4px 0 0; font-size: 10.5px; color: var(--muted); }
.qc-issues { list-style: none; margin: 0; padding: 0; border-top: 1px solid var(--line); max-height: 232px; overflow-y: auto; }
.qc-issue { display: grid; grid-template-columns: 40px minmax(0, 1fr); gap: 8px; align-items: start; padding: 8px 0; border-bottom: 1px dashed rgba(188, 181, 163, 0.4); }
.qc-issue:last-child { border-bottom: 0; }
.qc-sev { display: inline-flex; justify-content: center; align-items: center; height: 19px; border-radius: 2px; font-size: 10.5px; font-weight: 600; letter-spacing: 0.03em; }
.qc-issue.sev-high .qc-sev { background: var(--danger-soft); color: var(--danger); }
.qc-issue.sev-medium .qc-sev { background: var(--amber-soft); color: var(--amber); }
.qc-issue.sev-low .qc-sev { background: var(--sand-soft); color: var(--ink-2); }
.qc-issue-text { margin: 0; font-size: 12px; line-height: 1.62; color: var(--ink); word-break: break-word; }
.qc-clear { display: flex; align-items: center; gap: 5px; margin: 0; padding: 10px 0 2px; border-top: 1px solid var(--line); font-size: 12px; color: var(--ok); }
.qc-empty { display: flex; flex-direction: column; align-items: center; text-align: center; padding: 15px 8px 16px; }
.qc-empty-mark { width: 40px; height: 40px; display: flex; align-items: center; justify-content: center; border-radius: 50%; background: var(--paper); color: var(--muted); margin-bottom: 8px; }
.qc-empty-title { margin: 0 0 4px; font-size: 13px; font-weight: 600; color: var(--ink); }
.qc-empty-desc { margin: 0; font-size: 12px; line-height: 1.65; color: var(--muted); max-width: 230px; }
.qc-error { margin: 8px 0 2px; padding: 8px 10px; font-size: 12px; }
.qc-foot { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; padding: 10px 16px 12px; border-top: 1px solid var(--line); background: var(--surface-2); }
.qc-run { flex-shrink: 0; }
.qc-foot-note { margin: 0; font-size: 11px; color: var(--muted); line-height: 1.5; }
.qc-threshold { margin: 0 0 0 auto; font-size: 10.5px; color: var(--muted); white-space: nowrap; }
</style>
