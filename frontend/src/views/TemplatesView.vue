<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import {
  AlertTriangle,
  ChevronDown,
  LayoutTemplate,
  Loader2,
  Pencil,
  Plus,
  RefreshCw,
  RotateCcw,
  Search,
  Trash2,
  X,
} from 'lucide-vue-next'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import TemplateFormModal from '@/components/TemplateFormModal.vue'
import { api } from '@/api'
import { useTemplateFilterStore } from '@/stores/filters'
import { useUiStore } from '@/stores/ui'
import { confirmDialog } from '@/utils/confirm'
import { BODY_PARTS, MODALITIES } from '@/utils/constants'
import { formatDate, formatDateTime, text, truncate } from '@/utils/format'

const filters = useTemplateFilterStore()
const ui = useUiStore()

const templates = ref([])
const loading = ref(false)
const error = ref('')
const togglingId = ref(null)
const deletingId = ref(null)
let seq = 0
let keywordTimer = null

const formOpen = ref(false)
const editing = ref(null)
const saving = ref(false)
const formError = ref('')

const hasActiveFilters = computed(() => filters.keyword.trim().length > 0 || !!filters.modality)

const modalityTabs = computed(() => [
  { value: '', label: '全部' },
  ...MODALITIES.map((m) => ({ value: m, label: m })),
])

const emptyState = computed(() => {
  if (hasActiveFilters.value) {
    return {
      title: '没有符合条件的模板',
      description: '可以尝试更换关键词或检查模态，或清除筛选后查看全部模板。',
    }
  }
  return {
    title: '还没有报告模板',
    description: '将常用的影像所见、诊断意见与建议沉淀为模板，便于在报告工作台快速调用。',
  }
})

function isActive(t) {
  return !(t.isActive === false || t.isActive === 0)
}

function toggleLabel(t) {
  return isActive(t) ? '停用模板「' + t.name + '」' : '启用模板「' + t.name + '」'
}

async function load() {
  const current = ++seq
  loading.value = true
  error.value = ''
  try {
    const list = await api.templates.list({
      keyword: filters.keyword.trim(),
      modality: filters.modality,
    })
    if (current !== seq) return
    templates.value = Array.isArray(list) ? list : []
  } catch (e) {
    if (current !== seq) return
    error.value = e.message || '模板列表加载失败，请稍后重试。'
  } finally {
    if (current === seq) loading.value = false
  }
}

function onKeywordInput() {
  if (keywordTimer) clearTimeout(keywordTimer)
  keywordTimer = setTimeout(() => {
    keywordTimer = null
    load()
  }, 420)
}

function applySearch() {
  if (keywordTimer) {
    clearTimeout(keywordTimer)
    keywordTimer = null
  }
  load()
}

function clearKeyword() {
  if (keywordTimer) clearTimeout(keywordTimer)
  filters.keyword = ''
  applySearch()
}

function setModality(value) {
  if (filters.modality === value) return
  if (keywordTimer) {
    clearTimeout(keywordTimer)
    keywordTimer = null
  }
  filters.modality = value
  load()
}

function clearFilters() {
  filters.keyword = ''
  filters.modality = ''
  applySearch()
}

function openCreate() {
  editing.value = null
  formError.value = ''
  formOpen.value = true
}

function openEdit(t) {
  editing.value = t
  formError.value = ''
  formOpen.value = true
}

function closeForm() {
  if (saving.value) return
  formOpen.value = false
  editing.value = null
  formError.value = ''
}

async function submitTemplate(payload) {
  if (saving.value) return
  saving.value = true
  formError.value = ''
  const currentEdit = editing.value
  try {
    if (currentEdit) {
      await api.templates.update(currentEdit.id, payload)
      ui.success('模板已更新')
    } else {
      await api.templates.create(payload)
      ui.success('模板已创建')
    }
    formOpen.value = false
    editing.value = null
    await load()
  } catch (e) {
    formError.value = e.message || '保存模板失败，请稍后重试。'
  } finally {
    saving.value = false
  }
}

async function toggleActive(t) {
  if (togglingId.value !== null) return
  const next = !isActive(t)
  togglingId.value = t.id
  try {
    const updated = await api.templates.update(t.id, { isActive: next })
    if (updated && updated.id) {
      templates.value = templates.value.map((item) => (item.id === t.id ? { ...item, ...updated } : item))
    } else {
      await load()
    }
    ui.success(next ? '模板已启用' : '模板已停用')
  } catch (e) {
    ui.error(e.message || '更新模板状态失败，请稍后重试。')
  } finally {
    togglingId.value = null
  }
}

async function removeTemplate(t) {
  if (deletingId.value !== null || togglingId.value !== null) return
  const ok = await confirmDialog({
    title: '删除模板「' + t.name + '」？',
    message: '删除后无法恢复，该模板将不再出现在报告工作台的模板选择中。',
    details: ['已使用该模板生成的历史报告不受影响。'],
    confirmText: '确认删除',
    cancelText: '先不删除',
    tone: 'danger',
  })
  if (!ok) return
  deletingId.value = t.id
  try {
    await api.templates.remove(t.id)
    ui.success('模板已删除')
    await load()
  } catch (e) {
    ui.error(e.message || '删除模板失败，请稍后重试。')
  } finally {
    deletingId.value = null
  }
}

onMounted(load)
onBeforeUnmount(() => {
  seq += 1
  if (keywordTimer) clearTimeout(keywordTimer)
})
</script>

<template>
  <div class="page templates-page">
    <PageHeader
      title="报告模板"
      description="沉淀常用影像所见与诊断意见范式，在报告工作台生成 AI 草稿时直接调用。"
    >
      <template #actions>
        <button type="button" class="btn btn-quiet" :disabled="loading" @click="load()">
          <RefreshCw :size="15" :class="{ spin: loading }" />刷新
        </button>
        <button type="button" class="btn btn-primary" @click="openCreate">
          <Plus :size="16" />新建模板
        </button>
      </template>
    </PageHeader>

    <section class="tpl-filter-panel" aria-label="模板筛选">
      <form class="tpl-search" role="search" @submit.prevent="applySearch">
        <div class="tpl-search-box">
          <Search :size="16" aria-hidden="true" />
          <input
            v-model="filters.keyword"
            class="input tpl-search-input"
            type="search"
            autocomplete="off"
            placeholder="搜索模板名称、说明或检查项目"
            aria-label="搜索报告模板"
            @input="onKeywordInput"
            @keydown.enter.prevent="applySearch"
          />
          <button
            v-if="filters.keyword"
            type="button"
            class="tpl-search-clear"
            aria-label="清空搜索关键词"
            @click="clearKeyword"
          >
            <X :size="14" />
          </button>
        </div>
        <button type="submit" class="btn btn-soft btn-sm tpl-search-btn">检索</button>
      </form>

      <div class="tpl-filter-row">
        <div class="tpl-modality-filter">
          <span class="tpl-filter-label">检查模态</span>
          <div class="seg" role="group" aria-label="按检查模态筛选">
            <button
              v-for="tab in modalityTabs"
              :key="tab.value || 'all'"
              type="button"
              class="seg-btn"
              :class="{ active: filters.modality === tab.value }"
              :aria-pressed="filters.modality === tab.value"
              @click="setModality(tab.value)"
            >
              {{ tab.label }}
            </button>
          </div>
        </div>
        <button
          v-if="hasActiveFilters"
          type="button"
          class="btn btn-quiet btn-sm tpl-reset"
          @click="clearFilters"
        >
          <RotateCcw :size="13" />清除筛选
        </button>
        <span v-if="!loading && !error" class="tpl-result-count">共 <strong>{{ templates.length }}</strong> 个模板</span>
      </div>
    </section>

    <div v-if="loading" class="tpl-grid" aria-busy="true" aria-label="正在加载报告模板">
      <article v-for="n in 4" :key="n" class="tpl-card tpl-sk-card">
        <div class="tpl-sk-top">
          <SkeletonBlock width="34px" height="22px" />
          <SkeletonBlock width="52px" height="12px" />
        </div>
        <SkeletonBlock width="66%" height="24px" />
        <SkeletonBlock width="44%" height="12px" />
        <div class="tpl-sk-lines">
          <SkeletonBlock width="100%" height="13px" />
          <SkeletonBlock width="92%" height="13px" />
          <SkeletonBlock width="74%" height="13px" />
        </div>
        <div class="tpl-sk-foot">
          <SkeletonBlock width="150px" height="12px" />
          <SkeletonBlock width="110px" height="30px" />
        </div>
      </article>
    </div>

    <section v-else-if="error" class="panel tpl-error" role="alert">
      <div class="tpl-error-icon"><AlertTriangle :size="22" /></div>
      <h2>模板列表加载失败</h2>
      <p>{{ error }}</p>
      <button type="button" class="btn btn-primary btn-sm" @click="load()">重新加载</button>
    </section>

    <EmptyState v-else-if="!templates.length" :icon="hasActiveFilters ? Search : LayoutTemplate" :title="emptyState.title" :description="emptyState.description">
      <button v-if="hasActiveFilters" type="button" class="btn btn-soft btn-sm" @click="clearFilters">
        <RotateCcw :size="14" />清除筛选
      </button>
      <button v-else type="button" class="btn btn-primary btn-sm" @click="openCreate">
        <Plus :size="15" />新建第一个模板
      </button>
    </EmptyState>

    <div v-else class="tpl-grid">
      <article
        v-for="t in templates"
        :key="t.id"
        class="tpl-card"
        :class="{ 'is-inactive': !isActive(t) }"
      >
        <header class="tpl-card-head">
          <div class="tpl-head-main">
            <div class="tpl-labels">
              <span class="tpl-modality">{{ t.modality }}</span>
              <span class="tpl-bodypart">{{ t.bodyPart }}</span>
              <span v-if="t.examItem" class="tpl-examitem">{{ t.examItem }}</span>
            </div>
            <h2 class="tpl-name">{{ t.name }}</h2>
          </div>
          <button
            type="button"
            class="tpl-switch"
            :class="{ on: isActive(t) }"
            role="switch"
            :aria-checked="isActive(t)"
            :aria-label="toggleLabel(t)"
            :disabled="togglingId !== null"
            @click="toggleActive(t)"
          >
            <span class="tpl-switch-dot" aria-hidden="true"></span>
            <Loader2 v-if="togglingId === t.id" :size="12" class="spin" />
            {{ isActive(t) ? '已启用' : '已停用' }}
          </button>
        </header>

        <p v-if="t.description" class="tpl-desc">{{ t.description }}</p>

        <div class="tpl-preview">
          <div class="tpl-preview-row">
            <span class="tpl-preview-label">影像所见</span>
            <p class="tpl-preview-text">{{ truncate(t.findingsTemplate, 92) }}</p>
          </div>
          <div class="tpl-preview-row">
            <span class="tpl-preview-label">诊断意见</span>
            <p class="tpl-preview-text">{{ truncate(t.impressionTemplate, 62) }}</p>
          </div>
        </div>

        <details class="tpl-details">
          <summary>
            <span>查看完整模板</span>
            <ChevronDown :size="14" aria-hidden="true" />
          </summary>
          <div class="tpl-full">
            <section>
              <h3>影像所见</h3>
              <p class="pre-wrap">{{ text(t.findingsTemplate) }}</p>
            </section>
            <section>
              <h3>诊断意见</h3>
              <p class="pre-wrap">{{ text(t.impressionTemplate) }}</p>
            </section>
            <section v-if="t.recommendationTemplate">
              <h3>建议</h3>
              <p class="pre-wrap">{{ t.recommendationTemplate }}</p>
            </section>
          </div>
        </details>

        <footer class="tpl-foot">
          <div class="tpl-meta">
            <span class="tpl-uses">使用 <strong>{{ t.useCount || 0 }}</strong> 次</span>
            <span class="tpl-meta-sep">·</span>
            <span>{{ text(t.creatorName) }} · 更新于 {{ formatDateTime(t.updatedAt || t.createdAt) }}</span>
          </div>
          <div class="tpl-actions">
            <button type="button" class="btn btn-sm btn-soft" @click="openEdit(t)">
              <Pencil :size="13" />编辑
            </button>
            <button
              type="button"
              class="btn btn-sm btn-quiet tpl-delete"
              :disabled="deletingId === t.id || togglingId !== null"
              @click="removeTemplate(t)"
            >
              <Loader2 v-if="deletingId === t.id" :size="13" class="spin" />
              <Trash2 v-else :size="13" />删除
            </button>
          </div>
        </footer>
      </article>
    </div>

    <TemplateFormModal
      :open="formOpen"
      :template="editing"
      :busy="saving"
      :error="formError"
      @close="closeForm"
      @submit="submitTemplate"
      @clear-error="formError = ''"
    />
  </div>
</template>

<style scoped>
.templates-page { display: flex; flex-direction: column; gap: 16px; }

.tpl-filter-panel {
  background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius);
  box-shadow: var(--shadow-sm); padding: 13px 18px 12px; display: flex; flex-direction: column; gap: 10px;
}
.tpl-search { display: flex; align-items: center; gap: 8px; }
.tpl-search-box { position: relative; flex: 1; min-width: 0; }
.tpl-search-box > svg { position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: var(--muted); pointer-events: none; }
.tpl-search-input { height: 38px; padding-left: 35px; padding-right: 36px; background: var(--surface-2); }
.tpl-search-input::-webkit-search-cancel-button { display: none; }
.tpl-search-clear {
  position: absolute; right: 5px; top: 50%; transform: translateY(-50%);
  width: 28px; height: 28px; display: inline-flex; align-items: center; justify-content: center;
  border: 0; border-radius: 3px; color: var(--muted); background: transparent;
}
.tpl-search-clear:hover { background: var(--paper-2); color: var(--ink); }
.tpl-search-btn { height: 38px; min-width: 58px; }
.tpl-filter-row { display: flex; align-items: center; flex-wrap: wrap; gap: 10px 16px; padding-top: 10px; border-top: 1px dashed var(--line); }
.tpl-modality-filter { display: flex; align-items: center; gap: 10px; }
.tpl-filter-label { font-size: 12px; color: var(--muted); letter-spacing: 0.06em; }
.tpl-reset { margin-left: 2px; }
.tpl-result-count { margin-left: auto; font-size: 12px; color: var(--muted); white-space: nowrap; }
.tpl-result-count strong { font-family: var(--serif); font-size: 15px; font-weight: 600; color: var(--ink); }

.tpl-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 14px; align-items: start; }
.tpl-card {
  background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius);
  box-shadow: var(--shadow-sm); padding: 18px 20px 14px; display: flex; flex-direction: column; gap: 12px;
  min-width: 0; transition: border-color 0.15s ease;
}
.tpl-card:hover { border-color: var(--line-strong); }
.tpl-card.is-inactive { background: var(--paper); box-shadow: none; }
.tpl-card.is-inactive .tpl-name, .tpl-card.is-inactive .tpl-preview-text { color: var(--ink-2); }
.tpl-card-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 14px; }
.tpl-head-main { min-width: 0; }
.tpl-labels { display: flex; align-items: center; flex-wrap: wrap; gap: 6px; margin-bottom: 7px; }
.tpl-modality {
  display: inline-flex; align-items: center; justify-content: center; min-width: 30px; height: 21px; padding: 0 5px;
  background: var(--pine); color: #F6F3E9; font-family: var(--mono); font-size: 11px; font-weight: 600; letter-spacing: 0.05em;
  border-radius: 2px;
}
.tpl-card.is-inactive .tpl-modality { background: var(--muted); }
.tpl-bodypart { font-size: 11.5px; color: var(--ink-2); border: 1px solid var(--line-strong); padding: 1px 6px; border-radius: 2px; line-height: 1.4; }
.tpl-examitem { font-size: 11.5px; color: var(--muted); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; max-width: 210px; }
.tpl-name { font-family: var(--serif); font-size: 21px; font-weight: 600; line-height: 1.35; letter-spacing: 0.01em; margin: 0; overflow-wrap: anywhere; }
.tpl-switch {
  flex-shrink: 0; display: inline-flex; align-items: center; gap: 5px;
  border: 1px solid var(--line); background: var(--paper); color: var(--muted);
  font-size: 11.5px; padding: 3px 8px 3px 7px; border-radius: 20px; line-height: 1.4; white-space: nowrap;
}
.tpl-switch:hover:not(:disabled) { border-color: var(--line-strong); color: var(--ink-2); }
.tpl-switch:disabled { opacity: 0.6; cursor: not-allowed; }
.tpl-switch-dot { width: 6px; height: 6px; border-radius: 50%; background: var(--line-strong); }
.tpl-switch.on { color: var(--pine-deep); border-color: #B9CEC5; background: var(--pine-soft); }
.tpl-switch.on .tpl-switch-dot { background: var(--pine); }

.tpl-desc { font-size: 12.5px; line-height: 1.7; color: var(--ink-2); margin: 0; }
.tpl-preview { border-left: 2px solid var(--line-strong); padding: 1px 0 1px 11px; display: flex; flex-direction: column; gap: 8px; }
.tpl-preview-row { display: flex; align-items: baseline; gap: 10px; }
.tpl-preview-label { flex: 0 0 52px; font-size: 11px; color: var(--muted); letter-spacing: 0.03em; }
.tpl-preview-text { margin: 0; font-size: 13px; line-height: 1.75; color: var(--ink); overflow-wrap: anywhere; }

.tpl-details { border-top: 1px dashed var(--line); padding-top: 8px; }
.tpl-details summary {
  list-style: none; display: inline-flex; align-items: center; gap: 4px;
  cursor: pointer; font-size: 12px; color: var(--pine-deep); padding: 2px 0; user-select: none;
}
.tpl-details summary::-webkit-details-marker { display: none; }
.tpl-details summary:hover { text-decoration: underline; text-underline-offset: 3px; }
.tpl-details summary svg { transition: transform 0.15s ease; }
.tpl-details[open] summary svg { transform: rotate(180deg); }
.tpl-full { margin-top: 8px; padding: 12px 13px; background: var(--paper); border: 1px solid var(--line); border-radius: 2px; display: flex; flex-direction: column; gap: 12px; }
.tpl-full h3 { margin: 0 0 3px; font-size: 11px; font-weight: 500; letter-spacing: 0.08em; color: var(--muted); }
.tpl-full p { margin: 0; font-family: var(--serif); font-size: 13.5px; line-height: 1.85; color: var(--ink); overflow-wrap: anywhere; }

.tpl-foot { display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap; padding-top: 10px; border-top: 1px solid var(--line); margin-top: auto; }
.tpl-meta { display: flex; align-items: center; flex-wrap: wrap; gap: 5px; font-size: 11.5px; color: var(--muted); }
.tpl-uses { color: var(--ink-2); }
.tpl-uses strong { font-family: var(--serif); font-size: 15px; font-weight: 600; color: var(--ink); }
.tpl-meta-sep { color: var(--line-strong); }
.tpl-actions { display: flex; align-items: center; gap: 4px; }
.tpl-delete:hover:not(:disabled) { color: var(--danger); background: var(--danger-soft); }

.tpl-sk-card { gap: 11px; }
.tpl-sk-top { display: flex; align-items: center; justify-content: space-between; }
.tpl-sk-lines { display: flex; flex-direction: column; gap: 7px; padding-top: 2px; }
.tpl-sk-foot { display: flex; align-items: center; justify-content: space-between; padding-top: 10px; border-top: 1px solid var(--line); }

.tpl-error { padding: 54px 16px 58px; text-align: center; }
.tpl-error-icon { width: 48px; height: 48px; margin: 0 auto 12px; border-radius: 50%; display: flex; align-items: center; justify-content: center; color: var(--danger); background: var(--danger-soft); }
.tpl-error h2 { font-size: 19px; margin-bottom: 6px; }
.tpl-error p { color: var(--ink-2); font-size: 13px; margin: 0 auto 16px; max-width: 520px; }

@media (max-width: 1080px) {
  .tpl-grid { grid-template-columns: 1fr; }
}
@media (max-width: 640px) {
  .tpl-filter-panel { padding: 12px 12px 10px; }
  .tpl-result-count { margin-left: 0; }
  .tpl-card { padding: 15px 14px 12px; }
  .tpl-card-head { flex-direction: column-reverse; gap: 8px; }
  .tpl-switch { align-self: flex-end; }
  .tpl-name { font-size: 19px; }
  .tpl-foot { flex-direction: column; align-items: flex-start; }
}
</style>
