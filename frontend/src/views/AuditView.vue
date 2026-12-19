<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import { AlertTriangle, RefreshCw, RotateCcw, ScrollText, Search, X } from 'lucide-vue-next'
import { api } from '@/api'
import { useAuditFilterStore } from '@/stores/filters'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'
import Pagination from '@/components/Pagination.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import Modal from '@/components/Modal.vue'
import { AUDIT_ACTIONS, auditActionMeta, targetTypeLabel } from '@/utils/constants'
import { formatDateTime, initialsOf, text, truncate } from '@/utils/format'

const filters = useAuditFilterStore()

const data = ref(null)
const loading = ref(true)
const error = ref('')
const detailOpen = ref(false)
const detailLog = ref(null)
const filterTop = ref(null)
let requestSeq = 0

const rows = computed(() => (data.value && Array.isArray(data.value.items) ? data.value.items : []))
const hasActiveFilter = computed(() => Boolean(filters.keyword.trim() || filters.action))
const filterSummary = computed(() => {
  const parts = []
  if (filters.keyword.trim()) parts.push('关键词「' + filters.keyword.trim() + '」')
  if (filters.action) parts.push('操作类型「' + auditActionMeta(filters.action).label + '」')
  return parts.join(' · ')
})

async function load(scrollToTop = false) {
  const seq = ++requestSeq
  loading.value = true
  error.value = ''
  try {
    const res = await api.audit.list({
      keyword: filters.keyword.trim(),
      action: filters.action,
      page: filters.page,
      size: filters.size,
    })
    if (seq !== requestSeq) return
    const payload = res || {}
    const items = Array.isArray(payload.items) ? payload.items : []
    const total = Number(payload.total || 0)
    const size = Number(payload.size || filters.size)
    const pages = Number(payload.pages || (total > 0 ? Math.ceil(total / size) : 0))
    const page = Number(payload.page || filters.page)
    data.value = { items, total, size, pages, page }
    if (payload.page) filters.page = page
    if (items.length === 0 && total > 0 && page > 1) {
      filters.page = Math.max(1, pages)
      await load(false)
      return
    }
  } catch (err) {
    if (seq !== requestSeq) return
    error.value = (err && err.message) || '审计日志加载失败，请稍后重试。'
  } finally {
    if (seq === requestSeq) loading.value = false
  }
  if (scrollToTop && seq === requestSeq) {
    await nextTick()
    if (filterTop.value && typeof filterTop.value.scrollIntoView === 'function') {
      filterTop.value.scrollIntoView({ block: 'start', behavior: 'smooth' })
    }
  }
}

function applyFilters() {
  filters.page = 1
  load()
}

function clearKeyword() {
  filters.keyword = ''
  applyFilters()
}

function resetFilters() {
  filters.reset()
  load()
}

function onPageChange(page) {
  if (page === filters.page) return
  filters.page = page
  load(true)
}

function onSizeChange(size) {
  const next = Number(size)
  if (!Number.isFinite(next) || next === filters.size) return
  filters.size = next
  filters.page = 1
  load(true)
}

function actionTagClass(action) {
  const tone = auditActionMeta(action).tone
  return tone && tone !== 'neutral' ? 'tag-' + tone : ''
}

function performer(row) {
  if (!row) return '—'
  return row.realName || row.username || '系统'
}

function performerHandle(row) {
  if (!row) return ''
  if (row.username && row.realName && row.username !== row.realName) return '@' + row.username
  return row.userId ? '用户 #' + row.userId : ''
}

function targetLabel(type) {
  if (!type) return '—'
  return targetTypeLabel(type)
}

function openDetail(row) {
  detailLog.value = row
  detailOpen.value = true
}

function closeDetail() {
  detailOpen.value = false
}

onMounted(() => load())
onBeforeUnmount(() => {
  requestSeq += 1
})
</script>

<template>
  <div class="page audit-page">
    <PageHeader
      title="审计日志"
      description="系统关键操作全程留痕。按操作人、详情或操作类型检索，回看账号行为与报告流转轨迹。"
    >
      <template #actions>
        <button type="button" class="btn btn-ghost" :disabled="loading" @click="load()">
          <RefreshCw :size="15" :class="{ spin: loading }" />
          刷新
        </button>
      </template>
    </PageHeader>

    <form ref="filterTop" class="audit-filters" role="search" aria-label="筛选审计日志" @submit.prevent="applyFilters">
      <div class="audit-search">
        <Search :size="16" class="audit-search-icon" aria-hidden="true" />
        <input
          v-model="filters.keyword"
          type="search"
          class="input"
          placeholder="搜索操作人、操作详情或对象类型"
          aria-label="搜索审计日志关键词"
          maxlength="80"
          autocomplete="off"
        />
        <button
          v-if="filters.keyword"
          type="button"
          class="audit-search-clear"
          aria-label="清空关键词"
          @click="clearKeyword"
        >
          <X :size="15" />
        </button>
      </div>

      <select
        v-model="filters.action"
        class="select audit-action-select"
        aria-label="按操作类型筛选"
        @change="applyFilters"
      >
        <option value="">全部操作类型</option>
        <option v-for="item in AUDIT_ACTIONS" :key="item.value" :value="item.value">
          {{ item.label }}
        </option>
      </select>

      <button type="submit" class="btn btn-primary">
        <Search :size="15" />
        筛选
      </button>
      <button v-if="hasActiveFilter" type="button" class="btn btn-ghost" @click="resetFilters">
        <RotateCcw :size="14" />
        清空
      </button>
    </form>

    <div v-if="loading && !data" aria-hidden="true">
      <div class="panel audit-table-panel">
        <div class="audit-skeleton">
          <div v-for="n in 7" :key="n" class="audit-skeleton-row">
            <SkeletonBlock width="118px" height="12px" />
            <SkeletonBlock width="88px" height="12px" />
            <SkeletonBlock width="76px" height="20px" radius="2px" />
            <SkeletonBlock width="68px" height="12px" />
            <SkeletonBlock width="92%" height="12px" />
            <SkeletonBlock width="84px" height="12px" />
          </div>
        </div>
      </div>
      <p class="sr-only" role="status">正在加载审计日志…</p>
    </div>

    <div v-else-if="error" class="panel audit-error" role="alert">
      <div class="audit-error-icon"><AlertTriangle :size="23" /></div>
      <h2>审计日志加载失败</h2>
      <p>{{ error }}</p>
      <button type="button" class="btn btn-primary" @click="load()">
        <RefreshCw :size="15" />
        重新加载
      </button>
    </div>

    <div v-else-if="!data || rows.length === 0" class="panel">
      <EmptyState
        :icon="hasActiveFilter ? Search : ScrollText"
        :title="hasActiveFilter ? '没有符合条件的审计记录' : '暂无审计记录'"
        :description="hasActiveFilter ? '试试更换关键词或操作类型，或清空筛选条件后重新查看。' : '系统的登录、报告流转、模板维护与账号变更都会记录在这里。'"
      >
        <button v-if="hasActiveFilter" type="button" class="btn btn-soft" @click="resetFilters">
          <RotateCcw :size="14" />
          清空筛选条件
        </button>
        <button v-else type="button" class="btn btn-ghost" @click="load()">
          <RefreshCw :size="14" />
          刷新
        </button>
      </EmptyState>
    </div>

    <template v-else>
      <section class="panel audit-table-panel" aria-label="审计日志列表" :aria-busy="loading">
        <div class="audit-table-top">
          <div class="audit-table-title">
            <ScrollText :size="17" aria-hidden="true" />
            操作流水
            <span class="count-tag">{{ data.total }}</span>
          </div>
          <div v-if="hasActiveFilter" class="audit-filter-summary" :title="filterSummary">{{ filterSummary }}</div>
          <div v-else class="audit-table-caption">按操作时间倒序排列</div>
        </div>

        <div class="table-wrap">
          <table class="data-table audit-table">
            <thead>
              <tr>
                <th scope="col">操作时间</th>
                <th scope="col">操作人</th>
                <th scope="col">操作</th>
                <th scope="col">对象</th>
                <th scope="col">详情</th>
                <th scope="col">来源 IP</th>
                <th scope="col" class="cell-actions"><span class="sr-only">查看</span></th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="row in rows" :key="row.id">
                <td class="audit-time">
                  <time :datetime="row.createdAt">{{ formatDateTime(row.createdAt, true) }}</time>
                </td>
                <td>
                  <div class="audit-actor">
                    <span class="audit-avatar" aria-hidden="true">{{ initialsOf(row.realName || row.username || '系') }}</span>
                    <div class="audit-actor-text">
                      <div class="cell-main">{{ performer(row) }}</div>
                      <div v-if="performerHandle(row)" class="cell-sub">{{ performerHandle(row) }}</div>
                    </div>
                  </div>
                </td>
                <td>
                  <span class="tag" :class="actionTagClass(row.action)">{{ auditActionMeta(row.action).label }}</span>
                  <div class="audit-code">{{ row.action || '—' }}</div>
                </td>
                <td>
                  <span class="audit-target">{{ targetLabel(row.targetType) }}</span>
                  <span v-if="row.targetId" class="audit-target-id">#{{ row.targetId }}</span>
                </td>
                <td class="audit-detail-cell" :title="row.detail || ''">
                  {{ truncate(row.detail || '—', 56) }}
                </td>
                <td class="audit-ip">{{ text(row.ip) }}</td>
                <td class="cell-actions">
                  <button type="button" class="btn btn-quiet btn-sm audit-view-btn" @click="openDetail(row)">
                    查看
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <Pagination
        :page="data.page"
        :size="data.size"
        :total="data.total"
        :pages="data.pages"
        :sizes="[20, 50]"
        @update:page="onPageChange"
        @update:size="onSizeChange"
      />
    </template>

    <Modal
      :open="detailOpen"
      title="审计记录详情"
      subtitle="完整的操作留痕与上下文信息"
      width="600px"
      @close="closeDetail"
    >
      <div v-if="detailLog" class="audit-detail">
        <div class="audit-detail-top">
          <span class="tag" :class="actionTagClass(detailLog.action)">{{ auditActionMeta(detailLog.action).label }}</span>
          <span class="audit-detail-code">{{ detailLog.action || '—' }}</span>
          <span class="audit-detail-record">记录 #{{ detailLog.id }}</span>
        </div>

        <dl class="audit-detail-grid">
          <div class="audit-detail-item">
            <dt>操作时间</dt>
            <dd>{{ formatDateTime(detailLog.createdAt, true) }}</dd>
          </div>
          <div class="audit-detail-item">
            <dt>操作人</dt>
            <dd>
              {{ performer(detailLog) }}
              <span v-if="performerHandle(detailLog)" class="audit-detail-muted">{{ performerHandle(detailLog) }}</span>
            </dd>
          </div>
          <div class="audit-detail-item">
            <dt>影响对象</dt>
            <dd>
              {{ targetLabel(detailLog.targetType) }}
              <span v-if="detailLog.targetId" class="audit-detail-muted">#{{ detailLog.targetId }}</span>
            </dd>
          </div>
          <div class="audit-detail-item">
            <dt>来源 IP</dt>
            <dd class="mono">{{ text(detailLog.ip) }}</dd>
          </div>
        </dl>

        <div class="audit-detail-block">
          <div class="audit-detail-label">操作详情</div>
          <p class="audit-detail-body">{{ detailLog.detail || '本条记录未附带补充详情。' }}</p>
        </div>
      </div>

      <template #footer>
        <button type="button" class="btn btn-primary" @click="closeDetail">关闭</button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.audit-page { max-width: 1480px; }

.audit-filters {
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius);
  padding: 12px 14px; box-shadow: var(--shadow-sm); margin-bottom: 14px;
  scroll-margin-top: 72px;
}
.audit-search { position: relative; flex: 1 1 300px; min-width: 210px; }
.audit-search-icon { position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: var(--muted); pointer-events: none; }
.audit-search .input { width: 100%; height: 38px; padding-left: 36px; padding-right: 36px; }
.audit-search-clear {
  position: absolute; right: 5px; top: 50%; transform: translateY(-50%);
  width: 28px; height: 28px; display: grid; place-items: center;
  border: 0; border-radius: 2px; background: transparent; color: var(--muted);
}
.audit-search-clear:hover { color: var(--ink); background: var(--paper-2); }
.audit-action-select { width: 190px; height: 38px; flex: 0 0 auto; }
.audit-filters .btn { height: 38px; }

.audit-table-panel { overflow: hidden; }
.audit-table-top {
  display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap;
  padding: 13px 18px 12px; border-bottom: 1px solid var(--line);
}
.audit-table-title { display: flex; align-items: center; gap: 7px; font-family: var(--serif); font-size: 16.5px; font-weight: 600; color: var(--ink); }
.audit-table-title svg { color: var(--pine); }
.audit-table-caption { font-size: 11.5px; color: var(--muted); }
.audit-filter-summary { font-size: 11.5px; color: var(--amber); max-width: 520px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

.audit-table { min-width: 1080px; }
.audit-table th:first-child { padding-left: 18px; }
.audit-table td:first-child { padding-left: 18px; }
.audit-time { white-space: nowrap; font-variant-numeric: tabular-nums; color: var(--ink-2); font-size: 12.5px; }
.audit-actor { display: flex; align-items: center; gap: 9px; min-width: 120px; }
.audit-avatar {
  width: 30px; height: 30px; flex: 0 0 30px; display: grid; place-items: center;
  border-radius: 50%; background: var(--pine-soft); color: var(--pine-deep);
  font-family: var(--serif); font-size: 13px; font-weight: 600;
}
.audit-actor-text { min-width: 0; }
.audit-code { margin-top: 3px; font-family: var(--mono); font-size: 10px; letter-spacing: 0.02em; color: var(--muted); }
.audit-target { color: var(--ink-2); }
.audit-target-id { margin-left: 3px; font-family: var(--mono); font-size: 11.5px; color: var(--muted); }
.audit-detail-cell { max-width: 330px; color: var(--ink-2); line-height: 1.6; }
.audit-ip { font-family: var(--mono); font-size: 11.5px; color: var(--muted); white-space: nowrap; }
.audit-view-btn { padding-left: 10px; padding-right: 10px; }

.audit-skeleton { padding: 7px 18px 10px; }
.audit-skeleton-row {
  display: grid; grid-template-columns: 130px 110px 90px 80px minmax(140px, 1fr) 90px;
  align-items: center; gap: 16px; padding: 15px 0; border-bottom: 1px solid var(--line);
}
.audit-skeleton-row:last-child { border-bottom: 0; }

.audit-error { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; padding: 48px 24px; }
.audit-error-icon { width: 46px; height: 46px; border-radius: 50%; display: grid; place-items: center; background: var(--danger-soft); color: var(--danger); margin-bottom: 4px; }
.audit-error h2 { font-family: var(--serif); font-size: 20px; font-weight: 600; color: var(--ink); }
.audit-error p { max-width: 500px; font-size: 12.5px; line-height: 1.7; color: var(--ink-2); }
.audit-error .btn { margin-top: 10px; }

.audit-detail { display: flex; flex-direction: column; gap: 16px; }
.audit-detail-top { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.audit-detail-code { font-family: var(--mono); font-size: 11px; color: var(--muted); }
.audit-detail-record { margin-left: auto; font-size: 11.5px; color: var(--muted); font-variant-numeric: tabular-nums; }
.audit-detail-grid {
  display: grid; grid-template-columns: 1fr 1fr; gap: 1px;
  margin: 0; background: var(--line); border: 1px solid var(--line); border-radius: 3px; overflow: hidden;
}
.audit-detail-item { background: var(--surface); padding: 11px 13px; }
.audit-detail-item dt { font-size: 11px; color: var(--muted); letter-spacing: 0.04em; margin-bottom: 4px; }
.audit-detail-item dd { margin: 0; font-size: 13px; color: var(--ink); line-height: 1.55; word-break: break-word; }
.audit-detail-muted { margin-left: 5px; font-size: 11.5px; color: var(--muted); }
.audit-detail-block { border: 1px solid var(--line); border-left: 3px solid var(--pine); background: var(--surface-2); border-radius: 2px; padding: 12px 14px; }
.audit-detail-label { font-size: 11px; letter-spacing: 0.04em; color: var(--muted); margin-bottom: 6px; }
.audit-detail-body { margin: 0; font-size: 13px; line-height: 1.8; color: var(--ink); white-space: pre-wrap; word-break: break-word; }

@media (max-width: 760px) {
  .audit-action-select { flex: 1 1 160px; width: auto; }
  .audit-filters .btn { flex: 0 0 auto; }
  .audit-detail-grid { grid-template-columns: 1fr; }
  .audit-skeleton-row { grid-template-columns: 90px 80px 1fr; }
  .audit-skeleton-row > :nth-child(n + 4) { display: none; }
}
</style>
