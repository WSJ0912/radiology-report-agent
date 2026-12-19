<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import {
  Activity, AlertTriangle, CalendarDays, ChartLine, ChartPie, Gauge, Info, RefreshCw,
  ShieldCheck, Sparkles, Timer, Users,
} from 'lucide-vue-next'
import { api } from '@/api'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import EChart from '@/components/EChart.vue'
import { QC_LEVELS } from '@/utils/constants'
import { fmtScore, formatCount, formatDate, formatMs, formatPercent, text } from '@/utils/format'
import {
  CHART_COLORS, CHART_FONT, categoryAxis, chartGrid, chartTooltip, valueAxis,
} from '@/utils/charts'

const dayChoices = [7, 14, 30]
const days = ref(14)
const data = ref(null)
const loading = ref(true)
const refreshing = ref(false)
const error = ref('')
let seq = 0

function numeric(value) {
  const n = Number(value)
  return Number.isFinite(n) ? n : 0
}

function tickInterval(length) {
  if (length > 20) return 4
  if (length > 8) return 2
  return 0
}

const summary = computed(() => {
  const s = (data.value && data.value.summary) || {}
  return {
    totalStudies: numeric(s.totalStudies),
    totalReports: numeric(s.totalReports),
    aiReports: numeric(s.aiReports),
    aiRate: numeric(s.aiRate),
    avgQcScore: numeric(s.avgQcScore),
    passRate: numeric(s.passRate),
    approvedReports: numeric(s.approvedReports),
    avgAiLatencyMs: numeric(s.avgAiLatencyMs),
    aiSuccessRate: numeric(s.aiSuccessRate),
    totalInvocations: numeric(s.totalInvocations),
  }
})

const trend = computed(() => (data.value && data.value.trend) || [])
const modalitySource = computed(() => (data.value && data.value.modalityDistribution) || [])
const qcSource = computed(() => (data.value && data.value.qcDistribution) || [])
const aiUsage = computed(() => (data.value && data.value.aiUsage) || [])

const trendTotals = computed(() => {
  return trend.value.reduce(
    (acc, row) => {
      acc.studies += numeric(row.studies)
      acc.reports += numeric(row.reports)
      acc.approved += numeric(row.approved)
      return acc
    },
    { studies: 0, reports: 0, approved: 0 },
  )
})

const hasTrendData = computed(() => trendTotals.value.studies > 0 || trendTotals.value.reports > 0 || trendTotals.value.approved > 0)

const MODALITY_COLORS = {
  CT: CHART_COLORS.pine,
  MR: CHART_COLORS.blueGrey,
  DR: CHART_COLORS.amber,
  US: CHART_COLORS.sand,
}
const MODALITY_FALLBACK = [CHART_COLORS.pine, CHART_COLORS.blueGrey, CHART_COLORS.amber, CHART_COLORS.sand, '#6F8B7E', '#8C6E5A']

const modalityRows = computed(() => {
  const rows = modalitySource.value
    .map((x) => ({ modality: String(x.modality || '未分类'), count: numeric(x.count) }))
    .filter((x) => x.count > 0)
    .sort((a, b) => b.count - a.count)
  return rows.map((x, i) => ({
    ...x,
    color: MODALITY_COLORS[x.modality] || MODALITY_FALLBACK[i % MODALITY_FALLBACK.length],
  }))
})

const modalityTotal = computed(() => modalityRows.value.reduce((acc, x) => acc + x.count, 0))

function modalityShare(count) {
  return modalityTotal.value > 0 ? formatPercent((count * 100) / modalityTotal.value) : '—'
}

const QC_ORDER = ['PASS', 'WARN', 'FAIL']
const QC_COLORS = {
  PASS: CHART_COLORS.ok,
  WARN: CHART_COLORS.amber,
  FAIL: CHART_COLORS.danger,
}
const qcRows = computed(() => QC_ORDER.map((level) => {
  const found = qcSource.value.find((x) => x.level === level)
  return {
    level,
    label: (QC_LEVELS[level] && QC_LEVELS[level].label) || level,
    count: numeric(found && found.count),
    color: QC_COLORS[level],
  }
}))
const qcTotal = computed(() => qcRows.value.reduce((acc, x) => acc + x.count, 0))

const workload = computed(() => {
  const rows = (data.value && data.value.doctorWorkload) || []
  return rows
    .map((x) => ({
      doctorId: x.doctorId === undefined ? null : x.doctorId,
      doctorName: text(x.doctorName, '未分配'),
      reports: numeric(x.reports),
      approved: numeric(x.approved),
      avgQcScore: x.avgQcScore === null || x.avgQcScore === undefined ? null : numeric(x.avgQcScore),
    }))
    .filter((x) => x.reports > 0 || x.approved > 0)
})
const maxWorkload = computed(() => workload.value.reduce((max, x) => Math.max(max, x.reports), 0))

function workloadBarWidth(value) {
  if (!maxWorkload.value) return '0%'
  return Math.max(4, Math.round((value / maxWorkload.value) * 100)) + '%'
}

function workloadScoreText(row) {
  if (row.avgQcScore === null) return '—'
  if (row.avgQcScore === 0 && row.reports > 0) return '—'
  return fmtScore(row.avgQcScore)
}

function workloadScoreTone(row) {
  const value = row.avgQcScore
  if (value === null || (value === 0 && row.reports > 0)) return 'score-muted'
  if (value >= 85) return 'score-ok'
  if (value >= 70) return 'score-warn'
  return 'score-danger'
}

const aiTotals = computed(() => {
  return aiUsage.value.reduce(
    (acc, row) => {
      acc.invocations += numeric(row.invocations)
      acc.success += numeric(row.success)
      return acc
    },
    { invocations: 0, success: 0 },
  )
})

const aiSuccessText = computed(() => {
  if (aiTotals.value.invocations <= 0) return '—'
  return formatPercent((aiTotals.value.success * 100) / aiTotals.value.invocations)
})

const hasAiData = computed(() => aiUsage.value.some((x) => numeric(x.invocations) > 0 || numeric(x.success) > 0))
const hasAnyData = computed(() => summary.value.totalStudies > 0 || summary.value.totalReports > 0 || qcTotal.value > 0 || aiTotals.value.invocations > 0)

const rangeDescription = computed(() => {
  const d = data.value
  if (!d) return '按日查看检查、报告、质控与 AI 使用情况。'
  return '统计 ' + formatDate(d.from) + ' 至 ' + formatDate(d.to) + ' 的检查、报告、质控与 AI 使用情况。'
})

const metricCells = computed(() => {
  const s = summary.value
  const hasQc = qcTotal.value > 0
  const hasReports = s.totalReports > 0
  const hasInvocations = s.totalInvocations > 0
  return [
    {
      key: 'qc',
      label: '质控通过率',
      value: hasQc ? formatPercent(s.passRate) : '—',
      hint: hasQc ? '平均质控分 ' + fmtScore(s.avgQcScore) + ' 分' : '暂无质控记录',
      icon: ShieldCheck,
    },
    {
      key: 'aiRate',
      label: 'AI 辅助占比',
      value: hasReports ? formatPercent(s.aiRate) : '—',
      hint: hasReports ? 'AI 辅助报告 ' + formatCount(s.aiReports) + ' 份' : '暂无报告记录',
      icon: Sparkles,
    },
    {
      key: 'aiSuccess',
      label: 'AI 调用成功率',
      value: hasInvocations ? formatPercent(s.aiSuccessRate) : '—',
      hint: hasInvocations ? '调用 ' + formatCount(s.totalInvocations) + ' 次' : '暂无 AI 调用',
      icon: Gauge,
    },
    {
      key: 'latency',
      label: '平均 AI 响应',
      value: hasInvocations ? formatMs(s.avgAiLatencyMs) : '—',
      hint: hasInvocations ? '模型生成平均耗时' : '暂无 AI 调用',
      icon: Timer,
    },
  ]
})

const trendOption = computed(() => {
  const list = trend.value
  const labels = list.map((t) => t.label || formatDate(t.date).slice(5))
  return {
    animationDuration: 450,
    color: [CHART_COLORS.pine, CHART_COLORS.amber, CHART_COLORS.blueGrey],
    tooltip: chartTooltip({
      formatter: (params) => {
        const arr = Array.isArray(params) ? params : [params]
        const title = arr.length ? arr[0].axisValue : ''
        const rows = arr.map((p) => p.marker + p.seriesName + '　<b>' + (p.value ?? 0) + '</b>').join('<br/>')
        return '<div style="font-size:11px;opacity:.68;margin-bottom:3px">' + title + '</div>' + rows
      },
    }),
    legend: {
      top: 0,
      right: 0,
      itemWidth: 12,
      itemHeight: 3,
      itemGap: 16,
      icon: 'roundRect',
      textStyle: { color: CHART_COLORS.ink2, fontSize: 11, fontFamily: CHART_FONT },
    },
    grid: chartGrid({ top: 34, left: 0, right: 4, bottom: 0 }),
    xAxis: categoryAxis(labels, {
      boundaryGap: false,
      axisLabel: { interval: tickInterval(labels.length), fontSize: 10.5 },
    }),
    yAxis: valueAxis({ splitNumber: 4 }),
    series: [
      {
        name: '检查',
        type: 'line',
        data: list.map((t) => numeric(t.studies)),
        smooth: 0.25,
        symbol: 'circle',
        symbolSize: 5,
        showSymbol: list.length <= 14,
        lineStyle: { width: 2, color: CHART_COLORS.pine },
        itemStyle: { color: CHART_COLORS.pine },
        emphasis: { focus: 'series' },
      },
      {
        name: '报告',
        type: 'line',
        data: list.map((t) => numeric(t.reports)),
        smooth: 0.25,
        symbol: 'circle',
        symbolSize: 5,
        showSymbol: list.length <= 14,
        lineStyle: { width: 2, color: CHART_COLORS.amber },
        itemStyle: { color: CHART_COLORS.amber },
        emphasis: { focus: 'series' },
      },
      {
        name: '审核通过',
        type: 'line',
        data: list.map((t) => numeric(t.approved)),
        smooth: 0.25,
        symbol: 'circle',
        symbolSize: 5,
        showSymbol: list.length <= 14,
        lineStyle: { width: 1.8, type: 'dashed', color: CHART_COLORS.blueGrey },
        itemStyle: { color: CHART_COLORS.blueGrey },
        emphasis: { focus: 'series' },
      },
    ],
  }
})

const modalityOption = computed(() => ({
  animationDuration: 450,
  tooltip: chartTooltip({
    trigger: 'item',
    formatter: (p) => p.marker + p.name + '　<b>' + formatCount(p.value) + '</b> 例（' + formatPercent(p.percent) + '）',
  }),
  series: [
    {
      name: '检查模态',
      type: 'pie',
      radius: ['56%', '78%'],
      center: ['50%', '50%'],
      avoidLabelOverlap: false,
      label: { show: false },
      labelLine: { show: false },
      itemStyle: { borderColor: CHART_COLORS.surface, borderWidth: 3, borderRadius: 2 },
      emphasis: { scale: false, itemStyle: { borderColor: CHART_COLORS.surface, borderWidth: 3 } },
      data: modalityRows.value.map((row) => ({
        name: row.modality,
        value: row.count,
        itemStyle: { color: row.color },
      })),
    },
  ],
}))

const qcOption = computed(() => ({
  animationDuration: 450,
  tooltip: chartTooltip({
    formatter: (params) => {
      const p = Array.isArray(params) ? params[0] : params
      if (!p) return ''
      return p.axisValue + '：<b>' + (p.value ?? 0) + '</b> 次'
    },
  }),
  grid: chartGrid({ top: 28, left: 0, right: 4, bottom: 0 }),
  xAxis: categoryAxis(qcRows.value.map((r) => r.label), { axisLabel: { fontSize: 12 } }),
  yAxis: valueAxis({ splitNumber: 3 }),
  series: [
    {
      type: 'bar',
      barMaxWidth: 48,
      data: qcRows.value.map((r) => ({
        value: r.count,
        itemStyle: { color: r.color, borderRadius: [2, 2, 0, 0] },
      })),
      label: {
        show: true,
        position: 'top',
        color: CHART_COLORS.ink2,
        fontSize: 12,
        fontFamily: CHART_FONT,
        formatter: '{c}',
      },
    },
  ],
}))

const aiOption = computed(() => {
  const list = aiUsage.value
  const labels = list.map((x) => x.label || formatDate(x.date).slice(5))
  return {
    animationDuration: 450,
    color: [CHART_COLORS.pine, CHART_COLORS.amber],
    tooltip: chartTooltip({
      formatter: (params) => {
        const arr = Array.isArray(params) ? params : [params]
        const title = arr.length ? arr[0].axisValue : ''
        const idx = arr.length ? arr[0].dataIndex : 0
        const item = list[idx] || {}
        const inv = numeric(item.invocations)
        const suc = numeric(item.success)
        const rows = arr.map((p) => p.marker + p.seriesName + '　<b>' + (p.value ?? 0) + '</b> 次').join('<br/>')
        const rate = inv > 0 ? '<br/><span style="opacity:.74">当日成功率 ' + formatPercent((suc * 100) / inv) + '</span>' : ''
        return '<div style="font-size:11px;opacity:.68;margin-bottom:3px">' + title + '</div>' + rows + rate
      },
    }),
    legend: {
      top: 0,
      right: 0,
      itemWidth: 10,
      itemHeight: 8,
      itemGap: 16,
      icon: 'roundRect',
      textStyle: { color: CHART_COLORS.ink2, fontSize: 11, fontFamily: CHART_FONT },
    },
    grid: chartGrid({ top: 34, left: 0, right: 4, bottom: 0 }),
    xAxis: categoryAxis(labels, {
      axisLabel: { interval: tickInterval(labels.length), fontSize: 10.5 },
    }),
    yAxis: valueAxis({ splitNumber: 3 }),
    series: [
      {
        name: '调用次数',
        type: 'bar',
        barMaxWidth: 18,
        data: list.map((x) => numeric(x.invocations)),
        itemStyle: { color: CHART_COLORS.pine, borderRadius: [2, 2, 0, 0] },
      },
      {
        name: '成功次数',
        type: 'line',
        data: list.map((x) => numeric(x.success)),
        smooth: 0.25,
        symbol: 'circle',
        symbolSize: 5,
        showSymbol: list.length <= 14,
        lineStyle: { width: 2, color: CHART_COLORS.amber },
        itemStyle: { color: CHART_COLORS.amber },
      },
    ],
  }
})

function selectDays(next) {
  if (next === days.value) return
  days.value = next
  data.value = null
  error.value = ''
  load()
}

async function load() {
  const requestId = ++seq
  if (data.value) refreshing.value = true
  else loading.value = true
  error.value = ''
  try {
    const res = await api.dashboard.analytics(days.value)
    if (requestId !== seq) return
    data.value = res || null
  } catch (err) {
    if (requestId !== seq) return
    error.value = (err && err.message) || '统计数据加载失败，请稍后重试'
  } finally {
    if (requestId === seq) {
      loading.value = false
      refreshing.value = false
    }
  }
}

onMounted(load)
onBeforeUnmount(() => { seq += 1 })
</script>

<template>
  <div class="page analytics-page">
    <PageHeader title="质控分析" :description="rangeDescription">
      <template #actions>
        <button type="button" class="btn btn-quiet btn-sm" :disabled="loading || refreshing" @click="load()">
          <RefreshCw :size="15" :stroke-width="1.7" :class="{ spin: loading || refreshing }" aria-hidden="true" />
          {{ refreshing ? '刷新中…' : '刷新' }}
        </button>
      </template>
    </PageHeader>

    <div class="ac-controls">
      <div class="seg ac-range" role="group" aria-label="选择统计周期">
        <button
          v-for="item in dayChoices"
          :key="item"
          type="button"
          class="seg-btn"
          :class="{ active: days === item }"
          :aria-pressed="days === item"
          @click="selectDays(item)"
        >
          近 {{ item }} 天
        </button>
      </div>
      <span v-if="data" class="ac-range-note">
        <CalendarDays :size="14" :stroke-width="1.7" aria-hidden="true" />
        {{ formatDate(data.from) }} 至 {{ formatDate(data.to) }}
      </span>
    </div>

    <div class="sr-only" role="status" aria-live="polite">
      {{ loading ? '正在加载统计数据' : (data ? '统计数据已加载' : '') }}
    </div>

    <div v-if="loading && !data" class="ac-skeleton" aria-hidden="true">
      <div class="ac-sk-ledger">
        <div class="ac-sk-primary">
          <SkeletonBlock width="126px" height="12px" />
          <SkeletonBlock width="190px" height="58px" />
          <SkeletonBlock width="250px" height="14px" />
        </div>
        <div class="ac-sk-metrics">
          <div v-for="i in 4" :key="i" class="ac-sk-metric">
            <SkeletonBlock width="86px" height="12px" />
            <SkeletonBlock width="112px" height="32px" />
            <SkeletonBlock width="142px" height="12px" />
          </div>
        </div>
      </div>
      <div class="ac-row">
        <div class="panel ac-sk-panel">
          <SkeletonBlock width="180px" height="20px" />
          <SkeletonBlock :height="250" radius="3px" />
        </div>
        <div class="panel ac-sk-panel">
          <SkeletonBlock width="150px" height="20px" />
          <SkeletonBlock :height="250" radius="3px" />
        </div>
      </div>
      <div class="ac-row ac-row-mid">
        <div class="panel ac-sk-panel">
          <SkeletonBlock width="160px" height="20px" />
          <SkeletonBlock :height="210" radius="3px" />
        </div>
        <div class="panel ac-sk-panel">
          <SkeletonBlock width="170px" height="20px" />
          <SkeletonBlock :height="210" radius="3px" />
        </div>
      </div>
      <div class="panel ac-sk-panel">
        <SkeletonBlock width="150px" height="20px" />
        <SkeletonBlock :height="230" radius="3px" />
      </div>
    </div>

    <div v-else-if="error && !data" class="panel ac-error" role="alert">
      <div class="ac-error-icon"><AlertTriangle :size="24" :stroke-width="1.7" aria-hidden="true" /></div>
      <h2>统计数据加载失败</h2>
      <p>{{ error }}</p>
      <button type="button" class="btn btn-primary btn-sm" @click="load()">
        <RefreshCw :size="14" :stroke-width="1.7" aria-hidden="true" />
        重新加载
      </button>
    </div>

    <div v-else-if="data" class="ac-content" :class="{ 'is-refreshing': refreshing }" :aria-busy="refreshing">
      <div v-if="error" class="alert alert-danger" role="alert">
        <AlertTriangle :size="16" :stroke-width="1.7" aria-hidden="true" />
        <span>数据刷新失败，当前显示上次加载的结果。<button type="button" class="btn-link ac-inline-retry" @click="load()">重新加载</button></span>
      </div>
      <div v-if="!hasAnyData" class="alert alert-pine">
        <Info :size="16" :stroke-width="1.7" aria-hidden="true" />
        <span>所选周期内暂无检查、质控或 AI 使用数据。可切换时间范围后查看。</span>
      </div>

      <section class="ac-ledger" aria-label="周期核心指标">
        <div class="ac-ledger-primary">
          <div class="ac-ledger-eyebrow">
            <Activity :size="16" :stroke-width="1.7" aria-hidden="true" />
            周期检查总量
          </div>
          <div class="ac-figure-row">
            <span class="ac-ledger-figure">{{ formatCount(summary.totalStudies) }}</span>
            <span class="ac-ledger-unit">例检查</span>
          </div>
          <div class="ac-ledger-sub">
            <span>报告 <strong>{{ formatCount(summary.totalReports) }}</strong> 份</span>
            <span class="sep" aria-hidden="true">·</span>
            <span>审核通过 <strong>{{ formatCount(summary.approvedReports) }}</strong> 份</span>
          </div>
          <div class="ac-ledger-date">
            <CalendarDays :size="14" :stroke-width="1.7" aria-hidden="true" />
            统计区间 {{ formatDate(data.from) }} 至 {{ formatDate(data.to) }}
          </div>
        </div>
        <div class="ac-metrics">
          <article v-for="cell in metricCells" :key="cell.key" class="ac-metric">
            <div class="ac-metric-label">
              <component :is="cell.icon" :size="16" :stroke-width="1.7" aria-hidden="true" />
              <span>{{ cell.label }}</span>
            </div>
            <div class="ac-metric-value">{{ cell.value }}</div>
            <div class="ac-metric-hint">{{ cell.hint }}</div>
          </article>
        </div>
      </section>

      <div class="ac-row">
        <section class="panel ac-panel ac-trend-panel" aria-labelledby="ac-trend-title">
          <header class="ac-panel-head">
            <div>
              <h2 id="ac-trend-title" class="ac-panel-title">检查与审核趋势</h2>
              <p class="ac-panel-desc">按日统计新增检查、报告与审核通过数量</p>
            </div>
            <div class="ac-trend-totals" aria-label="周期合计">
              <span><i class="ac-tot-dot" :style="{ background: CHART_COLORS.pine }" aria-hidden="true"></i>检查 {{ formatCount(trendTotals.studies) }}</span>
              <span><i class="ac-tot-dot" :style="{ background: CHART_COLORS.amber }" aria-hidden="true"></i>报告 {{ formatCount(trendTotals.reports) }}</span>
              <span><i class="ac-tot-dot" :style="{ background: CHART_COLORS.blueGrey }" aria-hidden="true"></i>审核通过 {{ formatCount(trendTotals.approved) }}</span>
            </div>
          </header>
          <div v-if="hasTrendData" class="ac-chart">
            <EChart :option="trendOption" :height="282" aria-label="每日检查、报告与审核通过趋势折线图" />
          </div>
          <div v-else class="ac-chart-empty">
            <EmptyState :icon="ChartLine" title="暂无趋势数据" description="所选周期内还没有检查或报告记录。" compact />
          </div>
        </section>

        <section class="panel ac-panel ac-modality-panel" aria-labelledby="ac-modality-title">
          <header class="ac-panel-head">
            <div>
              <h2 id="ac-modality-title" class="ac-panel-title">检查模态分布</h2>
              <p class="ac-panel-desc">按检查模态统计检查数量</p>
            </div>
          </header>
          <div v-if="modalityRows.length" class="ac-modality-body">
            <div class="ac-donut">
              <EChart :option="modalityOption" :height="206" aria-label="检查模态分布环形图" />
              <div class="ac-donut-center" aria-hidden="true">
                <strong>{{ formatCount(modalityTotal) }}</strong>
                <span>检查总数</span>
              </div>
            </div>
            <ul class="ac-modality-list" aria-label="检查模态图例">
              <li v-for="row in modalityRows" :key="row.modality">
                <span class="ac-modality-dot" :style="{ background: row.color }" aria-hidden="true"></span>
                <span class="ac-modality-name">{{ row.modality }}</span>
                <span class="ac-modality-count">{{ formatCount(row.count) }}</span>
                <span class="ac-modality-pct">{{ modalityShare(row.count) }}</span>
              </li>
            </ul>
          </div>
          <div v-else class="ac-chart-empty">
            <EmptyState :icon="ChartPie" title="暂无模态分布" description="所选周期内还没有检查记录。" compact />
          </div>
        </section>
      </div>

      <div class="ac-row ac-row-mid">
        <section class="panel ac-panel ac-qc-panel" aria-labelledby="ac-qc-title">
          <header class="ac-panel-head">
            <div>
              <h2 id="ac-qc-title" class="ac-panel-title">质控结果分布</h2>
              <p class="ac-panel-desc">按质控等级统计执行次数</p>
            </div>
            <span class="ac-panel-count">共 {{ formatCount(qcTotal) }} 次</span>
          </header>
          <template v-if="qcTotal > 0">
            <div class="ac-chart">
              <EChart :option="qcOption" :height="212" aria-label="通过、需关注、不通过质控次数柱状图" />
            </div>
            <div class="ac-qc-foot">
              <p class="ac-insight">
                本周期共执行质控 <strong>{{ formatCount(qcTotal) }}</strong> 次：通过 <strong>{{ qcRows[0].count }}</strong> 次，需关注 <strong>{{ qcRows[1].count }}</strong> 次，不通过 <strong>{{ qcRows[2].count }}</strong> 次。
              </p>
              <p class="ac-note">通过线 85 分 · 70–84 分需关注 · 低于 70 分不通过</p>
            </div>
          </template>
          <div v-else class="ac-chart-empty">
            <EmptyState :icon="Gauge" title="暂无质控记录" description="报告保存并执行质控后，这里会显示得分等级分布。" compact />
          </div>
        </section>

        <section class="panel ac-panel ac-workload-panel" aria-labelledby="ac-workload-title">
          <header class="ac-panel-head">
            <div>
              <h2 id="ac-workload-title" class="ac-panel-title">医师工作量</h2>
              <p class="ac-panel-desc">周期内报告量、审核通过与平均质控分</p>
            </div>
            <span class="ac-panel-count">{{ workload.length }} 位医师</span>
          </header>
          <div v-if="workload.length" class="ac-wl-wrap">
            <table class="ac-wl-table">
              <thead>
                <tr>
                  <th scope="col">医师</th>
                  <th scope="col">报告量</th>
                  <th scope="col">审核通过</th>
                  <th scope="col">平均质控分</th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="(doc, i) in workload" :key="doc.doctorId ?? i">
                  <td class="ac-wl-name">{{ doc.doctorName }}</td>
                  <td>
                    <div class="ac-wl-bar">
                      <span class="ac-wl-track" aria-hidden="true"><span class="ac-wl-fill" :style="{ width: workloadBarWidth(doc.reports) }"></span></span>
                      <span class="ac-wl-count">{{ formatCount(doc.reports) }}</span>
                    </div>
                  </td>
                  <td class="ac-wl-num">{{ formatCount(doc.approved) }}</td>
                  <td><span class="ac-wl-score" :class="workloadScoreTone(doc)">{{ workloadScoreText(doc) }}</span></td>
                </tr>
              </tbody>
            </table>
            <p class="ac-note ac-wl-note">按周期内新建报告量统计；平均质控分仅统计已有质控记录的报告。</p>
          </div>
          <div v-else class="ac-chart-empty">
            <EmptyState :icon="Users" title="暂无医师工作量" description="所选周期内还没有分配到医师的报告。" compact />
          </div>
        </section>
      </div>

      <section class="panel ac-panel ac-ai-panel" aria-labelledby="ac-ai-title">
        <header class="ac-panel-head">
          <div>
            <h2 id="ac-ai-title" class="ac-panel-title">AI 使用趋势</h2>
            <p class="ac-panel-desc">每日 AI 调用次数与成功次数</p>
          </div>
          <span class="ac-panel-count">共 {{ formatCount(aiTotals.invocations) }} 次调用</span>
        </header>
        <p class="ac-ai-lead">
          近 {{ days }} 天共发起 AI 调用 <strong>{{ formatCount(aiTotals.invocations) }}</strong> 次，成功 <strong>{{ formatCount(aiTotals.success) }}</strong> 次，成功率 <strong>{{ aiSuccessText }}</strong>；AI 辅助报告 <strong>{{ formatCount(summary.aiReports) }}</strong> 份，占报告总量 <strong>{{ summary.totalReports ? formatPercent(summary.aiRate) : '—' }}</strong>。
        </p>
        <div v-if="hasAiData" class="ac-chart ac-ai-chart">
          <EChart :option="aiOption" :height="256" aria-label="每日 AI 调用次数与成功次数柱线组合图" />
        </div>
        <div v-else class="ac-chart-empty">
          <EmptyState :icon="Sparkles" title="暂无 AI 调用记录" description="使用 AI 辅助生成报告后，这里会记录调用次数与成功情况。" compact />
        </div>
      </section>
    </div>
  </div>
</template>

<style scoped>
.analytics-page { max-width: 1500px; }

.ac-controls {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;
  flex-wrap: wrap;
  margin-bottom: 14px;
}
.ac-range { width: fit-content; }
.ac-range-note {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  margin: 0;
  font-size: 12px;
  color: var(--muted);
  letter-spacing: .02em;
  font-variant-numeric: tabular-nums;
}

.ac-content { display: flex; flex-direction: column; gap: 14px; transition: opacity .16s ease; }
.ac-content.is-refreshing { opacity: .6; }
.ac-inline-retry { margin-left: 6px; }

.ac-ledger {
  display: grid;
  grid-template-columns: minmax(0, 1.02fr) minmax(0, 1.35fr);
  background: var(--surface);
  border: 1px solid var(--line);
  border-radius: 4px;
  overflow: hidden;
  box-shadow: var(--shadow-sm);
}
.ac-ledger-primary {
  position: relative;
  display: flex;
  flex-direction: column;
  min-height: 210px;
  padding: 23px 28px 20px;
  background: var(--pine-deep);
  color: #F1EEE3;
  overflow: hidden;
}
.ac-ledger-primary::after {
  content: '';
  position: absolute;
  right: -64px;
  bottom: -88px;
  width: 230px;
  height: 230px;
  border-radius: 50%;
  border: 1px solid rgba(235, 231, 217, .16);
  box-shadow: 0 0 0 26px rgba(235, 231, 217, .035), 0 0 0 56px rgba(235, 231, 217, .022);
  pointer-events: none;
}
.ac-ledger-eyebrow {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  letter-spacing: .13em;
  color: #D8D1BF;
}
.ac-figure-row { display: flex; align-items: baseline; gap: 10px; margin-top: 13px; }
.ac-ledger-figure {
  font-family: var(--serif);
  font-weight: 600;
  font-size: 64px;
  line-height: 1;
  letter-spacing: -.02em;
  color: #FAF7EC;
  font-variant-numeric: tabular-nums;
}
.ac-ledger-unit { font-size: 13px; color: #BBB6A5; letter-spacing: .08em; }
.ac-ledger-sub {
  display: flex;
  align-items: center;
  gap: 7px;
  flex-wrap: wrap;
  margin-top: 6px;
  font-size: 12.5px;
  line-height: 1.7;
  color: #D2CDBD;
}
.ac-ledger-sub strong { font-weight: 600; color: #FAF7EC; font-variant-numeric: tabular-nums; }
.ac-ledger-sub .sep { opacity: .5; }
.ac-ledger-date {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  margin-top: auto;
  padding-top: 22px;
  font-size: 11.5px;
  color: #A8B3AC;
  letter-spacing: .02em;
  position: relative;
  z-index: 1;
}

.ac-metrics {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 1px;
  background: var(--line);
}
.ac-metric {
  display: flex;
  flex-direction: column;
  gap: 5px;
  min-width: 0;
  padding: 18px 22px 16px;
  background: var(--surface);
}
.ac-metric-label {
  display: flex;
  align-items: center;
  gap: 7px;
  font-size: 12px;
  letter-spacing: .03em;
  color: var(--ink-2);
}
.ac-metric-label svg { flex: none; color: var(--pine); }
.ac-metric-value {
  font-family: var(--serif);
  font-size: 32px;
  line-height: 1.25;
  font-weight: 600;
  letter-spacing: -.01em;
  color: var(--ink);
  font-variant-numeric: tabular-nums;
}
.ac-metric-hint { font-size: 11.5px; line-height: 1.5; color: var(--muted); }

.ac-row { display: grid; grid-template-columns: minmax(0, 1.65fr) minmax(0, 1fr); gap: 14px; align-items: stretch; }
.ac-row-mid { grid-template-columns: minmax(0, 1fr) minmax(0, 1.22fr); }
.ac-panel { min-width: 0; padding: 18px 20px 16px; }
.ac-panel-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}
.ac-panel-title {
  margin: 0;
  font-family: var(--serif);
  font-size: 19px;
  font-weight: 600;
  line-height: 1.35;
  letter-spacing: .01em;
  color: var(--ink);
}
.ac-panel-desc { margin: 4px 0 0; font-size: 11.5px; line-height: 1.55; color: var(--muted); }
.ac-panel-count {
  display: inline-flex;
  align-items: center;
  margin-top: 4px;
  padding: 2px 8px;
  border: 1px solid var(--line);
  border-radius: 2px;
  font-size: 11px;
  color: var(--muted);
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}
.ac-trend-totals {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 5px 12px;
  margin: 4px 0 0;
  font-size: 11.5px;
  color: var(--ink-2);
  font-variant-numeric: tabular-nums;
}
.ac-trend-totals span { display: inline-flex; align-items: center; gap: 5px; white-space: nowrap; }
.ac-tot-dot { display: inline-block; width: 7px; height: 7px; border-radius: 50%; flex: none; }
.ac-chart { min-width: 0; margin-top: 12px; }
.ac-chart-empty { padding: 16px 0 4px; }

.ac-modality-body { display: flex; align-items: center; gap: 10px; padding-top: 10px; }
.ac-donut { position: relative; flex: 0 0 204px; width: 204px; height: 204px; margin-left: -6px; }
.ac-donut-center {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  pointer-events: none;
}
.ac-donut-center strong { font-family: var(--serif); font-size: 25px; font-weight: 600; line-height: 1.1; color: var(--ink); font-variant-numeric: tabular-nums; }
.ac-donut-center span { font-size: 10.5px; letter-spacing: .04em; color: var(--muted); }
.ac-modality-list { list-style: none; flex: 1; min-width: 0; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 9px; }
.ac-modality-list li {
  display: grid;
  grid-template-columns: 9px minmax(28px, 1fr) auto auto;
  align-items: center;
  gap: 7px;
  font-size: 12px;
}
.ac-modality-dot { width: 8px; height: 8px; border-radius: 50%; }
.ac-modality-name { font-weight: 600; letter-spacing: .02em; color: var(--ink); }
.ac-modality-count { color: var(--ink); font-variant-numeric: tabular-nums; }
.ac-modality-pct { width: 44px; text-align: right; font-size: 11px; color: var(--muted); font-variant-numeric: tabular-nums; }

.ac-qc-foot { margin-top: 12px; padding-top: 11px; border-top: 1px solid var(--line); }
.ac-insight { margin: 0; font-size: 12.5px; line-height: 1.65; color: var(--ink-2); }
.ac-insight strong { font-weight: 600; color: var(--ink); font-variant-numeric: tabular-nums; }
.ac-note { margin: 4px 0 0; font-size: 11px; line-height: 1.6; color: var(--muted); }

.ac-wl-wrap { margin-top: 10px; overflow-x: auto; }
.ac-wl-table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
.ac-wl-table th {
  padding: 4px 4px 9px;
  text-align: left;
  font-size: 11px;
  font-weight: 500;
  letter-spacing: .05em;
  color: var(--muted);
  border-bottom: 1px solid var(--line-strong);
  white-space: nowrap;
}
.ac-wl-table td { padding: 10px 4px; border-bottom: 1px solid var(--line); vertical-align: middle; }
.ac-wl-table tbody tr:last-child td { border-bottom: 0; }
.ac-wl-table th:not(:first-child), .ac-wl-table td:not(:first-child) { text-align: right; }
.ac-wl-name { padding-right: 12px !important; font-weight: 600; color: var(--ink); white-space: nowrap; }
.ac-wl-table th:nth-child(2) { width: 42%; min-width: 140px; text-align: right; }
.ac-wl-bar { display: flex; align-items: center; justify-content: flex-end; gap: 8px; min-width: 126px; }
.ac-wl-track { display: block; flex: 1; max-width: 116px; height: 5px; border-radius: 2px; background: var(--pine-soft); overflow: hidden; }
.ac-wl-fill { display: block; height: 100%; min-width: 2px; border-radius: 2px; background: var(--pine); }
.ac-wl-count { flex: none; width: 24px; text-align: right; font-weight: 600; color: var(--ink); font-variant-numeric: tabular-nums; }
.ac-wl-num { color: var(--ink-2); font-variant-numeric: tabular-nums; }
.ac-wl-score { font-family: var(--serif); font-size: 16px; font-weight: 600; font-variant-numeric: tabular-nums; }
.score-ok { color: var(--ok); }
.score-warn { color: var(--amber); }
.score-danger { color: var(--danger); }
.score-muted { color: var(--muted); }
.ac-wl-note { margin-top: 6px; }

.ac-ai-lead { margin: 12px 0 2px; font-size: 13px; line-height: 1.75; color: var(--ink-2); }
.ac-ai-lead strong { font-weight: 600; color: var(--ink); font-variant-numeric: tabular-nums; }
.ac-ai-chart { margin-top: 8px; }

.ac-error {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-height: 360px;
  padding: 56px 24px;
  text-align: center;
}
.ac-error-icon {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 54px;
  height: 54px;
  margin-bottom: 4px;
  border-radius: 50%;
  background: var(--danger-soft);
  color: var(--danger);
}
.ac-error h2 { margin: 0; font-family: var(--serif); font-size: 21px; font-weight: 600; color: var(--ink); }
.ac-error p { margin: 0 0 8px; max-width: 520px; font-size: 13px; line-height: 1.7; color: var(--muted); }

.ac-skeleton { display: flex; flex-direction: column; gap: 14px; }
.ac-sk-ledger {
  display: grid;
  grid-template-columns: minmax(0, 1.02fr) minmax(0, 1.35fr);
  background: var(--surface);
  border: 1px solid var(--line);
  border-radius: 4px;
  overflow: hidden;
}
.ac-sk-primary { display: flex; flex-direction: column; gap: 16px; padding: 24px 28px; background: var(--paper); }
.ac-sk-metrics { display: grid; grid-template-columns: 1fr 1fr; gap: 1px; background: var(--line); }
.ac-sk-metric { display: flex; flex-direction: column; gap: 11px; padding: 20px 22px; background: var(--surface); }
.ac-sk-panel { display: flex; flex-direction: column; gap: 16px; min-height: 300px; padding: 18px 20px; }

@media (max-width: 1150px) {
  .ac-ledger, .ac-sk-ledger { grid-template-columns: 1fr; }
  .ac-row, .ac-row-mid { grid-template-columns: 1fr; }
  .ac-ledger-primary { min-height: 0; }
  .ac-ledger-date { margin-top: 4px; padding-top: 14px; }
}
@media (max-width: 680px) {
  .ac-ledger-primary { padding: 20px; }
  .ac-ledger-figure { font-size: 52px; }
  .ac-metric { padding: 16px; }
  .ac-metric-value { font-size: 27px; }
  .ac-panel { padding: 16px 14px 14px; }
  .ac-modality-body { flex-direction: column; align-items: stretch; }
  .ac-donut { margin: 0 auto; }
  .ac-trend-totals { justify-content: flex-start; }
  .ac-controls { align-items: flex-start; }
}
</style>
