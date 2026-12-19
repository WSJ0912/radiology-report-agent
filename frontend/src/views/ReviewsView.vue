<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import {
  Archive,
  ArrowRight,
  Clock3,
  ClipboardCheck,
  FileSearch,
  Hourglass,
  RefreshCw,
  Search,
  UserRound,
  X,
  AlertTriangle,
} from 'lucide-vue-next'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'
import StatusPill from '@/components/StatusPill.vue'
import QcBadge from '@/components/QcBadge.vue'
import Pagination from '@/components/Pagination.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import { api } from '@/api'
import { useAuthStore } from '@/stores/auth'
import { useReviewFilterStore } from '@/stores/filters'
import { formatDateTime, patientMeta, text, truncate } from '@/utils/format'

const router = useRouter()
const auth = useAuthStore()
const filters = useReviewFilterStore()

const loading = ref(false)
const error = ref('')
const data = ref(null)
let seq = 0

const scopeTabs = computed(() => [
  { key: 'pending', label: auth.isAdmin ? '待审核' : '待我审核' },
  { key: 'reviewed', label: auth.isAdmin ? '已审核记录' : '我审核的' },
])

const scopeDescription = computed(() => {
  if (filters.scope === 'pending') {
    return auth.isAdmin
      ? '全部已提交、等待审核的报告，按提交时间由早到晚排列。'
      : '已提交、等待您审核的报告，按提交时间由早到晚排列。'
  }
  return auth.isAdmin
    ? '已审核完成的报告，按审核时间由近到远排列。'
    : '您已审核完成的报告，按审核时间由近到远排列。'
})

const hasKeyword = computed(() => filters.keyword.trim().length > 0)

const emptyState = computed(() => {
  if (hasKeyword.value) {
    return {
      title: '没有找到匹配的审核记录',
      description: '可以尝试更换患者姓名、检查号或检查项目关键词。',
    }
  }
  if (filters.scope === 'pending') {
    return {
      title: auth.isAdmin ? '当前没有待审核报告' : '待审核队列已清空',
      description: auth.isAdmin
        ? '医生提交报告后会出现在这里，可稍后刷新查看。'
        : '目前没有等待您审核的报告，新的提交会出现在这里。',
    }
  }
  return {
    title: '暂无已审核记录',
    description: '完成审核后，记录会在此处留存，方便回顾审核意见与质控结果。',
  }
})

function waitLabel(value) {
  if (!value) return ''
  const time = new Date(value).getTime()
  if (!Number.isFinite(time)) return ''
  const minutes = Math.floor((Date.now() - time) / 60000)
  if (minutes < 1) return '刚刚提交'
  if (minutes < 60) return '已等待 ' + minutes + ' 分钟'
  const hours = Math.floor(minutes / 60)
  if (hours < 24) return '已等待 ' + hours + ' 小时'
  const days = Math.floor(hours / 24)
  return '已等待 ' + days + ' 天'
}

async function load() {
  const current = ++seq
  loading.value = true
  error.value = ''
  try {
    const res = await api.reviews.list({
      scope: filters.scope,
      keyword: filters.keyword.trim(),
      page: filters.page,
      size: filters.size,
    })
    if (current !== seq) return
    if (res.pages && res.pages > 0 && filters.page > res.pages) {
      filters.page = res.pages
      return load()
    }
    data.value = res
  } catch (e) {
    if (current !== seq) return
    error.value = e.message || '审核列表加载失败，请稍后重试。'
  } finally {
    if (current === seq) loading.value = false
  }
}

function setScope(next) {
  if (next === filters.scope) return
  filters.scope = next
  filters.page = 1
  load()
}

function applySearch() {
  filters.page = 1
  load()
}

function clearKeyword() {
  if (!filters.keyword) return
  filters.keyword = ''
  applySearch()
}

function clearAll() {
  filters.keyword = ''
  filters.page = 1
  load()
}

function onPageChange(page) {
  filters.page = page
  load()
}

function onSizeChange(size) {
  filters.size = size
  filters.page = 1
  load()
}

function openReview(item) {
  router.push({ name: 'report', params: { studyId: item.studyId } })
}

function onScopeKeydown(event, index) {
  if (event.key !== 'ArrowRight' && event.key !== 'ArrowLeft') return
  event.preventDefault()
  const next = (index + (event.key === 'ArrowRight' ? 1 : scopeTabs.value.length - 1)) % scopeTabs.value.length
  setScope(scopeTabs.value[next].key)
}

onMounted(load)
onBeforeUnmount(() => { seq += 1 })
</script>

<template>
  <div class="page reviews-page">
    <PageHeader
      title="审核中心"
      description="审阅已提交的影像报告，核对质控结果与诊断意见，完成通过或退回。"
    >
      <template #actions>
        <button type="button" class="btn btn-quiet" :disabled="loading" @click="load()">
          <RefreshCw :size="15" :class="{ spin: loading }" />刷新
        </button>
      </template>
    </PageHeader>

    <div class="review-toolbar">
      <div class="tabs review-tabs" role="tablist" aria-label="审核范围">
        <button
          v-for="(tab, index) in scopeTabs"
          :key="tab.key"
          type="button"
          role="tab"
          class="tab-btn"
          :class="{ active: filters.scope === tab.key }"
          :aria-selected="filters.scope === tab.key"
          :tabindex="filters.scope === tab.key ? 0 : -1"
          @click="setScope(tab.key)"
          @keydown="onScopeKeydown($event, index)"
        >
          <component :is="tab.key === 'pending' ? Clock3 : Archive" :size="15" />{{ tab.label }}
          <span v-if="filters.scope === tab.key && data" class="tab-count">{{ data.total }}</span>
        </button>
      </div>

      <form class="review-search" role="search" @submit.prevent="applySearch">
        <div class="review-search-box">
          <Search :size="15" aria-hidden="true" />
          <input
            v-model="filters.keyword"
            class="input review-search-input"
            type="search"
            autocomplete="off"
            placeholder="患者姓名、检查号或检查项目"
            aria-label="搜索审核记录"
          />
          <button
            v-if="filters.keyword"
            type="button"
            class="search-clear"
            aria-label="清空搜索关键词"
            @click="clearKeyword"
          >
            <X :size="14" />
          </button>
        </div>
        <button type="submit" class="btn btn-soft btn-sm review-search-btn">检索</button>
      </form>
    </div>

    <div class="review-order">
      <p>
        <component :is="filters.scope === 'pending' ? Clock3 : Archive" :size="14" aria-hidden="true" />
        {{ scopeDescription }}
      </p>
      <span v-if="!loading && !error && data" class="review-total">共 <strong>{{ data.total }}</strong> 份</span>
    </div>

    <section class="panel review-panel" aria-label="审核记录">
      <div v-if="loading" class="review-skeleton" aria-busy="true" aria-label="正在加载审核记录">
        <div v-for="n in 3" :key="n" class="review-sk-card">
          <div class="review-sk-head">
            <SkeletonBlock width="118px" height="21px" />
            <SkeletonBlock width="68px" height="18px" />
            <div class="flex-1"></div>
            <SkeletonBlock width="78px" height="24px" />
          </div>
          <SkeletonBlock width="44%" height="12px" />
          <SkeletonBlock width="84%" height="13px" />
          <div class="review-sk-foot">
            <SkeletonBlock width="210px" height="11px" />
            <SkeletonBlock width="96px" height="30px" />
          </div>
        </div>
      </div>

      <div v-else-if="error" class="review-error" role="alert">
        <div class="review-error-icon"><AlertTriangle :size="22" /></div>
        <h2>审核记录加载失败</h2>
        <p>{{ error }}</p>
        <button type="button" class="btn btn-primary btn-sm" @click="load()">重新加载</button>
      </div>

      <template v-else-if="data">
        <EmptyState
          v-if="!data.items.length"
          :icon="hasKeyword ? FileSearch : (filters.scope === 'pending' ? ClipboardCheck : Archive)"
          :title="emptyState.title"
          :description="emptyState.description"
        >
          <button v-if="hasKeyword" type="button" class="btn btn-soft btn-sm" @click="clearAll">
            <X :size="14" />清除检索词
          </button>
          <router-link v-else to="/workbench" class="btn btn-quiet btn-sm">返回工作台</router-link>
        </EmptyState>

        <ul v-else class="review-list">
          <li
            v-for="item in data.items"
            :key="item.reportId"
            class="review-card"
            :class="{ 'is-urgent': item.urgent }"
          >
            <div class="review-rail" aria-hidden="true"></div>
            <div class="review-main">
              <div class="review-head">
                <div class="review-identity">
                  <span class="review-name">{{ item.patientName }}</span>
                  <span class="review-dem">{{ patientMeta(item.gender, item.age) }}</span>
                  <span v-if="item.urgent" class="urgent-chip">加急</span>
                  <span class="review-mod">{{ item.modality }} · {{ item.bodyPart }}</span>
                </div>
                <div class="review-badges">
                  <StatusPill v-if="filters.scope === 'reviewed'" :status="item.reportStatus" type="report" />
                  <QcBadge :score="item.qcScore" :level="item.qcLevel" />
                  <span v-if="item.aiGenerated" class="tag tag-amber">AI 辅助</span>
                </div>
              </div>

              <div class="review-exam-line">
                <span class="review-exam-item">{{ text(item.examItem) }}</span>
                <span class="review-sep">·</span>
                <span class="mono review-accession">{{ item.accessionNo }}</span>
                <span class="review-sep">·</span>
                <span>检查 {{ formatDateTime(item.examDate) }}</span>
              </div>

              <p class="review-preview">
                <span class="review-preview-label">诊断意见</span>
                <span class="review-preview-text">{{ truncate(item.impressionPreview || '未填写诊断意见', 120) }}</span>
              </p>

              <div class="review-foot">
                <div class="review-meta">
                  <span><UserRound :size="13" aria-hidden="true" />书写 {{ text(item.doctorName) }}</span>
                  <span>提交 {{ formatDateTime(item.submittedAt) }}</span>
                  <span v-if="filters.scope === 'pending' && item.submittedAt" class="review-wait">
                    <Hourglass :size="13" aria-hidden="true" />{{ waitLabel(item.submittedAt) }}
                  </span>
                  <span v-if="filters.scope === 'reviewed'">
                    审核 {{ text(item.reviewerName) }}<template v-if="item.reviewedAt"> · {{ formatDateTime(item.reviewedAt) }}</template>
                  </span>
                </div>
                <button
                  type="button"
                  class="btn btn-sm review-action"
                  :class="filters.scope === 'pending' ? 'btn-primary' : 'btn-soft'"
                  @click="openReview(item)"
                >
                  {{ filters.scope === 'pending' ? '进入审核' : '查看报告' }}<ArrowRight :size="14" />
                </button>
              </div>
            </div>
          </li>
        </ul>

        <Pagination
          v-if="data.total > 0"
          :page="filters.page"
          :size="filters.size"
          :total="data.total"
          :pages="data.pages"
          :sizes="[10, 20]"
          @update:page="onPageChange"
          @update:size="onSizeChange"
        />
      </template>
    </section>
  </div>
</template>

<style scoped>
.review-toolbar {
  display: flex; align-items: flex-end; justify-content: space-between; gap: 18px;
  border-bottom: 1px solid var(--line); margin-bottom: 10px;
}
.review-tabs { border-bottom: 0; gap: 24px; }
.review-search { display: flex; align-items: center; gap: 8px; padding-bottom: 7px; }
.review-search-box { position: relative; display: flex; align-items: center; width: 300px; }
.review-search-box > svg { position: absolute; left: 11px; color: var(--muted); pointer-events: none; }
.review-search-input { height: 34px; padding-left: 33px; padding-right: 30px; font-size: 13px; }
.search-clear {
  position: absolute; right: 5px; width: 24px; height: 24px;
  display: inline-flex; align-items: center; justify-content: center;
  border: 0; background: transparent; border-radius: 2px; color: var(--muted);
}
.search-clear:hover { color: var(--ink); background: var(--paper-2); }
.review-search-btn { height: 34px; min-width: 50px; }
.review-order {
  display: flex; align-items: center; justify-content: space-between; gap: 12px;
  margin-bottom: 14px; font-size: 12.5px; color: var(--ink-2);
}
.review-order p { display: flex; align-items: center; gap: 6px; margin: 0; }
.review-order svg { color: var(--muted); flex-shrink: 0; }
.review-total { color: var(--muted); white-space: nowrap; }
.review-total strong { color: var(--ink); font-family: var(--serif); font-size: 15px; font-weight: 600; }

.review-panel { padding: 6px 20px 14px; }
.review-skeleton { padding: 8px 0; }
.review-sk-card { padding: 20px 14px 18px; border-bottom: 1px solid var(--line); display: flex; flex-direction: column; gap: 10px; }
.review-sk-card:last-child { border-bottom: 0; }
.review-sk-head { display: flex; align-items: center; gap: 10px; }
.review-sk-foot { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin-top: 4px; }

.review-error { padding: 56px 16px 60px; text-align: center; }
.review-error-icon {
  width: 48px; height: 48px; margin: 0 auto 12px; border-radius: 50%;
  display: flex; align-items: center; justify-content: center;
  color: var(--danger); background: var(--danger-soft);
}
.review-error h2 { font-size: 19px; margin-bottom: 6px; }
.review-error p { color: var(--ink-2); font-size: 13px; max-width: 520px; margin: 0 auto 16px; }

.review-list { list-style: none; margin: 0; padding: 0; }
.review-card { display: flex; gap: 0; border-bottom: 1px solid var(--line); position: relative; }
.review-card:last-child { border-bottom: 0; }
.review-rail { width: 2px; flex-shrink: 0; margin: 18px 0; background: transparent; }
.review-card.is-urgent .review-rail { background: var(--amber); }
.review-main { flex: 1; min-width: 0; padding: 17px 4px 15px 15px; }
.review-card.is-urgent .review-main { padding-left: 14px; }
.review-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 12px; }
.review-identity { display: flex; align-items: baseline; flex-wrap: wrap; gap: 8px; min-width: 0; }
.review-name { font-family: var(--serif); font-size: 19px; font-weight: 600; letter-spacing: 0.02em; }
.review-dem { font-size: 12px; color: var(--ink-2); }
.review-mod { font-size: 11.5px; color: var(--pine-deep); background: var(--pine-soft); padding: 1px 6px; border-radius: 2px; }
.review-badges { display: flex; align-items: center; flex-wrap: wrap; justify-content: flex-end; gap: 7px; flex-shrink: 0; }
.review-exam-line { display: flex; align-items: center; flex-wrap: wrap; gap: 5px; margin-top: 6px; font-size: 12.5px; color: var(--ink-2); }
.review-exam-item { color: var(--ink); font-weight: 500; }
.review-sep { color: var(--line-strong); }
.review-accession { font-size: 12px; }
.review-preview {
  display: flex; align-items: baseline; gap: 10px; margin: 10px 0 0;
  padding: 8px 11px; background: var(--paper); border-left: 2px solid var(--line-strong);
  border-radius: 0 2px 2px 0; font-size: 13px; line-height: 1.7; color: var(--ink);
}
.review-preview-label { flex-shrink: 0; font-size: 11.5px; color: var(--muted); letter-spacing: 0.04em; }
.review-preview-text { min-width: 0; }
.review-foot { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin-top: 12px; }
.review-meta { display: flex; align-items: center; flex-wrap: wrap; gap: 5px 14px; font-size: 11.5px; color: var(--muted); }
.review-meta > span { display: inline-flex; align-items: center; gap: 4px; }
.review-meta svg { color: var(--muted); }
.review-wait { color: var(--amber) !important; }
.review-wait svg { color: var(--amber) !important; }
.review-action { flex-shrink: 0; }

@media (max-width: 820px) {
  .review-toolbar { flex-direction: column; align-items: stretch; gap: 4px; }
  .review-tabs { overflow-x: auto; }
  .review-search { padding-bottom: 10px; }
  .review-search-box { flex: 1; width: auto; }
}
@media (max-width: 620px) {
  .review-panel { padding: 2px 12px 12px; }
  .review-main { padding: 15px 0 14px 10px; }
  .review-head { flex-direction: column; gap: 6px; }
  .review-badges { justify-content: flex-start; }
  .review-foot { flex-direction: column; align-items: stretch; }
  .review-action { align-self: flex-end; }
  .review-order { align-items: flex-start; }
}
</style>
