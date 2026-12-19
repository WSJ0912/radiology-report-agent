<script setup>
import { computed } from 'vue'
import { Info, Loader2, Sparkles } from 'lucide-vue-next'
import { formatMs, formatPercent } from '../../utils/format'

const props = defineProps({
  canGenerate: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  generating: { type: Boolean, default: false },
  error: { type: String, default: '' },
  confidence: { type: Number, default: null },
  evidence: { type: Array, default: () => [] },
  engine: { type: String, default: '' },
  model: { type: String, default: '' },
  latencyMs: { type: Number, default: null },
  fallback: { type: Boolean, default: false },
  fallbackReason: { type: String, default: '' },
  unsaved: { type: Boolean, default: false },
  templates: { type: Array, default: () => [] },
  templatesLoading: { type: Boolean, default: false },
  templateError: { type: String, default: '' },
  templateId: { type: [String, Number], default: '' },
  readonlyHint: { type: String, default: '当前报告为只读状态，无法生成草稿。' },
})
const emit = defineEmits(['generate', 'update:templateId', 'reload-templates'])

const engineText = computed(() => {
  const engine = props.engine
  if (!engine) return ''
  if (engine === 'DEEPSEEK') return 'DEEPSEEK 模型'
  if (engine === 'DEMO') return 'DEMO 演示引擎'
  return engine
})

const hasResultMeta = computed(() => props.confidence !== null || !!props.engine || props.latencyMs !== null || props.evidence.length > 0 || props.fallback)

function onTemplateChange(event) {
  emit('update:templateId', event.target.value)
}
</script>

<template>
  <section class="ai-panel panel" aria-labelledby="ai-panel-title">
    <header class="panel-head ai-head">
      <div class="panel-head-left">
        <h2 id="ai-panel-title" class="panel-title ai-title"><Sparkles :size="17" aria-hidden="true" />AI 辅助</h2>
      </div>
      <span v-if="engineText" class="ai-engine-tag">{{ engineText }}</span>
    </header>
    <div class="panel-body ai-body">
      <p class="ai-desc">读取患者资料与临床信息，生成报告初稿。生成内容不会自动保存，请核对后保存。</p>

      <div v-if="canGenerate" class="ai-template field">
        <label for="ai-template-select" class="field-label">
          参考模板 <span class="field-hint">可选</span>
        </label>
        <select
          id="ai-template-select"
          class="select ai-template-select"
          :value="templateId == null ? '' : String(templateId)"
          :disabled="generating || templatesLoading"
          @change="onTemplateChange"
        >
          <option value="">不使用模板</option>
          <option v-for="t in templates" :key="t.id" :value="String(t.id)">
            {{ t.name }}{{ t.bodyPart ? ' · ' + t.bodyPart : '' }}
          </option>
        </select>
        <p v-if="templatesLoading" class="ai-template-note">正在加载参考模板…</p>
        <p v-else-if="templateError" class="ai-template-note">
          模板加载失败，可不使用模板生成。
          <button type="button" class="btn-link" @click="$emit('reload-templates')">重试</button>
        </p>
      </div>

      <button
        v-if="canGenerate"
        type="button"
        class="btn btn-soft btn-block ai-generate-btn"
        :disabled="generating || disabled"
        @click="$emit('generate')"
      >
        <Loader2 v-if="generating" :size="16" class="spin" aria-hidden="true" />
        <Sparkles v-else :size="16" aria-hidden="true" />
        {{ generating ? '正在生成草稿…' : 'AI 生成草稿' }}
      </button>
      <p v-if="generating" class="ai-loading" role="status">正在读取检查资料并生成报告…</p>
      <p v-else-if="!canGenerate" class="ai-readonly">{{ readonlyHint }}</p>

      <p v-if="error" class="alert alert-danger ai-error" role="alert">{{ error }}</p>
      <p v-if="unsaved" class="alert alert-amber ai-unsaved" role="status">
        <span class="ai-unsaved-title">AI 草稿尚未保存</span>
        请核对内容后点击「保存」。
      </p>

      <div v-if="hasResultMeta" class="ai-result">
        <dl class="ai-meta">
          <div>
            <dt>置信度</dt>
            <dd class="ai-meta-value">{{ confidence == null ? '—' : formatPercent(confidence) }}</dd>
          </div>
          <div>
            <dt>引擎</dt>
            <dd class="ai-meta-value">{{ engineText || '—' }}</dd>
          </div>
          <div>
            <dt>耗时</dt>
            <dd class="ai-meta-value">{{ latencyMs == null ? '—' : formatMs(latencyMs) }}</dd>
          </div>
        </dl>
        <p v-if="model" class="ai-model">模型 <span class="mono">{{ model }}</span></p>

        <div v-if="fallback" class="alert alert-amber ai-fallback" role="status">
          <strong>已回退演示引擎</strong>
          <span v-if="fallbackReason">{{ fallbackReason }}</span>
        </div>

        <div v-if="evidence.length" class="ai-evidence-block">
          <h3 class="ai-subtitle">生成依据</h3>
          <ol class="ai-evidence">
            <li v-for="(item, idx) in evidence" :key="idx">{{ item }}</li>
          </ol>
        </div>
      </div>

      <p class="ai-disclaimer"><Info :size="14" aria-hidden="true" />AI 草稿仅供医师参考，需人工核对后使用。</p>
    </div>
  </section>
</template>

<style scoped>
.ai-panel { overflow: hidden; }
.ai-head { padding: 14px 16px 11px; align-items: center; }
.ai-title { font-size: 16px; }
.ai-engine-tag { font-size: 10.5px; color: var(--ink-2); background: var(--paper); border: 1px solid var(--line); border-radius: 2px; padding: 2px 6px; white-space: nowrap; }
.ai-body { padding: 0 16px 15px; }
.ai-desc { margin: 0 0 11px; font-size: 12px; line-height: 1.65; color: var(--ink-2); }
.ai-template { margin-bottom: 10px; }
.ai-template .field-label { font-size: 12px; }
.ai-template-select { width: 100%; font-size: 12.5px; }
.ai-template-note { margin: 0; font-size: 11px; line-height: 1.5; color: var(--muted); }
.ai-generate-btn { width: 100%; }
.ai-loading { margin: 8px 0 0; font-size: 11.5px; color: var(--pine); line-height: 1.5; text-align: center; }
.ai-readonly { margin: 0 0 4px; font-size: 12px; color: var(--muted); line-height: 1.6; }
.ai-error { margin: 9px 0 0; padding: 8px 10px; font-size: 12px; }
.ai-unsaved { margin: 9px 0 0; padding: 8px 10px; font-size: 12px; line-height: 1.55; }
.ai-unsaved-title { display: block; font-weight: 600; margin-bottom: 1px; }
.ai-result { margin-top: 12px; padding-top: 11px; border-top: 1px solid var(--line); }
.ai-meta { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); margin: 0; gap: 6px; }
.ai-meta dt { font-size: 10.5px; color: var(--muted); margin-bottom: 2px; }
.ai-meta dd { margin: 0; }
.ai-meta-value { font-size: 12.5px; font-weight: 600; color: var(--ink); line-height: 1.35; }
.ai-model { margin: 7px 0 0; font-size: 10.5px; color: var(--muted); word-break: break-all; }
.ai-fallback { margin: 9px 0 0; padding: 8px 10px; font-size: 11.5px; line-height: 1.55; }
.ai-fallback strong { display: block; margin-bottom: 1px; font-weight: 600; }
.ai-evidence-block { margin-top: 10px; }
.ai-subtitle { margin: 0 0 5px; font-size: 11.5px; font-weight: 600; color: var(--ink-2); letter-spacing: 0.02em; }
.ai-evidence { margin: 0; padding-left: 17px; }
.ai-evidence li { font-size: 11.5px; line-height: 1.68; color: var(--ink-2); margin-bottom: 3px; word-break: break-word; }
.ai-evidence li::marker { color: var(--muted); font-family: var(--mono); font-size: 10.5px; }
.ai-disclaimer { display: flex; align-items: flex-start; gap: 5px; margin: 12px 0 0; padding-top: 9px; border-top: 1px dashed var(--line); font-size: 11px; line-height: 1.55; color: var(--muted); }
.ai-disclaimer svg { flex-shrink: 0; margin-top: 2px; }
</style>
