<script setup>
import { computed } from 'vue'
import { GitCompareArrows, Loader2, Minus } from 'lucide-vue-next'
import { TREND_LABELS, TREND_TONES } from '../../utils/constants'
import { formatDate, text, truncate } from '../../utils/format'

const props = defineProps({
  priors: { type: Array, default: () => [] },
  comparison: { type: Object, default: null },
  loading: { type: Boolean, default: false },
  error: { type: String, default: '' },
  selectedPriorId: { type: [String, Number], default: null },
})
const emit = defineEmits(['update:selectedPriorId', 'generate'])

const selected = computed({
  get: () => (props.selectedPriorId == null ? '' : props.selectedPriorId),
  set: (value) => emit('update:selectedPriorId', value),
})

function sameId(a, b) {
  return a != null && b != null && String(a) === String(b)
}

const isStale = computed(() => {
  if (!props.comparison) return false
  return !sameId(props.comparison.priorStudyId, props.selectedPriorId)
})

const changes = computed(() => (Array.isArray(props.comparison?.changes) ? props.comparison.changes : []))

function trendLabel(trend) {
  return TREND_LABELS[trend] || trend || '未知'
}
function trendTone(trend) {
  return TREND_TONES[trend] || 'neutral'
}
</script>

<template>
  <section class="cmp-panel panel" aria-labelledby="cmp-panel-title">
    <header class="panel-head cmp-head">
      <div class="panel-head-left">
        <h2 id="cmp-panel-title" class="panel-title cmp-title"><GitCompareArrows :size="17" aria-hidden="true" />既往对照</h2>
      </div>
      <span v-if="priors.length" class="count-tag">{{ priors.length }} 次</span>
    </header>

    <div class="panel-body cmp-body">
      <template v-if="priors.length">
        <p class="cmp-desc">选择同部位既往检查，与本次报告做结构化对比。</p>
        <div class="prior-list" role="radiogroup" aria-label="选择既往检查">
          <label
            v-for="p in priors"
            :key="p.id"
            class="prior"
            :class="{ selected: sameId(p.id, selectedPriorId) }"
          >
            <input v-model="selected" class="prior-radio" type="radio" name="prior-study" :value="p.id" />
            <span class="prior-mark" aria-hidden="true"></span>
            <span class="prior-main">
              <span class="prior-top">
                <span class="prior-date">{{ formatDate(p.examDate) }}</span>
                <span class="prior-kind">{{ p.modality }} · {{ p.bodyPart }}</span>
              </span>
              <span class="prior-exam">{{ text(p.examItem) }}</span>
              <span class="prior-impression">{{ truncate(p.impression || p.findings || '未填写诊断意见', 48) }}</span>
            </span>
          </label>
        </div>

        <button
          type="button"
          class="btn btn-sm btn-soft btn-block cmp-run"
          :disabled="loading || selectedPriorId == null"
          @click="$emit('generate')"
        >
          <Loader2 v-if="loading" :size="15" class="spin" aria-hidden="true" />
          <GitCompareArrows v-else :size="15" aria-hidden="true" />
          {{ loading ? '正在比对…' : comparison ? '重新生成对比' : '生成对比' }}
        </button>
        <p v-if="error" class="alert alert-danger cmp-error" role="alert">{{ error }}</p>
      </template>

      <div v-else class="cmp-empty">
        <div class="cmp-empty-mark" aria-hidden="true"><GitCompareArrows :size="20" /></div>
        <p class="cmp-empty-title">暂无同部位既往检查</p>
        <p class="cmp-empty-desc">系统按同患者、同检查部位匹配早于本次检查的既往记录。</p>
      </div>

      <div v-if="comparison" class="cmp-result" :class="{ stale: isStale }">
        <div class="cmp-result-head">
          <h3 class="cmp-result-title">对比结果</h3>
          <span class="cmp-result-date">与 {{ formatDate(comparison.priorExamDate) }} 对比</span>
        </div>

        <p v-if="isStale" class="cmp-stale" role="status">已切换既往检查，点击上方按钮重新生成以更新对比结果。</p>

        <p class="cmp-summary">{{ text(comparison.summary, '已完成对比。') }}</p>

        <ul v-if="changes.length" class="cmp-changes">
          <li v-for="(c, idx) in changes" :key="idx" class="cmp-change">
            <div class="cmp-change-head">
              <span class="cmp-item">{{ text(c.item, '变化项') }}</span>
              <span class="trend-chip" :class="'tone-' + trendTone(c.trend)">{{ trendLabel(c.trend) }}</span>
            </div>
            <dl class="cmp-detail">
              <div>
                <dt>既往</dt>
                <dd>{{ text(c.prior) }}</dd>
              </div>
              <div>
                <dt>本次</dt>
                <dd>{{ text(c.current) }}</dd>
              </div>
            </dl>
            <p v-if="c.note" class="cmp-note">{{ c.note }}</p>
          </li>
        </ul>
        <p v-else class="cmp-nochange"><Minus :size="14" aria-hidden="true" /> 未识别出结构化变化条目。</p>
      </div>
    </div>
  </section>
</template>

<style scoped>
.cmp-panel { overflow: hidden; }
.cmp-head { padding: 14px 16px 11px; }
.cmp-title { font-size: 16px; }
.cmp-body { padding: 0 16px 15px; }
.cmp-desc { margin: 0 0 8px; font-size: 12px; line-height: 1.6; color: var(--ink-2); }
.prior-list { display: flex; flex-direction: column; gap: 6px; max-height: 252px; overflow-y: auto; padding-right: 2px; margin-bottom: 10px; }
.prior { position: relative; display: flex; align-items: flex-start; gap: 8px; padding: 8px 9px; border: 1px solid var(--line); border-radius: 3px; background: var(--surface); cursor: pointer; transition: border-color 0.15s ease, background-color 0.15s ease; }
.prior:hover { border-color: var(--line-strong); background: var(--surface-2); }
.prior.selected { border-color: var(--pine); background: rgba(220, 231, 225, 0.42); }
.prior-radio { position: absolute; width: 1px; height: 1px; opacity: 0; margin: 0; pointer-events: none; }
.prior-radio:focus-visible + .prior-mark { box-shadow: 0 0 0 2px var(--surface), 0 0 0 4px var(--pine); }
.prior-mark { flex-shrink: 0; width: 14px; height: 14px; margin-top: 3px; border-radius: 50%; border: 1px solid var(--line-strong); background: var(--surface); display: inline-flex; align-items: center; justify-content: center; }
.prior.selected .prior-mark { border-color: var(--pine); }
.prior.selected .prior-mark::after { content: ''; width: 6px; height: 6px; border-radius: 50%; background: var(--pine); }
.prior-main { display: flex; flex-direction: column; min-width: 0; gap: 2px; }
.prior-top { display: flex; align-items: baseline; justify-content: space-between; gap: 8px; }
.prior-date { font-family: var(--mono); font-size: 11.5px; font-weight: 600; color: var(--ink); white-space: nowrap; }
.prior-kind { font-size: 10.5px; color: var(--muted); white-space: nowrap; }
.prior-exam { font-size: 12px; color: var(--ink); line-height: 1.45; }
.prior-impression { font-size: 11.5px; color: var(--ink-2); line-height: 1.5; word-break: break-word; }
.cmp-run { width: 100%; }
.cmp-error { margin: 8px 0 0; padding: 8px 10px; font-size: 12px; }
.cmp-empty { display: flex; flex-direction: column; align-items: center; text-align: center; padding: 16px 8px 17px; }
.cmp-empty-mark { width: 40px; height: 40px; display: flex; align-items: center; justify-content: center; border-radius: 50%; background: var(--paper); color: var(--muted); margin-bottom: 8px; }
.cmp-empty-title { margin: 0 0 4px; font-size: 13px; font-weight: 600; color: var(--ink); }
.cmp-empty-desc { margin: 0; font-size: 12px; line-height: 1.65; color: var(--muted); max-width: 230px; }
.cmp-result { margin-top: 13px; padding-top: 11px; border-top: 1px solid var(--line); }
.cmp-result.stale .cmp-summary, .cmp-result.stale .cmp-changes { opacity: 0.72; }
.cmp-result-head { display: flex; align-items: baseline; justify-content: space-between; gap: 8px; margin-bottom: 6px; }
.cmp-result-title { margin: 0; font-family: var(--serif); font-size: 15px; color: var(--ink); letter-spacing: 0.02em; }
.cmp-result-date { font-size: 10.5px; color: var(--muted); white-space: nowrap; }
.cmp-stale { margin: 0 0 7px; padding: 5px 8px; border-radius: 2px; background: var(--amber-soft); color: var(--amber); font-size: 11.5px; line-height: 1.5; }
.cmp-summary { margin: 0 0 9px; padding: 8px 10px; border-left: 2px solid var(--pine); background: var(--surface-2); font-size: 12px; line-height: 1.68; color: var(--ink); word-break: break-word; }
.cmp-changes { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 9px; }
.cmp-change { padding: 9px 10px; border: 1px solid var(--line); border-radius: 3px; background: var(--surface); }
.cmp-change-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 5px; }
.cmp-item { font-size: 12.5px; font-weight: 600; color: var(--ink); line-height: 1.45; }
.trend-chip { flex-shrink: 0; padding: 1px 6px; border-radius: 2px; font-size: 10.5px; font-weight: 600; letter-spacing: 0.02em; }
.trend-chip.tone-amber { background: var(--amber-soft); color: var(--amber); }
.trend-chip.tone-danger { background: var(--danger-soft); color: var(--danger); }
.trend-chip.tone-ok { background: var(--ok-soft); color: var(--ok); }
.trend-chip.tone-pine { background: var(--pine-soft); color: var(--pine-deep); }
.trend-chip.tone-neutral { background: var(--sand-soft); color: var(--ink-2); }
.cmp-detail { margin: 0; display: flex; flex-direction: column; gap: 4px; }
.cmp-detail > div { display: grid; grid-template-columns: 30px minmax(0, 1fr); gap: 6px; align-items: baseline; }
.cmp-detail dt { margin: 0; font-size: 10.5px; color: var(--muted); }
.cmp-detail dd { margin: 0; font-size: 12px; line-height: 1.6; color: var(--ink); word-break: break-word; }
.cmp-note { margin: 5px 0 0; padding-top: 4px; border-top: 1px dashed rgba(188, 181, 163, 0.5); font-size: 11.5px; line-height: 1.6; color: var(--ink-2); }
.cmp-nochange { display: flex; align-items: center; gap: 5px; margin: 0; font-size: 12px; color: var(--muted); }
</style>
