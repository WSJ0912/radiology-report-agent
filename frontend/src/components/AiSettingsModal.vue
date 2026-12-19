<script setup>
import { computed, nextTick, reactive, ref, watch } from 'vue'
import {
  AlertTriangle, CheckCircle2, ChevronDown, Eye, EyeOff, Info, KeyRound,
  Loader2, RefreshCw, Server, Sparkles,
} from 'lucide-vue-next'
import Modal from '@/components/Modal.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import { useSystemStore } from '@/stores/system'
import { useUiStore } from '@/stores/ui'
import { formatDateTime, formatMs, text, truncate } from '@/utils/format'

const props = defineProps({
  open: { type: Boolean, default: false },
})
const emit = defineEmits(['close'])

const system = useSystemStore()
const ui = useUiStore()

const DEFAULT_BASE_URL = 'https://api.deepseek.com'
const CUSTOM_MODEL = '__custom__'

const DEFAULT_EFFORT_OPTIONS = [
  { value: 'off', label: '关闭思考', hint: '不启用思考模式，响应最快' },
  { value: 'low', label: '低', hint: '轻量思考，适合常规报告' },
  { value: 'high', label: '高', hint: '默认推荐，质量与速度均衡' },
  { value: 'max', label: '最大', hint: '更充分的推理，适合复杂病例，耗时更长' },
]
const EFFORT_SHORT = {
  off: '不思考 · 最快',
  low: '轻量思考',
  high: '均衡推荐',
  max: '复杂病例',
}

const loading = ref(false)
const loadError = ref('')
const saving = ref(false)
const testing = ref(false)
const showApiKey = ref(false)
const showAdvanced = ref(false)
const clearSavedKey = ref(false)
const saveError = ref('')
const testResult = ref(null)
const config = ref(null)
const errors = reactive({ model: '', baseUrl: '', apiKey: '' })
const form = reactive({
  modelChoice: '',
  customModel: '',
  reasoningEffort: 'high',
  baseUrl: DEFAULT_BASE_URL,
  apiKey: '',
})
const customModelRef = ref(null)
const testResultRef = ref(null)
const saveErrorRef = ref(null)

let loadSeq = 0
let actionSeq = 0

const busy = computed(() => loading.value || saving.value || testing.value)
const formDisabled = computed(() => saving.value || testing.value)

const modelOptions = computed(() => {
  const raw = config.value && Array.isArray(config.value.availableModels) ? config.value.availableModels : []
  const out = []
  const seen = new Set()
  for (const item of raw) {
    let value = ''
    let label = ''
    let hint = ''
    if (typeof item === 'string') {
      value = text(item, '')
      label = value
    } else if (item && typeof item === 'object') {
      value = text(item.value ?? item.model ?? item.id, '')
      label = text(item.label ?? item.name, '') || value
      hint = text(item.hint ?? item.description, '')
    }
    if (!value || seen.has(value)) continue
    seen.add(value)
    out.push({ value, label: label || value, hint })
  }
  return out
})

const effortOptions = computed(() => {
  const raw = config.value && Array.isArray(config.value.effortOptions) ? config.value.effortOptions : []
  const out = []
  const seen = new Set()
  for (const item of raw) {
    let value = ''
    let label = ''
    let hint = ''
    if (typeof item === 'string') {
      value = item
    } else if (item && typeof item === 'object') {
      value = text(item.value ?? item.id, '')
      label = text(item.label ?? item.name, '')
      hint = text(item.hint ?? item.description, '')
    }
    value = String(value || '').trim().toLowerCase()
    if (!value || seen.has(value)) continue
    seen.add(value)
    const fallback = DEFAULT_EFFORT_OPTIONS.find((o) => o.value === value)
    out.push({
      value,
      label: label || (fallback && fallback.label) || value,
      hint: hint || (fallback && fallback.hint) || '',
    })
  }
  if (!out.length) return DEFAULT_EFFORT_OPTIONS.map((o) => ({ ...o }))
  return out
})

const activeEffort = computed(() => effortOptions.value.find((o) => o.value === form.reasoningEffort) || null)

const normalizedBaseUrl = computed(() => {
  const value = String(form.baseUrl || '').trim().replace(/\/+$/, '')
  return value || DEFAULT_BASE_URL
})

const selectedModel = computed(() => {
  if (form.modelChoice === CUSTOM_MODEL) return String(form.customModel || '').trim()
  return String(form.modelChoice || '').trim()
})

const modelHint = computed(() => {
  if (form.modelChoice === CUSTOM_MODEL) return '请输入服务端支持、且与接口地址匹配的模型 ID。'
  const found = modelOptions.value.find((m) => m.value === form.modelChoice)
  return found && found.hint ? found.hint : '从服务端可用模型列表中选择；也可切换为自定义模型。'
})

const keyInfo = computed(() => {
  const c = config.value || {}
  const source = String(c.keySource || '').toUpperCase()
  const saved = c.savedKey === true || source === 'DB'
  const present = c.keyPresent === true || saved
  const env = source === 'ENV'
  let label = '未配置'
  let tone = ''
  if (env) {
    label = '环境变量'
    tone = 'tag-amber'
  } else if (source === 'DB') {
    label = '已保存'
    tone = 'tag-ok'
  } else if (present) {
    label = '已配置'
    tone = 'tag-ok'
  }
  return {
    source,
    env,
    saved,
    present,
    label,
    tone,
    masked: text(c.apiKeyMasked, ''),
  }
})

const hasSavedKey = computed(() => keyInfo.value.saved)

const apiKeyPlaceholder = computed(() => {
  if (clearSavedKey.value) return '保存后将清除已保存的 API Key'
  if (keyInfo.value.present) {
    return keyInfo.value.masked
      ? '已配置：' + keyInfo.value.masked + ' · 留空表示不修改'
      : '已配置密钥 · 留空表示不修改'
  }
  return '输入 DeepSeek API Key'
})

const keySourceHint = computed(() => {
  const k = keyInfo.value
  if (k.env && k.saved) return '当前由环境变量提供密钥；系统设置中另有一份已保存密钥，可在右侧单独清除。'
  if (k.env) return '密钥由环境变量提供，无法在本弹窗中清除；可在上方填写新的 API Key 以保存系统密钥。'
  if (k.saved) return '密钥已保存在系统设置中，仅由服务端用于模型调用；留空表示不修改。'
  return '尚未配置 API Key。未配置时，AI 生成会使用演示引擎。'
})

const clearSavedMessage = computed(() => {
  if (keyInfo.value.env) return '保存后将清除数据库中的已保存密钥；环境变量仍提供密钥，清除后仍可能继续使用环境变量中的 Key。'
  return '保存后将清除数据库中的已保存密钥；若没有其他可用密钥，AI 生成将回退为演示引擎。'
})

function effortShort(value) {
  return EFFORT_SHORT[value] || ''
}

function effortLabel(value) {
  const key = String(value || '').trim().toLowerCase()
  const found = effortOptions.value.find((o) => o.value === key)
  return found ? found.label : (key || '—')
}

function resetFieldErrors() {
  errors.model = ''
  errors.baseUrl = ''
  errors.apiKey = ''
}

function applyConfig(data) {
  config.value = data || {}
  const currentModel = text(data && data.model, '')
  const options = modelOptions.value
  if (currentModel && !options.some((m) => m.value === currentModel)) {
    form.modelChoice = CUSTOM_MODEL
    form.customModel = currentModel
  } else if (currentModel) {
    form.modelChoice = currentModel
    form.customModel = ''
  } else {
    form.modelChoice = options.length ? options[0].value : CUSTOM_MODEL
    form.customModel = ''
  }

  const availableEfforts = effortOptions.value.map((o) => o.value)
  const requestedEffort = String((data && data.reasoningEffort) || '').trim().toLowerCase()
  if (requestedEffort && availableEfforts.includes(requestedEffort)) {
    form.reasoningEffort = requestedEffort
  } else if (availableEfforts.includes('high')) {
    form.reasoningEffort = 'high'
  } else {
    form.reasoningEffort = availableEfforts[0] || 'high'
  }

  form.baseUrl = text(data && data.baseUrl, '') || DEFAULT_BASE_URL
  form.apiKey = ''
  showApiKey.value = false
  showAdvanced.value = false
  clearSavedKey.value = false
  resetFieldErrors()
  saveError.value = ''
  testResult.value = null
}

async function initialize() {
  const seq = ++loadSeq
  ++actionSeq
  loading.value = true
  loadError.value = ''
  config.value = null
  saveError.value = ''
  testResult.value = null
  testing.value = false
  saving.value = false
  showApiKey.value = false
  showAdvanced.value = false
  clearSavedKey.value = false
  resetFieldErrors()
  try {
    const data = await system.loadAiConfig(true)
    if (seq !== loadSeq) return
    if (!data) {
      loadError.value = system.aiConfigError || '模型与推理设置加载失败，请稍后重试。'
      return
    }
    applyConfig(data)
  } catch (e) {
    if (seq !== loadSeq) return
    loadError.value = (e && e.message) || '模型与推理设置加载失败，请稍后重试。'
  } finally {
    if (seq === loadSeq) loading.value = false
  }
}

function onModelSelect() {
  errors.model = ''
  if (form.modelChoice !== CUSTOM_MODEL) form.customModel = ''
  if (form.modelChoice === CUSTOM_MODEL) {
    nextTick(() => {
      if (customModelRef.value) customModelRef.value.focus()
    })
  }
}

function onApiKeyInput() {
  errors.apiKey = ''
}

function beginClear() {
  if (busy.value || !hasSavedKey.value) return
  clearSavedKey.value = true
  form.apiKey = ''
  showApiKey.value = false
  testResult.value = null
  errors.apiKey = ''
}

function cancelClear() {
  clearSavedKey.value = false
}

function isValidHttpUrl(value) {
  try {
    const url = new URL(value)
    return (url.protocol === 'http:' || url.protocol === 'https:') && !!url.hostname
  } catch (e) {
    return false
  }
}

function validateForm() {
  resetFieldErrors()
  let valid = true

  if (!selectedModel.value) {
    errors.model = form.modelChoice === CUSTOM_MODEL ? '请输入自定义模型名称。' : '请选择模型。'
    valid = false
  } else if (/\s/.test(selectedModel.value)) {
    errors.model = '模型名称不能包含空白字符。'
    valid = false
  } else if (selectedModel.value.length > 80) {
    errors.model = '模型名称不能超过 80 个字符。'
    valid = false
  } else if (!/^[A-Za-z0-9._:/-]+$/.test(selectedModel.value)) {
    errors.model = '模型名称只能包含字母、数字及 . _ : / -。'
    valid = false
  }

  if (!isValidHttpUrl(normalizedBaseUrl.value)) {
    errors.baseUrl = '请输入以 http:// 或 https:// 开头的有效接口地址。'
    valid = false
  } else if (normalizedBaseUrl.value.length > 255) {
    errors.baseUrl = '接口地址不能超过 255 个字符。'
    valid = false
  }

  const apiKeyValue = form.apiKey.trim()
  if (apiKeyValue && /\s/.test(apiKeyValue)) {
    errors.apiKey = 'API Key 不能包含空白字符。'
    valid = false
  } else if (apiKeyValue && (apiKeyValue.length < 8 || apiKeyValue.length > 255)) {
    errors.apiKey = 'API Key 长度应在 8–255 个字符之间。'
    valid = false
  }

  if (!valid) {
    nextTick(() => {
      let id = ''
      if (errors.model) id = form.modelChoice === CUSTOM_MODEL ? 'ai-custom-model' : 'ai-model-select'
      else if (errors.apiKey) id = 'ai-api-key'
      else if (errors.baseUrl) id = 'ai-base-url'
      const el = id ? document.getElementById(id) : null
      if (el && typeof el.focus === 'function') el.focus()
    })
  }
  return valid
}

function buildPayload() {
  const payload = {
    model: selectedModel.value,
    reasoningEffort: form.reasoningEffort,
    baseUrl: normalizedBaseUrl.value,
  }
  const key = form.apiKey.trim()
  if (key) payload.apiKey = key
  if (clearSavedKey.value) payload.clearApiKey = true
  return payload
}

async function handleTest() {
  if (busy.value) return
  saveError.value = ''
  testResult.value = null
  if (!validateForm()) return
  testing.value = true
  const seq = ++actionSeq
  try {
    const res = await system.testAiConfig(buildPayload())
    if (seq !== actionSeq) return
    if (res && res.success) {
      testResult.value = {
        ok: true,
        message: text(res.message, '') || '模型接口连接成功。',
        latencyMs: res.latencyMs === null || res.latencyMs === undefined ? null : res.latencyMs,
        model: text(res.model, '') || selectedModel.value,
        reasoningEffort: text(res.reasoningEffort, '') || form.reasoningEffort,
        reply: text(res.reply, ''),
      }
    } else {
      testResult.value = {
        ok: false,
        message: text(res && res.message, '') || '连接测试未通过，请检查模型名称、接口地址与 API Key。',
      }
    }
  } catch (e) {
    if (seq !== actionSeq) return
    testResult.value = { ok: false, message: (e && e.message) || '连接测试失败，请稍后重试。' }
  } finally {
    if (seq === actionSeq) testing.value = false
  }
  await nextTick()
  if (testResultRef.value && typeof testResultRef.value.scrollIntoView === 'function') {
    testResultRef.value.scrollIntoView({ block: 'nearest', behavior: 'smooth' })
  }
}

async function handleSave() {
  if (busy.value) return
  saveError.value = ''
  if (!validateForm()) return
  saving.value = true
  try {
    await system.saveAiConfig(buildPayload())
    ui.success('模型与推理设置已保存并应用')
    emit('close')
  } catch (e) {
    saveError.value = (e && e.message) || '保存失败，请稍后重试。'
    ui.error(saveError.value)
    await nextTick()
    if (saveErrorRef.value && typeof saveErrorRef.value.scrollIntoView === 'function') {
      saveErrorRef.value.scrollIntoView({ block: 'nearest', behavior: 'smooth' })
    }
  } finally {
    saving.value = false
  }
}

watch(
  () => [form.modelChoice, form.customModel, form.reasoningEffort, form.baseUrl, form.apiKey, clearSavedKey.value],
  () => {
    if (!loading.value) {
      testResult.value = null
      saveError.value = ''
    }
    errors.model = ''
    errors.baseUrl = ''
    errors.apiKey = ''
  },
)

watch(
  () => props.open,
  (open) => {
    if (open) initialize()
  },
  { immediate: true },
)
</script>

<template>
  <Modal
    :open="open"
    title="模型与推理设置"
    subtitle="全站统一生效：保存后，所有账号下一次 AI 生成将立即使用新配置。"
    width="680px"
    :busy="saving"
    @close="emit('close')"
  >
    <div v-if="loading" class="ai-settings-loading" aria-busy="true" aria-label="正在加载模型与推理设置">
      <div class="sk-state">
        <SkeletonBlock :width="38" :height="38" radius="50%" />
        <div class="sk-copy">
          <SkeletonBlock :width="'42%'" :height="14" />
          <SkeletonBlock :width="'92%'" :height="12" />
          <SkeletonBlock :width="'64%'" :height="12" />
        </div>
      </div>
      <div class="sk-block">
        <SkeletonBlock :width="72" :height="13" />
        <SkeletonBlock :width="'100%'" :height="36" />
      </div>
      <div class="sk-block">
        <SkeletonBlock :width="96" :height="13" />
        <SkeletonBlock :width="'100%'" :height="66" />
      </div>
      <div class="sk-block">
        <SkeletonBlock :width="64" :height="13" />
        <SkeletonBlock :width="'100%'" :height="36" />
      </div>
    </div>

    <div v-else-if="loadError" class="ai-load-error" role="alert">
      <div class="load-error-icon" aria-hidden="true"><AlertTriangle :size="22" /></div>
      <h3>设置加载失败</h3>
      <p>{{ loadError }}</p>
      <button type="button" class="btn" @click="initialize">
        <RefreshCw :size="15" aria-hidden="true" /> 重试
      </button>
    </div>

    <form v-else id="ai-settings-form" class="settings-form" novalidate @submit.prevent="handleSave">
      <section class="ai-current" :class="{ 'is-demo': !config.configured }" aria-label="当前 AI 配置状态">
        <div class="ai-current-mark" aria-hidden="true"><Sparkles :size="17" /></div>
        <div class="ai-current-body">
          <div class="ai-current-title">
            {{ config.configured ? 'AI 引擎已连接' : '演示引擎模式' }}
            <span class="tag" :class="config.configured ? 'tag-ok' : 'tag-amber'">
              {{ config.configured ? '已配置模型' : '未配置模型' }}
            </span>
          </div>
          <p v-if="config.configured">
            当前模型 <strong>{{ text(config.model) }}</strong>，思考强度 <strong>{{ effortLabel(config.reasoningEffort) }}</strong>。所有账号统一使用这套设置。
          </p>
          <p v-else>尚未配置可用模型，AI 生成将由演示引擎完成。填写模型与 API Key 后保存即可启用。</p>
          <p v-if="config.updatedAt" class="ai-current-meta">
            最近更新 {{ formatDateTime(config.updatedAt) }}<template v-if="config.updatedByName"> · {{ config.updatedByName }}</template>
          </p>
        </div>
      </section>

      <div v-if="saveError" ref="saveErrorRef" class="alert alert-danger ai-save-error" role="alert">
        <AlertTriangle :size="16" aria-hidden="true" />
        <div><strong>保存失败</strong><p>{{ saveError }}</p></div>
      </div>

      <section class="setting-block">
        <div class="setting-head">
          <span class="setting-index" aria-hidden="true">01</span>
          <div>
            <h3>模型</h3>
            <p>选择服务端可用的模型；若使用兼容接口，也可以填写模型 ID。</p>
          </div>
        </div>
        <div class="field">
          <label class="field-label" for="ai-model-select">模型</label>
          <select
            id="ai-model-select"
            v-model="form.modelChoice"
            class="select"
            :class="{ 'is-invalid': !!errors.model }"
            :disabled="formDisabled"
            :aria-invalid="!!errors.model"
            @change="onModelSelect"
          >
            <option v-for="item in modelOptions" :key="item.value" :value="item.value">{{ item.label }}</option>
            <option :value="CUSTOM_MODEL">自定义模型…</option>
          </select>
          <p v-if="errors.model && form.modelChoice !== CUSTOM_MODEL" class="field-error" role="alert">{{ errors.model }}</p>
          <p v-else class="field-hint">{{ modelHint }}</p>
        </div>
        <div v-if="form.modelChoice === CUSTOM_MODEL" class="field custom-model-field">
          <label class="field-label" for="ai-custom-model">自定义模型名称</label>
          <input
            id="ai-custom-model"
            ref="customModelRef"
            v-model="form.customModel"
            type="text"
            class="input"
            :class="{ 'is-invalid': !!errors.model }"
            :disabled="formDisabled"
            :aria-invalid="!!errors.model"
            placeholder="例如 deepseek-chat"
            maxlength="80"
            autocomplete="off"
            spellcheck="false"
          />
          <p v-if="errors.model" class="field-error" role="alert">{{ errors.model }}</p>
          <p v-else class="field-hint">自定义名称会按原样提交给服务端，请确认接口支持该模型。</p>
        </div>
      </section>

      <section class="setting-block">
        <div class="setting-head">
          <span class="setting-index" aria-hidden="true">02</span>
          <div>
            <h3>思考强度</h3>
            <p>决定模型在生成前投入的推理深度；关闭思考时响应最快。</p>
          </div>
        </div>
        <fieldset class="effort-fieldset" :disabled="formDisabled">
          <legend class="sr-only">思考强度</legend>
          <div class="effort-grid" role="radiogroup" aria-label="思考强度">
            <label
              v-for="opt in effortOptions"
              :key="opt.value"
              class="effort-option"
              :class="{ active: form.reasoningEffort === opt.value, disabled: formDisabled }"
            >
              <input class="sr-only" type="radio" name="ai-effort" :value="opt.value" v-model="form.reasoningEffort" />
              <span class="effort-option-top">
                <span class="effort-label">{{ opt.label }}</span>
                <span v-if="opt.value === 'high'" class="effort-default">默认</span>
              </span>
              <span v-if="effortShort(opt.value)" class="effort-sub">{{ effortShort(opt.value) }}</span>
            </label>
          </div>
        </fieldset>
        <p class="effort-current">
          <Info :size="14" aria-hidden="true" />
          <span>
            <strong>{{ activeEffort ? activeEffort.label : '—' }}</strong>
            <template v-if="activeEffort && activeEffort.hint"> · {{ activeEffort.hint }}</template>
            <span class="effort-note">关闭思考响应最快；高 / 最大适合复杂病例，耗时相对更长。</span>
          </span>
        </p>
      </section>

      <section class="setting-block">
        <div class="setting-head">
          <span class="setting-index" aria-hidden="true">03</span>
          <div>
            <h3>API Key 与接口</h3>
            <p>密钥仅提交给服务端用于模型调用，不会在页面中回显。留空表示不修改已有密钥。</p>
          </div>
        </div>

        <div class="key-meta">
          <span class="key-meta-label">密钥来源</span>
          <span class="tag" :class="keyInfo.tone">{{ keyInfo.label }}</span>
          <span v-if="keyInfo.masked" class="key-mask">{{ keyInfo.masked }}</span>
          <button
            v-if="!clearSavedKey"
            type="button"
            class="btn-link key-clear-btn"
            :disabled="busy || !hasSavedKey"
            :title="hasSavedKey ? '清除数据库中已保存的 API Key' : '当前没有保存到数据库的密钥'"
            @click="beginClear"
          >清除已保存密钥</button>
          <button v-else type="button" class="btn-link key-clear-btn" @click="cancelClear">撤销清除</button>
        </div>

        <div class="field">
          <div class="field-label-row">
            <label class="field-label" for="ai-api-key">API Key</label>
            <span class="field-opt">留空表示不修改</span>
          </div>
          <div class="key-input-wrap">
            <KeyRound :size="15" class="key-input-icon" aria-hidden="true" />
            <input
              id="ai-api-key"
              v-model="form.apiKey"
              :type="showApiKey ? 'text' : 'password'"
              class="input"
              :class="{ 'is-invalid': !!errors.apiKey }"
              :disabled="formDisabled || clearSavedKey"
              :aria-invalid="!!errors.apiKey"
              :placeholder="apiKeyPlaceholder"
              autocomplete="new-password"
              spellcheck="false"
              @input="onApiKeyInput"
            />
            <button
              type="button"
              class="key-eye"
              :aria-label="showApiKey ? '隐藏 API Key' : '显示 API Key'"
              :title="showApiKey ? '隐藏 API Key' : '显示 API Key'"
              :disabled="formDisabled || clearSavedKey"
              @click="showApiKey = !showApiKey"
            >
              <EyeOff v-if="showApiKey" :size="16" aria-hidden="true" />
              <Eye v-else :size="16" aria-hidden="true" />
            </button>
          </div>
          <p v-if="errors.apiKey" class="field-error" role="alert">{{ errors.apiKey }}</p>
          <p v-else class="field-hint">{{ keySourceHint }}</p>
        </div>

        <div v-if="clearSavedKey" class="alert alert-amber key-clear-alert" role="status">
          <AlertTriangle :size="16" aria-hidden="true" />
          <div>
            <strong>保存后将清除已保存的 API Key</strong>
            <p>{{ clearSavedMessage }}</p>
          </div>
        </div>

        <div class="advanced-section">
          <button
            type="button"
            class="advanced-toggle"
            :aria-expanded="showAdvanced"
            aria-controls="ai-advanced-fields"
            @click="showAdvanced = !showAdvanced"
          >
            <ChevronDown :size="15" class="advanced-chev" :class="{ open: showAdvanced }" aria-hidden="true" />
            <span>接口地址（高级）</span>
            <span class="advanced-preview">{{ normalizedBaseUrl }}</span>
          </button>
          <div v-show="showAdvanced" id="ai-advanced-fields" class="advanced-fields">
            <div class="field">
              <label class="field-label" for="ai-base-url">接口地址</label>
              <div class="input-icon">
                <Server :size="15" aria-hidden="true" />
                <input
                  id="ai-base-url"
                  v-model="form.baseUrl"
                  type="url"
                  class="input"
                  :class="{ 'is-invalid': !!errors.baseUrl }"
                  :disabled="formDisabled"
                  :aria-invalid="!!errors.baseUrl"
                  :placeholder="DEFAULT_BASE_URL"
                  autocomplete="off"
                  spellcheck="false"
                />
              </div>
              <p v-if="errors.baseUrl" class="field-error" role="alert">{{ errors.baseUrl }}</p>
              <p v-else class="field-hint">默认为 {{ DEFAULT_BASE_URL }}；仅在接入兼容 OpenAI 协议的代理时修改。</p>
            </div>
          </div>
        </div>
      </section>

      <div v-if="testResult" ref="testResultRef" class="ai-test-result" :class="testResult.ok ? 'is-ok' : 'is-error'" role="status" aria-live="polite">
        <CheckCircle2 v-if="testResult.ok" :size="17" aria-hidden="true" />
        <AlertTriangle v-else :size="17" aria-hidden="true" />
        <div class="ai-test-copy">
          <strong>
            {{ testResult.ok ? '连接成功' : '连接失败' }}
            <template v-if="testResult.ok && testResult.latencyMs !== null"> · {{ formatMs(testResult.latencyMs) }}</template>
          </strong>
          <p v-if="testResult.message">{{ testResult.message }}</p>
          <p v-if="testResult.ok && (testResult.model || testResult.reasoningEffort)" class="ai-test-meta">
            {{ testResult.model || '—' }}<template v-if="testResult.reasoningEffort"> · 思考强度 {{ effortLabel(testResult.reasoningEffort) }}</template>
          </p>
          <p v-if="testResult.ok && testResult.reply" class="ai-test-reply">模型回复：{{ truncate(testResult.reply, 160) }}</p>
        </div>
      </div>
    </form>

    <template #footer>
      <div class="settings-footer">
        <button
          type="button"
          class="btn btn-quiet"
          :disabled="busy || loading || !!loadError"
          @click="handleTest"
        >
          <Loader2 v-if="testing" :size="15" class="spin" aria-hidden="true" />
          <Server v-else :size="15" aria-hidden="true" />
          {{ testing ? '正在测试连接…' : '测试连接' }}
        </button>
        <div class="footer-right">
          <button type="button" class="btn" :disabled="saving" @click="emit('close')">取消</button>
          <button
            type="submit"
            form="ai-settings-form"
            class="btn btn-primary"
            :disabled="busy || loading || !!loadError"
          >
            <Loader2 v-if="saving" :size="15" class="spin" aria-hidden="true" />
            <Sparkles v-else :size="15" aria-hidden="true" />
            {{ saving ? '正在保存…' : '保存并应用' }}
          </button>
        </div>
      </div>
    </template>
  </Modal>
</template>

<style scoped>
.ai-settings-loading { display: flex; flex-direction: column; gap: 17px; padding: 4px 0 2px; }
.sk-state { display: flex; gap: 12px; align-items: flex-start; }
.sk-copy { flex: 1; display: flex; flex-direction: column; gap: 8px; min-width: 0; }
.sk-block { display: flex; flex-direction: column; gap: 8px; }
.settings-form { display: flex; flex-direction: column; gap: 16px; }

.ai-load-error { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; padding: 24px 12px 20px; }
.load-error-icon { width: 46px; height: 46px; border-radius: 50%; display: grid; place-items: center; background: var(--danger-soft); color: var(--danger); }
.ai-load-error h3 { font-size: 16px; font-weight: 600; color: var(--ink); }
.ai-load-error p { max-width: 420px; font-size: 12.5px; color: var(--ink-2); line-height: 1.65; }
.ai-load-error .btn { margin-top: 5px; }

.ai-current {
  display: flex; align-items: flex-start; gap: 12px; padding: 12px 14px;
  background: var(--paper); border: 1px solid var(--line); border-left: 3px solid var(--pine);
  border-radius: var(--radius);
}
.ai-current.is-demo { border-left-color: var(--amber); }
.ai-current-mark { width: 33px; height: 33px; flex-shrink: 0; display: grid; place-items: center; border-radius: 50%; background: var(--pine-soft); color: var(--pine-deep); }
.ai-current.is-demo .ai-current-mark { background: var(--amber-soft); color: var(--amber); }
.ai-current-body { min-width: 0; flex: 1; }
.ai-current-title { display: flex; flex-wrap: wrap; align-items: center; gap: 7px; font-size: 13.5px; font-weight: 600; color: var(--ink); }
.ai-current-title .tag { font-size: 10px; padding: 1px 6px; font-weight: 500; }
.ai-current-body p { margin-top: 4px; font-size: 12px; line-height: 1.65; color: var(--ink-2); }
.ai-current-body p strong { color: var(--ink); font-weight: 600; }
.ai-current-body .ai-current-meta { font-size: 11px; color: var(--muted); }

.ai-save-error p { margin-top: 2px; font-size: 12px; line-height: 1.55; }

.setting-block { display: flex; flex-direction: column; gap: 9px; border-top: 1px solid var(--line); padding-top: 14px; }
.ai-current + .setting-block { border-top: 0; padding-top: 0; }
.setting-head { display: flex; gap: 9px; align-items: flex-start; }
.setting-index { padding-top: 2px; flex-shrink: 0; font-family: var(--mono); font-size: 10px; letter-spacing: 0.04em; color: var(--muted); }
.setting-head h3 { font-size: 14px; font-weight: 600; letter-spacing: 0.01em; color: var(--ink); }
.setting-head p { margin-top: 2px; font-size: 11.5px; line-height: 1.55; color: var(--muted); }

.custom-model-field { margin-top: -1px; }

.effort-fieldset { border: 0; margin: 0; padding: 0; min-width: 0; }
.effort-grid { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 8px; }
.effort-option {
  position: relative; display: flex; flex-direction: column; gap: 5px; min-width: 0;
  padding: 10px 11px 9px; border: 1px solid var(--line); border-radius: var(--radius);
  background: var(--surface); cursor: pointer;
  transition: border-color 0.14s ease, background-color 0.14s ease, box-shadow 0.14s ease;
}
.effort-option:hover { border-color: var(--line-strong); background: #F8F7F1; }
.effort-option.active { border-color: var(--pine); background: var(--pine-soft); box-shadow: inset 0 0 0 1px var(--pine); }
.effort-option:has(input:focus-visible) { outline: 2px solid var(--pine); outline-offset: 2px; }
.effort-option.disabled { opacity: 0.62; cursor: not-allowed; }
.effort-option-top { display: flex; align-items: center; justify-content: space-between; gap: 4px; }
.effort-label { font-size: 13px; font-weight: 600; color: var(--ink); line-height: 1.35; }
.effort-option.active .effort-label { color: var(--pine-deep); }
.effort-default { flex-shrink: 0; padding: 1px 4px; border: 1px solid #C7D9CE; border-radius: 2px; background: #F5F9F5; font-size: 9.5px; line-height: 1.5; color: var(--pine-deep); }
.effort-option.active .effort-default { border-color: #A9C6B9; background: rgba(251, 250, 246, 0.55); }
.effort-sub { font-size: 10.5px; line-height: 1.4; color: var(--muted); }
.effort-option.active .effort-sub { color: var(--pine-deep); }

.effort-current { display: flex; align-items: flex-start; gap: 6px; padding: 8px 10px; border: 1px dashed var(--line); border-radius: 3px; background: var(--surface-2); font-size: 11.5px; line-height: 1.55; color: var(--ink-2); }
.effort-current > svg { flex-shrink: 0; margin-top: 2px; color: var(--muted); }
.effort-current strong { color: var(--ink); font-weight: 600; }
.effort-note { display: block; margin-top: 1px; color: var(--muted); }

.key-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 7px; min-height: 24px; font-size: 11.5px; color: var(--ink-2); }
.key-meta-label { color: var(--muted); }
.key-mask { font-family: var(--mono); font-size: 11px; letter-spacing: 0.01em; color: var(--ink-2); background: var(--paper); border: 1px solid var(--line); border-radius: 3px; padding: 2px 6px; }
.key-clear-btn { margin-left: auto; font-size: 11.5px; }
.field-label-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.field-opt { font-size: 11px; font-weight: 400; color: var(--muted); }
.key-input-wrap { position: relative; }
.key-input-wrap .input { padding-left: 32px; padding-right: 40px; }
.key-input-icon { position: absolute; left: 10px; top: 50%; transform: translateY(-50%); color: var(--muted); pointer-events: none; }
.key-eye { position: absolute; right: 4px; top: 50%; transform: translateY(-50%); width: 30px; height: 30px; border: 0; border-radius: 3px; background: transparent; color: var(--ink-2); display: inline-flex; align-items: center; justify-content: center; }
.key-eye:hover { background: var(--paper-2); color: var(--ink); }
.key-eye:disabled { opacity: 0.45; cursor: not-allowed; }
.key-clear-alert { font-size: 12px; }
.key-clear-alert p { margin-top: 1px; line-height: 1.55; color: inherit; }

.advanced-section { border-top: 1px dashed var(--line); padding-top: 10px; margin-top: 1px; }
.advanced-toggle { display: flex; align-items: center; gap: 5px; width: 100%; padding: 2px 0; border: 0; background: transparent; color: var(--ink-2); font-size: 12px; text-align: left; }
.advanced-toggle:hover { color: var(--ink); }
.advanced-chev { flex-shrink: 0; color: var(--muted); transition: transform 0.16s ease; }
.advanced-chev.open { transform: rotate(180deg); }
.advanced-preview { margin-left: auto; max-width: 52%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-family: var(--mono); font-size: 10.5px; color: var(--muted); }
.advanced-fields { margin-top: 11px; }

.ai-test-result { display: flex; align-items: flex-start; gap: 9px; padding: 10px 12px; border: 1px solid var(--line); border-left-width: 3px; border-radius: var(--radius); font-size: 12px; line-height: 1.55; }
.ai-test-result > svg { flex-shrink: 0; margin-top: 2px; }
.ai-test-result.is-ok { border-color: #BCD5C8; border-left-color: var(--ok); background: var(--ok-soft); color: #1b4f3f; }
.ai-test-result.is-error { border-color: #E4BDB5; border-left-color: var(--danger); background: var(--danger-soft); color: #783227; }
.ai-test-copy { min-width: 0; }
.ai-test-copy strong { display: block; font-size: 12.5px; font-weight: 600; color: var(--ink); }
.ai-test-copy p { margin-top: 2px; }
.ai-test-meta { font-family: var(--mono); font-size: 11px; color: var(--ink-2); }
.ai-test-reply { padding-top: 4px; border-top: 1px solid rgba(29, 42, 38, 0.13); color: var(--ink-2); }

.settings-footer { display: flex; align-items: center; gap: 8px; width: 100%; flex-wrap: wrap; }
.footer-right { display: flex; align-items: center; gap: 8px; margin-left: auto; }

@media (max-width: 600px) {
  .effort-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .ai-current { padding: 11px 12px; }
  .key-clear-btn { margin-left: 0; }
}
@media (max-width: 480px) {
  .settings-footer { align-items: stretch; }
  .footer-right { margin-left: 0; width: 100%; justify-content: flex-end; }
}
</style>
