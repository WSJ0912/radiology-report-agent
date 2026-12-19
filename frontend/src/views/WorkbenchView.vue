<script setup>
import { computed, onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import {
  AlertCircle, AlertTriangle, ArrowRight, CalendarDays, ChartNoAxesColumn, ChevronRight,
  ClipboardList, RefreshCw, ShieldCheck, Sparkles,
} from 'lucide-vue-next'
import { api } from '@/api'
import { useAuthStore } from '@/stores/auth'
import PageHeader from '@/components/PageHeader.vue'
import StatusPill from '@/components/StatusPill.vue'
import QcBadge from '@/components/QcBadge.vue'
import EmptyState from '@/components/EmptyState.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import EChart from '@/components/EChart.vue'
import {
  CHART_COLORS, CHART_FONT, categoryAxis, chartGrid, chartTooltip, valueAxis,
} from '@/utils/charts'
import {
  ageLabel, clampPercent, fmtScore, formatCount, formatDate, formatDateTime, formatMs,
  formatPercent, patientMeta, text,
} from '@/utils/format'

const router = useRouter()
const auth = useAuthStore()

const loading = ref(true)
const refreshing = ref(false)
const error = ref('')
const data = ref(null)

const greeting = computed(() => {
  const hour = new Date().getHours()
  let word = '晚上好'
  if (hour < 6) word = '夜深了'
  else if (hour < 12) word = '上午好'
  else if (hour < 14) word = '中午好'
  else if (hour < 18) word = '下午好'
  return word + '，' + auth.displayName + '。以下为科室当前的检查、审核与质控概况。'
})

async function load(manual = false) {
  if (manual && data.value) refreshing.value = true
  else loading.value = true
  error.value = ''
  try {
    data.value = await api.dashboard.overview()
  } catch (err) {
    error.value = (err && err.message) || '工作台数据加载失败，请稍后重试'
  } finally {
    loading.value = false
    refreshing.value = false
  }
}

onMounted(() => load())

const cards = computed(() => (data.value && data.value.cards) || {})
const qc = computed(() => (data.value && data.value.qc) || { avgScore: 0, passRate: 0, totalRecords: 0 })
const ai = computed(() => (data.value && data.value.ai) || { configured: false, model: '', totalInvocations: 0, successRate: 0, avgLatencyMs: 0 })
const isReviewRole = computed(() => auth.canReview)

const statCells = computed(() => {
  const c = cards.value
  const q = qc.value
  const hasQc = Number(q.totalRecords || 0) > 0
  const qcHint = hasQc
    ? '通过率 ' + formatPercent(q.passRate) + ' · 已质控 ' + formatCount(q.totalRecords) + ' 份'
    : '暂无质控记录'
  const qcCell = { label: '质控平均分', value: hasQc ? fmtScore(q.avgScore) : '—', unit: hasQc ? '分' : '', hint: qcHint }
  if (isReviewRole.value) {
    return [
      {
        label: auth.isAdmin ? '待审核报告' : '待我审核',
        value: formatCount(c.pendingReview || 0),
        hint: auth.isAdmin ? '已提交、等待审核处理的报告' : '已提交、等待您审核的报告',
      },
      { label: '今日新增检查', value: formatCount(c.todayStudies || 0), hint: '今日登记的全部检查' },
      { label: '今日审核通过', value: formatCount(c.approvedToday || 0), hint: '今日审核通过的报告' },
      qcCell,
    ]
  }
  return [
    { label: '待我处理', value: formatCount(c.myAssigned || 0), hint: '已分配，待书写或修订' },
    { label: '待审核', value: formatCount(c.submitted || 0), hint: '已提交，等待审核的报告' },
    { label: '今日新增检查', value: formatCount(c.todayStudies || 0), hint: '今日登记的全部检查' },
    qcCell,
  ]
})

const pendingItems = computed(() => {
  if (!data.value) return []
  if (isReviewRole.value) return data.value.pendingReviews || []
  return data.value.myTasks || []
})
const pendingTotal = computed(() => (isReviewRole.value ? cards.value.pendingReview || 0 : cards.value.myAssigned || 0))
const recentStudies = computed(() => (data.value && data.value.recentStudies) || [])
const trend = computed(() => (data.value && data.value.trend) || [])
const hasTrendData = computed(() => trend.value.some((t) => Number(t.created || 0) > 0 || Number(t.approved || 0) > 0))
const trendRange = computed(() => {
  if (!trend.value.length) return ''
  return trend.value[0].label + ' 至 ' + trend.value[trend.value.length - 1].label
})

const trendOption = computed(() => {
  const list = trend.value
  return {
    animationDuration: 500,
    tooltip: chartTooltip({
      formatter: (params) => {
        const arr = Array.isArray(params) ? params : [params]
        const title = arr.length ? arr[0].axisValue : ''
        const rows = arr.map((p) => p.marker + p.seriesName + '　<b>' + (p.value ?? 0) + '</b> 次').join('<br/>')
        return '<div style="font-size:11px;opacity:.68;margin-bottom:3px">' + title + '</div>' + rows
      },
    }),
    legend: {
      top: 0,
      right: 0,
      itemWidth: 8,
      itemHeight: 8,
      itemGap: 12,
      icon: 'roundRect',
      textStyle: { color: CHART_COLORS.ink2, fontSize: 11, fontFamily: CHART_FONT },
    },
    grid: chartGrid({ top: 34, left: 0, right: 4, bottom: 0 }),
    xAxis: categoryAxis(list.map((t) => t.label), { axisLabel: { interval: 0, fontSize: 10.5 } }),
    yAxis: valueAxis({ splitNumber: 3 }),
    series: [
      {
        name: '新增检查',
        type: 'bar',
        data: list.map((t) => Number(t.created || 0)),
        barMaxWidth: 10,
        itemStyle: { color: CHART_COLORS.pine, borderRadius: [2, 2, 0, 0] },
      },
      {
        name: '审核通过',
        type: 'bar',
        data: list.map((t) => Number(t.approved || 0)),
        barMaxWidth: 10,
        itemStyle: { color: '#C2B69C', borderRadius: [2, 2, 0, 0] },
      },
    ],
  }
})

function goReport(studyId) {
  if (studyId) router.push('/reports/' + studyId)
}

function taskActionLabel(item) {
  if (isReviewRole.value) return '去审核'
  if (item.status === 'REJECTED') return '修订报告'
  if (item.status === 'DRAFT') return '继续书写'
  return '开始书写'
}

function onRowKey(event, id) {
  if (event.key === 'Enter' || event.key === ' ') {
    event.preventDefault()
    goReport(id)
  }
}
</script>

<template>
  <div class="page workbench">
    <PageHeader title="工作台" :description="greeting">
      <template #actions>
        <button type="button" class="btn btn-quiet" :disabled="loading || refreshing" @click="load(true)">
          <RefreshCw :size="15" :class="{ spin: loading || refreshing }" />
          {{ loading || refreshing ? '刷新中…' : '刷新数据' }}
        </button>
      </template>
    </PageHeader>

    <div v-if="loading && !data" class="wb-loading" aria-busy="true" aria-label="正在加载工作台数据">
      <div class="stat-band">
        <div v-for="n in 4" :key="n" class="stat-cell">
          <SkeletonBlock width="64px" height="12px" />
          <div style="margin-top: 10px"><SkeletonBlock width="86px" height="30px" /></div>
          <div style="margin-top: 8px"><SkeletonBlock width="72%" height="10px" /></div>
        </div>
      </div>
      <div class="wb-grid">
        <div class="wb-main">
          <div class="panel wb-skel-panel">
            <div class="wb-skel-head"><SkeletonBlock width="130px" height="18px" /><SkeletonBlock width="54px" height="12px" /></div>
            <div v-for="n in 4" :key="n" class="wb-skel-row">
              <SkeletonBlock width="120px" height="15px" />
              <SkeletonBlock width="34%" height="15px" />
              <SkeletonBlock width="76px" height="26px" />
            </div>
          </div>
          <div class="panel wb-skel-panel">
            <div class="wb-skel-head"><SkeletonBlock width="100px" height="18px" /><SkeletonBlock width="54px" height="12px" /></div>
            <div v-for="n in 5" :key="n" class="wb-skel-row">
              <SkeletonBlock width="110px" height="15px" />
              <SkeletonBlock width="40%" height="15px" />
              <SkeletonBlock width="60px" height="15px" />
            </div>
          </div>
        </div>
        <aside class="wb-side">
          <div v-for="n in 3" :key="n" class="panel wb-skel-panel">
            <div class="wb-skel-head"><SkeletonBlock width="96px" height="18px" /></div>
            <SkeletonBlock width="100%" height="132px" radius="3px" />
          </div>
        </aside>
      </div>
    </div>

    <div v-else-if="error && !data" class="panel wb-error" role="alert">
      <div class="wb-error-icon"><AlertTriangle :size="22" /></div>
      <h2>工作台数据暂时无法加载</h2>
      <p>{{ error }}</p>
      <button type="button" class="btn btn-primary" @click="load()">重新加载</button>
      <p class="wb-error-hint">请确认后端服务是否已启动，或稍后再试。</p>
    </div>

    <template v-else-if="data">
      <div v-if="error" class="alert alert-danger" role="alert">
        <AlertCircle :size="16" />
        <div class="alert-head">
          <span>{{ error }}</span>
          <button type="button" class="btn-link" @click="load(true)">重试</button>
        </div>
      </div>

      <div class="stat-band" aria-label="工作台关键指标">
        <div v-for="cell in statCells" :key="cell.label" class="stat-cell">
          <div class="stat-label">{{ cell.label }}</div>
          <div class="stat-value">{{ cell.value }}<span v-if="cell.unit" class="unit">{{ cell.unit }}</span></div>
          <div class="stat-hint">{{ cell.hint }}</div>
        </div>
      </div>

      <div class="wb-grid">
        <div class="wb-main">
          <section class="panel task-panel" aria-labelledby="wb-task-title">
            <header class="panel-head">
              <div class="panel-head-left">
                <h2 id="wb-task-title" class="panel-title"><ClipboardList :size="18" />{{ isReviewRole ? '待我审核' : '待我处理' }}</h2>
                <span class="count-tag">{{ formatCount(pendingTotal) }}</span>
              </div>
              <router-link :to="isReviewRole ? '/reviews' : '/studies'" class="panel-link">
                {{ isReviewRole ? '进入审核中心' : '查看全部检查' }}<ChevronRight :size="14" />
              </router-link>
            </header>
            <div v-if="pendingItems.length" class="task-list">
              <template v-for="item in pendingItems" :key="item.id || item.reportId">
                <div v-if="isReviewRole" class="task-row">
                  <div class="task-identity">
                    <div class="task-name-line">
                      <span class="task-name">{{ item.patientName }}</span>
                      <span class="task-meta">{{ patientMeta(item.gender, item.age) }}</span>
                      <span v-if="item.urgent" class="urgent-chip">加急</span>
                    </div>
                    <div class="task-sub"><span class="mono">{{ item.accessionNo }}</span> · {{ item.modality }} · {{ item.bodyPart }}</div>
                  </div>
                  <div class="task-exam">
                    <div class="task-exam-name">{{ item.examItem }}</div>
                    <div class="task-sub">书写 {{ text(item.doctorName) }} · 提交 {{ formatDateTime(item.submittedAt) }}</div>
                  </div>
                  <div class="task-side">
                    <div class="task-badges">
                      <QcBadge :score="item.qcScore" :level="item.qcLevel" />
                      <span v-if="item.aiGenerated" class="tag tag-amber">AI</span>
                    </div>
                    <button type="button" class="btn btn-sm btn-primary" @click="goReport(item.studyId)">
                      去审核<ArrowRight :size="14" />
                    </button>
                  </div>
                </div>
                <div v-else class="task-row">
                  <div class="task-identity">
                    <div class="task-name-line">
                      <span class="task-name">{{ item.patientName }}</span>
                      <span class="task-meta">{{ patientMeta(item.gender, item.age) }}</span>
                      <span v-if="item.urgent" class="urgent-chip">加急</span>
                    </div>
                    <div class="task-sub"><span class="mono">{{ item.accessionNo }}</span> · {{ item.modality }} · {{ item.bodyPart }}</div>
                  </div>
                  <div class="task-exam">
                    <div class="task-exam-name">{{ item.examItem }}</div>
                    <div class="task-sub">检查 {{ formatDateTime(item.examDate) }} · 质控 <template v-if="item.qcScore !== null && item.qcScore !== undefined">{{ fmtScore(item.qcScore) }} 分</template><template v-else>未质控</template></div>
                  </div>
                  <div class="task-side">
                    <StatusPill :status="item.status" />
                    <button type="button" class="btn btn-sm btn-primary" @click="goReport(item.id)">
                      {{ taskActionLabel(item) }}<ArrowRight :size="14" />
                    </button>
                  </div>
                </div>
              </template>
            </div>
            <div v-else class="task-empty">
              <EmptyState
                :icon="ClipboardList"
                :title="isReviewRole ? '当前没有待审核报告' : '当前没有待处理检查'"
                :description="isReviewRole ? '医师提交审核后，报告会按提交时间出现在这里。' : '分配给您的检查均已提交或完成，可前往检查列表查看全部。'"
              >
                <router-link to="/studies" class="btn btn-sm">浏览检查列表</router-link>
              </EmptyState>
            </div>
          </section>

          <section class="panel recent-panel" aria-labelledby="wb-recent-title">
            <header class="panel-head">
              <div class="panel-head-left">
                <h2 id="wb-recent-title" class="panel-title"><CalendarDays :size="18" />最近检查</h2>
              </div>
              <router-link to="/studies" class="panel-link">查看全部检查<ChevronRight :size="14" /></router-link>
            </header>
            <div class="panel-body recent-body">
              <div v-if="recentStudies.length" class="table-wrap">
                <table class="data-table compact">
                  <thead>
                    <tr>
                      <th>患者</th>
                      <th>检查项目</th>
                      <th>检查时间</th>
                      <th class="col-doctor">书写医师</th>
                      <th>状态</th>
                      <th>质控</th>
                      <th aria-label="操作" />
                    </tr>
                  </thead>
                  <tbody>
                    <tr
                      v-for="study in recentStudies"
                      :key="study.id"
                      class="clickable"
                      tabindex="0"
                      role="link"
                      :aria-label="'打开 ' + study.patientName + ' 的报告工作台'"
                      @click="goReport(study.id)"
                      @keydown="onRowKey($event, study.id)"
                    >
                      <td>
                        <div class="cell-main">{{ study.patientName }}<span v-if="study.urgent" class="recent-urgent">加急</span></div>
                        <div class="cell-sub">{{ patientMeta(study.gender, study.age) }}</div>
                      </td>
                      <td>
                        <div class="cell-main">{{ study.examItem }}</div>
                        <div class="cell-sub"><span class="mono">{{ study.accessionNo }}</span> · {{ study.modality }} · {{ study.bodyPart }}</div>
                      </td>
                      <td class="nowrap"><div class="num">{{ formatDate(study.examDate) }}</div><div class="cell-sub">{{ formatDateTime(study.examDate).slice(11) }}</div></td>
                      <td class="col-doctor nowrap">{{ text(study.doctorName) }}</td>
                      <td><StatusPill :status="study.status" /></td>
                      <td><QcBadge :score="study.qcScore" :level="study.qcLevel" /></td>
                      <td class="recent-arrow"><ChevronRight :size="16" /></td>
                    </tr>
                  </tbody>
                </table>
              </div>
              <EmptyState v-else compact :icon="CalendarDays" title="暂无检查记录" description="登记检查后，最近记录会出现在这里。">
                <router-link to="/studies" class="btn btn-sm">前往检查列表</router-link>
              </EmptyState>
            </div>
          </section>
        </div>

        <aside class="wb-side">
          <section class="panel trend-panel" aria-labelledby="wb-trend-title">
            <header class="panel-head">
              <div class="panel-head-left">
                <h2 id="wb-trend-title" class="panel-title"><ChartNoAxesColumn :size="18" />近 7 日检查量</h2>
              </div>
              <span v-if="trendRange" class="panel-sub">{{ trendRange }}</span>
            </header>
            <div class="panel-body">
              <EChart v-if="hasTrendData" :option="trendOption" :height="204" aria-label="近 7 日新增检查与审核通过趋势柱状图" />
              <EmptyState v-else compact :icon="ChartNoAxesColumn" title="近 7 日暂无检查数据" description="登记检查后，这里会显示每日新增与通过趋势。" />
            </div>
          </section>

          <section class="panel qc-panel" aria-labelledby="wb-qc-title">
            <header class="panel-head">
              <div class="panel-head-left">
                <h2 id="wb-qc-title" class="panel-title"><ShieldCheck :size="18" />质控情况</h2>
              </div>
              <router-link to="/analytics" class="panel-link">质控分析<ChevronRight :size="14" /></router-link>
            </header>
            <div class="panel-body">
              <template v-if="Number(qc.totalRecords || 0) > 0">
                <div class="qc-top">
                  <div class="qc-score">
                    <span class="qc-score-num">{{ fmtScore(qc.avgScore) }}</span><span class="qc-score-unit">分</span>
                    <div class="qc-score-label">平均质控分</div>
                  </div>
                  <div class="qc-pass">
                    <div class="qc-pass-label">质控通过率</div>
                    <div class="qc-pass-num">{{ formatPercent(qc.passRate) }}</div>
                  </div>
                </div>
                <div class="qc-meter" role="img" :aria-label="'质控通过率 ' + formatPercent(qc.passRate)">
                  <span :style="{ width: clampPercent(qc.passRate) + '%' }" />
                </div>
                <div class="qc-foot">
                  <span>已质控报告</span>
                  <strong>{{ formatCount(qc.totalRecords) }} 份</strong>
                </div>
              </template>
              <EmptyState v-else compact :icon="ShieldCheck" title="暂无质控记录" description="对报告运行质控后，会在此汇总平均分与通过率。" />
            </div>
          </section>

          <section class="panel ai-panel" aria-labelledby="wb-ai-title">
            <header class="panel-head">
              <div class="panel-head-left">
                <h2 id="wb-ai-title" class="panel-title"><Sparkles :size="18" />AI 使用概况</h2>
              </div>
              <span class="engine-state" :class="{ demo: !ai.configured }">
                <i aria-hidden="true" />{{ ai.configured ? '模型引擎' : '演示引擎' }}
              </span>
            </header>
            <div class="panel-body">
              <div class="ai-model">
                <span class="mono">{{ text(ai.model, '未配置模型') }}</span>
                <span v-if="!ai.configured" class="tag tag-amber">未配置大模型</span>
                <span v-else class="tag tag-pine">已连接</span>
              </div>
              <dl class="ai-facts">
                <div>
                  <dt>累计调用</dt>
                  <dd>{{ formatCount(ai.totalInvocations) }}<small> 次</small></dd>
                </div>
                <div>
                  <dt>成功率</dt>
                  <dd>{{ Number(ai.totalInvocations || 0) > 0 ? formatPercent(ai.successRate) : '—' }}</dd>
                </div>
                <div>
                  <dt>平均耗时</dt>
                  <dd>{{ Number(ai.totalInvocations || 0) > 0 ? formatMs(ai.avgLatencyMs) : '—' }}</dd>
                </div>
              </dl>
              <p class="ai-note">
                {{ ai.configured ? 'AI 草稿由已配置的模型生成，仅供医师参考，须经人工核对后保存。' : '当前未接入大模型，AI 草稿由演示引擎生成，仅供教学演示与流程体验。' }}
              </p>
            </div>
          </section>
        </aside>
      </div>
    </template>
  </div>
</template>

<style scoped>
.wb-loading { display: flex; flex-direction: column; gap: 16px; }
.wb-skel-panel { padding: 18px 20px; display: flex; flex-direction: column; gap: 14px; }
.wb-skel-head { display: flex; align-items: center; justify-content: space-between; }
.wb-skel-row { display: flex; align-items: center; justify-content: space-between; gap: 16px; padding-top: 10px; border-top: 1px solid var(--line); }
.wb-grid { display: grid; grid-template-columns: minmax(0, 1fr) 328px; gap: 16px; align-items: start; }
.wb-main { display: flex; flex-direction: column; gap: 16px; min-width: 0; }
.wb-side { display: flex; flex-direction: column; gap: 16px; min-width: 0; }

.wb-error { padding: 56px 24px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; }
.wb-error-icon { width: 50px; height: 50px; border-radius: 50%; border: 1px solid var(--line); display: grid; place-items: center; color: var(--amber); margin-bottom: 4px; }
.wb-error h2 { font-size: 21px; }
.wb-error p { font-size: 13px; color: var(--ink-2); max-width: 460px; line-height: 1.7; }
.wb-error .btn { margin-top: 8px; }
.wb-error-hint { font-size: 11.5px !important; color: var(--muted) !important; }

/* 待办列表 */
.task-list { padding: 0 20px 8px; }
.task-row { display: grid; grid-template-columns: minmax(160px, 1fr) minmax(0, 1.1fr) auto; align-items: center; gap: 16px; padding: 12px 0; border-top: 1px solid var(--line); }
.task-row:first-child { border-top: 0; }
.task-identity, .task-exam { min-width: 0; }
.task-name-line { display: flex; align-items: center; gap: 7px; flex-wrap: wrap; }
.task-name { font-family: var(--serif); font-size: 17px; font-weight: 600; color: var(--ink); letter-spacing: 0.02em; line-height: 1.3; }
.task-meta { font-size: 12px; color: var(--muted); }
.task-sub { margin-top: 3px; font-size: 11.5px; color: var(--muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.task-exam-name { font-size: 13px; font-weight: 500; color: var(--ink); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.task-side { display: flex; flex-direction: column; align-items: flex-end; gap: 6px; flex-shrink: 0; }
.task-badges { display: flex; align-items: center; gap: 4px; }
.task-empty { padding: 4px 8px 10px; }

/* 最近检查 */
.recent-body { padding-left: 8px; padding-right: 8px; padding-bottom: 10px; }
.recent-urgent { margin-left: 6px; font-size: 10.5px; font-weight: 500; color: var(--danger); background: var(--danger-soft); border-radius: 2px; padding: 0 4px; vertical-align: 1px; }
.recent-arrow { text-align: right; color: var(--line-strong); padding-left: 2px !important; padding-right: 10px !important; }
.data-table tbody tr:hover .recent-arrow { color: var(--pine); }

/* 图表 / 质控 / AI */
.panel-link { white-space: nowrap; }
.qc-top { display: flex; align-items: flex-end; justify-content: space-between; gap: 12px; padding-top: 2px; }
.qc-score { display: flex; align-items: baseline; flex-wrap: wrap; gap: 3px; }
.qc-score-num { font-family: var(--serif); font-size: 46px; line-height: 1; letter-spacing: -0.01em; color: var(--ink); font-variant-numeric: tabular-nums; }
.qc-score-unit { font-size: 12px; color: var(--muted); }
.qc-score-label { width: 100%; margin-top: 5px; font-size: 11.5px; color: var(--muted); }
.qc-pass { text-align: right; padding-bottom: 2px; }
.qc-pass-label { font-size: 11.5px; color: var(--muted); }
.qc-pass-num { font-family: var(--serif); font-size: 25px; line-height: 1.25; color: var(--pine); font-variant-numeric: tabular-nums; }
.qc-meter { height: 4px; margin-top: 14px; background: var(--paper-2); border-radius: 2px; overflow: hidden; }
.qc-meter span { display: block; height: 100%; background: var(--pine); border-radius: 2px; transition: width 0.4s ease; }
.qc-foot { display: flex; justify-content: space-between; align-items: center; margin-top: 10px; font-size: 12px; color: var(--muted); }
.qc-foot strong { color: var(--ink-2); font-weight: 500; }

.engine-state { display: inline-flex; align-items: center; gap: 5px; font-size: 11px; color: var(--ok); white-space: nowrap; }
.engine-state i { width: 5px; height: 5px; border-radius: 50%; background: currentColor; }
.engine-state.demo { color: var(--amber); }
.ai-model { display: flex; align-items: center; justify-content: space-between; gap: 8px; padding: 7px 9px; background: var(--surface-2); border: 1px solid var(--line); border-radius: 2px; font-size: 12px; color: var(--ink-2); }
.ai-model .mono { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.ai-facts { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); margin-top: 14px; }
.ai-facts > div + div { border-left: 1px solid var(--line); padding-left: 12px; }
.ai-facts dt { font-size: 11px; color: var(--muted); }
.ai-facts dd { margin-top: 3px; font-family: var(--serif); font-size: 20px; line-height: 1.3; color: var(--ink); font-variant-numeric: tabular-nums; }
.ai-facts dd small { font-family: var(--sans); font-size: 11px; color: var(--muted); font-weight: 400; }
.ai-note { margin-top: 12px; padding-top: 10px; border-top: 1px dashed var(--line); font-size: 11.5px; color: var(--muted); line-height: 1.65; }

@media (max-width: 1320px) {
  .wb-grid { grid-template-columns: minmax(0, 1fr) 300px; }
  .col-doctor { display: none; }
}
@media (max-width: 1180px) {
  .wb-grid { grid-template-columns: minmax(0, 1fr); }
  .wb-side { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); align-items: start; }
  .wb-side > :first-child { grid-column: 1 / -1; }
}
@media (max-width: 760px) {
  .wb-side { grid-template-columns: 1fr; }
  .wb-side > :first-child { grid-column: auto; }
  .task-row { grid-template-columns: 1fr auto; gap: 8px 12px; }
  .task-exam { grid-column: 1 / 2; grid-row: 2; }
  .task-side { grid-column: 2; grid-row: 1 / span 2; }
  .task-sub { white-space: normal; }
  .task-list { padding-left: 16px; padding-right: 16px; }
  .recent-body { padding-left: 4px; padding-right: 4px; }
}
</style>
