<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { AlertTriangle, ArrowRight, ClipboardList, Plus, RotateCcw, Search, X } from 'lucide-vue-next'
import { api } from '@/api'
import { useAuthStore } from '@/stores/auth'
import { useStudyFilterStore } from '@/stores/filters'
import { useUiStore } from '@/stores/ui'
import PageHeader from '@/components/PageHeader.vue'
import StatusPill from '@/components/StatusPill.vue'
import QcBadge from '@/components/QcBadge.vue'
import EmptyState from '@/components/EmptyState.vue'
import Pagination from '@/components/Pagination.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import StudyCreateModal from '@/components/StudyCreateModal.vue'
import { BODY_PARTS, MODALITIES, STUDY_STATUS } from '@/utils/constants'
import { formatDate, formatDateTime, patientMeta, text } from '@/utils/format'

const router = useRouter()
const auth = useAuthStore()
const filters = useStudyFilterStore()
const ui = useUiStore()

const data = ref(null)
const loading = ref(true)
const error = ref('')
const listRef = ref(null)
const createOpen = ref(false)
const modalityTabs = [{ value: '', label: '全部' }, ...MODALITIES.map((m) => ({ value: m, label: m }))]

let requestSeq = 0
let keywordTimer = null

const hasActiveFilter = computed(() =>
  Boolean(filters.keyword.trim() || filters.status || filters.modality || filters.bodyPart || filters.assignedToMe || filters.urgent),
)

async function load(scrollToTop = false) {
  const seq = ++requestSeq
  loading.value = true
  error.value = ''
  try {
    const res = await api.studies.list({
      keyword: filters.keyword.trim(),
      status: filters.status,
      modality: filters.modality,
      bodyPart: filters.bodyPart,
      assignedToMe: filters.assignedToMe,
      urgent: filters.urgent,
      page: filters.page,
      size: filters.size,
    })
    if (seq !== requestSeq) return
    const page = res || {}
    data.value = {
      items: Array.isArray(page.items) ? page.items : [],
      total: Number(page.total || 0),
      page: Number(page.page || filters.page),
      size: Number(page.size || filters.size),
      pages: Number(page.pages || 0),
    }
    if (page.page) filters.page = page.page
  } catch (err) {
    if (seq !== requestSeq) return
    error.value = (err && err.message) || '检查列表加载失败，请稍后重试'
  } finally {
    if (seq === requestSeq) loading.value = false
  }
  if (scrollToTop && seq === requestSeq) {
    await nextTick()
    if (listRef.value && typeof listRef.value.scrollIntoView === 'function') {
      listRef.value.scrollIntoView({ block: 'start', behavior: 'smooth' })
    }
  }
}

function clearKeywordTimer() {
  if (keywordTimer) {
    clearTimeout(keywordTimer)
    keywordTimer = null
  }
}

function applyFilters() {
  clearKeywordTimer()
  filters.page = 1
  load()
}

function onKeywordInput() {
  clearKeywordTimer()
  keywordTimer = setTimeout(() => {
    keywordTimer = null
    filters.page = 1
    load()
  }, 320)
}

function clearKeyword() {
  filters.keyword = ''
  applyFilters()
}

function resetFilters() {
  clearKeywordTimer()
  filters.reset()
  load()
}

function setModality(value) {
  if (filters.modality === value) return
  filters.modality = value
  applyFilters()
}

function onPageChange(page) {
  if (page === filters.page) return
  filters.page = page
  load(true)
}

function onSizeChange(size) {
  if (size === filters.size) return
  filters.size = size
  filters.page = 1
  load(true)
}

function canWrite(study) {
  if (auth.role === 'REVIEWER') return false
  return ['WAITING', 'DRAFT', 'REJECTED'].includes(study.status)
}

function actionLabel(study) {
  if (!canWrite(study)) return '查看'
  if (study.status === 'DRAFT') return '继续书写'
  if (study.status === 'REJECTED') return '修订报告'
  return '写报告'
}

function goReport(studyId) {
  if (studyId) router.push('/reports/' + studyId)
}

function onRowKey(event, studyId) {
  if (event.target !== event.currentTarget) return
  if (event.key === 'Enter' || event.key === ' ') {
    event.preventDefault()
    goReport(studyId)
  }
}

function onCreated(created) {
  createOpen.value = false
  filters.reset()
  clearKeywordTimer()
  load()
  ui.success(created && created.patientName ? '检查已创建：' + created.patientName : '检查已创建')
}

onMounted(() => load())
onBeforeUnmount(() => {
  clearKeywordTimer()
  requestSeq += 1
})
</script>

<template>
  <div class="page studies-page">
    <PageHeader title="检查列表" description="检索科室影像检查，进入报告工作台完成书写、质控与审核。">
      <template #actions>
        <button type="button" class="btn btn-primary" @click="createOpen = true">
          <Plus :size="16" />新建检查
        </button>
      </template>
    </PageHeader>

    <section class="filter-panel" aria-label="检查筛选">
      <div class="filter-row">
        <div class="search-box">
          <Search :size="16" aria-hidden="true" />
          <input
            v-model="filters.keyword"
            class="input search-input"
            type="search"
            autocomplete="off"
            placeholder="搜索患者姓名、检查号或检查项目"
            aria-label="搜索检查"
            @input="onKeywordInput"
            @keydown.enter.prevent="applyFilters"
          />
          <button v-if="filters.keyword" type="button" class="search-clear" aria-label="清空搜索关键词" @click="clearKeyword">
            <X :size="14" />
          </button>
        </div>
        <select v-model="filters.status" class="select filter-select" aria-label="按状态筛选" @change="applyFilters">
          <option value="">全部状态</option>
          <option v-for="(meta, key) in STUDY_STATUS" :key="key" :value="key">{{ meta.label }}</option>
        </select>
        <select v-model="filters.bodyPart" class="select filter-select filter-part" aria-label="按检查部位筛选" @change="applyFilters">
          <option value="">全部部位</option>
          <option v-for="part in BODY_PARTS" :key="part" :value="part">{{ part }}</option>
        </select>
      </div>
      <div class="filter-row filter-row-lower">
        <div class="modality-filter">
          <span class="filter-label">模态</span>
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
        <div class="filter-toggles">
          <label class="checkbox">
            <input v-model="filters.assignedToMe" type="checkbox" @change="applyFilters" />仅看我负责
          </label>
          <label class="checkbox">
            <input v-model="filters.urgent" type="checkbox" @change="applyFilters" />仅加急
          </label>
        </div>
        <button type="button" class="btn btn-quiet btn-sm reset-btn" :disabled="!hasActiveFilter" @click="resetFilters">
          <RotateCcw :size="13" />重置筛选
        </button>
      </div>
    </section>

    <section ref="listRef" class="panel list-panel" aria-labelledby="studies-list-title">
      <header class="panel-head list-head">
        <div class="panel-head-left">
          <h2 id="studies-list-title" class="panel-title">检查记录</h2>
          <span v-if="!loading && !error && data" class="count-tag">{{ data.total }}</span>
        </div>
        <span class="panel-sub">按检查时间倒序</span>
      </header>

      <div v-if="loading" class="list-skeleton" aria-busy="true" aria-label="正在加载检查列表">
        <div v-for="n in 6" :key="n" class="sk-row">
          <div class="sk-cell"><SkeletonBlock width="72px" height="15px" /><SkeletonBlock width="52px" height="10px" /></div>
          <div class="sk-cell"><SkeletonBlock width="42%" height="11px" /><SkeletonBlock width="84%" height="15px" /><SkeletonBlock width="38%" height="10px" /></div>
          <div class="sk-cell"><SkeletonBlock width="76px" height="14px" /><SkeletonBlock width="44px" height="10px" /></div>
          <div class="sk-cell"><SkeletonBlock width="52px" height="13px" /></div>
          <div class="sk-cell"><SkeletonBlock width="64px" height="22px" /></div>
          <div class="sk-cell"><SkeletonBlock width="62px" height="24px" /></div>
          <div class="sk-cell sk-end"><SkeletonBlock width="64px" height="28px" /></div>
        </div>
      </div>

      <div v-else-if="error" class="list-error" role="alert">
        <div class="list-error-icon"><AlertTriangle :size="21" /></div>
        <h3>检查列表加载失败</h3>
        <p>{{ error }}</p>
        <button type="button" class="btn btn-primary btn-sm" @click="load()">重新加载</button>
      </div>

      <template v-else-if="data">
        <div v-if="data.items.length" class="table-wrap">
          <table class="data-table studies-table">
            <caption class="sr-only">影像检查列表，按检查时间倒序</caption>
            <thead>
              <tr>
                <th scope="col">患者</th>
                <th scope="col">检查</th>
                <th scope="col">检查时间</th>
                <th scope="col">书写医师</th>
                <th scope="col">状态</th>
                <th scope="col">质控</th>
                <th scope="col" class="cell-actions">操作</th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="study in data.items"
                :key="study.id"
                class="clickable"
                tabindex="0"
                role="link"
                :aria-label="'打开 ' + study.patientName + ' 的检查报告工作台'"
                @click="goReport(study.id)"
                @keydown="onRowKey($event, study.id)"
              >
                <td class="col-patient">
                  <div class="patient-line">
                    <span class="patient-name">{{ study.patientName }}</span>
                    <span v-if="study.urgent" class="urgent-chip">加急</span>
                  </div>
                  <div class="cell-sub">
                    {{ patientMeta(study.gender, study.age) }}<template v-if="study.patientNo"> · {{ study.patientNo }}</template>
                  </div>
                </td>
                <td class="col-exam">
                  <div class="accession mono">{{ study.accessionNo }}</div>
                  <div class="cell-main exam-name">{{ study.examItem }}</div>
                  <div class="cell-sub">{{ study.modality }} · {{ study.bodyPart }}</div>
                </td>
                <td class="col-time nowrap">
                  <div class="num">{{ formatDate(study.examDate) }}</div>
                  <div class="cell-sub">{{ formatDateTime(study.examDate).slice(11) }}</div>
                </td>
                <td class="col-doctor">
                  <span :class="{ muted: !study.doctorName }">{{ text(study.doctorName, '未分配') }}</span>
                </td>
                <td class="col-status"><StatusPill :status="study.status" /></td>
                <td class="col-qc"><QcBadge :score="study.qcScore" :level="study.qcLevel" /></td>
                <td class="cell-actions col-action">
                  <button
                    type="button"
                    class="btn btn-sm row-action"
                    :class="canWrite(study) ? 'btn-soft' : 'btn-ghost'"
                    :aria-label="actionLabel(study) + '：' + study.patientName"
                    @click.stop="goReport(study.id)"
                    @keydown.stop
                  >
                    {{ actionLabel(study) }}<ArrowRight :size="13" />
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <EmptyState
          v-else
          :icon="hasActiveFilter ? Search : ClipboardList"
          :title="hasActiveFilter ? '没有符合条件的检查' : '还没有检查记录'"
          :description="hasActiveFilter ? '可尝试调整关键词或筛选条件，或重置后查看全部检查。' : '登记第一份影像检查后，即可开始书写报告。'"
        >
          <button v-if="hasActiveFilter" type="button" class="btn" @click="resetFilters">
            <RotateCcw :size="14" />重置筛选
          </button>
          <button type="button" class="btn btn-primary" @click="createOpen = true">
            <Plus :size="15" />新建检查
          </button>
        </EmptyState>

        <div v-if="data.items.length" class="list-foot">
          <Pagination
            :page="filters.page"
            :size="filters.size"
            :total="data.total"
            :pages="data.pages"
            @update:page="onPageChange"
            @update:size="onSizeChange"
          />
        </div>
      </template>
    </section>

    <StudyCreateModal :open="createOpen" @close="createOpen = false" @created="onCreated" />
  </div>
</template>

<style scoped>
.studies-page { display: flex; flex-direction: column; gap: 16px; }

/* 筛选条 */
.filter-panel { background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius); box-shadow: var(--shadow-sm); padding: 14px 18px 12px; display: flex; flex-direction: column; gap: 10px; }
.filter-row { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.filter-row-lower { gap: 14px 20px; padding-top: 10px; border-top: 1px dashed var(--line); }
.search-box { position: relative; flex: 1 1 300px; min-width: 220px; }
.search-box > svg { position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: var(--muted); pointer-events: none; }
.search-input { height: 38px; padding-left: 35px; padding-right: 34px; background: var(--surface-2); }
.search-input::-webkit-search-cancel-button { display: none; }
.search-clear { position: absolute; right: 5px; top: 50%; transform: translateY(-50%); width: 28px; height: 28px; display: inline-flex; align-items: center; justify-content: center; border: 0; border-radius: 3px; color: var(--muted); background: transparent; }
.search-clear:hover { background: var(--paper-2); color: var(--ink); }
.filter-select { width: 136px; height: 38px; flex-shrink: 0; }
.filter-part { width: 150px; }
.filter-label { font-size: 12px; color: var(--muted); letter-spacing: 0.06em; flex-shrink: 0; }
.modality-filter { display: flex; align-items: center; gap: 10px; }
.filter-toggles { display: flex; align-items: center; gap: 18px; }
.filter-toggles .checkbox { font-size: 12.5px; color: var(--ink-2); }
.reset-btn { margin-left: auto; }

/* 列表 */
.list-panel { scroll-margin-top: 74px; overflow: hidden; }
.list-head { padding-bottom: 12px; }
.studies-table { min-width: 900px; }
.studies-table th { padding: 9px 10px; }
.studies-table th:first-child, .studies-table td:first-child { padding-left: 20px; }
.studies-table th:last-child, .studies-table td:last-child { padding-right: 20px; }
.studies-table td { padding: 11px 10px; }
.studies-table tbody tr:hover .patient-name { color: var(--pine-deep); }
.patient-line { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }
.patient-name { font-family: var(--serif); font-size: 16.5px; font-weight: 600; letter-spacing: 0.02em; color: var(--ink); line-height: 1.3; transition: color 0.13s ease; }
.accession { font-size: 10.5px; color: var(--muted); letter-spacing: 0.02em; line-height: 1.3; }
.exam-name { margin-top: 1px; font-size: 13px; }
.col-exam { min-width: 190px; }
.col-patient { min-width: 122px; }
.col-time { width: 96px; }
.col-doctor { white-space: nowrap; font-size: 12.5px; color: var(--ink-2); }
.col-action { width: 100px; }
.row-action { min-width: 64px; }
.list-foot { padding: 8px 16px 12px; border-top: 1px solid var(--line); }

/* 骨架 */
.list-skeleton { overflow: hidden; }
.sk-row { display: grid; grid-template-columns: 1.15fr 2.1fr 1fr .75fr .85fr .85fr .8fr; gap: 18px; align-items: center; padding: 14px 20px; border-top: 1px solid var(--line); }
.sk-cell { display: flex; flex-direction: column; gap: 6px; min-width: 0; }
.sk-end { align-items: flex-end; }

/* 错误 */
.list-error { display: flex; flex-direction: column; align-items: center; text-align: center; padding: 46px 20px 50px; gap: 7px; }
.list-error-icon { width: 44px; height: 44px; border: 1px solid var(--line); border-radius: 50%; display: grid; place-items: center; color: var(--amber); background: var(--surface-2); margin-bottom: 4px; }
.list-error h3 { font-family: var(--serif); font-size: 19px; font-weight: 600; color: var(--ink); }
.list-error p { font-size: 12.5px; color: var(--ink-2); max-width: 460px; line-height: 1.7; }
.list-error .btn { margin-top: 8px; }

@media (max-width: 1180px) {
  .col-doctor, .sk-row > :nth-child(4) { display: none; }
  .sk-row { grid-template-columns: 1.15fr 2.1fr 1fr .85fr .85fr .8fr; }
}
@media (max-width: 900px) {
  .filter-select, .filter-part { flex: 1 1 130px; width: auto; }
  .filter-toggles { flex-wrap: wrap; }
  .reset-btn { margin-left: 0; }
  .sk-row { grid-template-columns: 1.15fr 2fr 1fr .8fr .8fr; }
  .sk-row > :nth-child(5) { display: none; }
}
@media (max-width: 680px) {
  .filter-panel { padding: 12px 14px 11px; }
  .filter-row-lower { align-items: flex-start; gap: 10px 14px; }
  .modality-filter { width: 100%; overflow-x: auto; }
  .filter-toggles { width: 100%; gap: 14px; }
  .reset-btn { margin-left: auto; }
  .sk-row { grid-template-columns: 1fr 1.6fr .8fr; }
  .sk-row > :nth-child(n + 4) { display: none; }
}
</style>
