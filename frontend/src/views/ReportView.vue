<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, watch } from 'vue'
import { onBeforeRouteLeave, useRoute } from 'vue-router'
import {
  AlertCircle, AlertTriangle, ArrowLeft, BadgeCheck, Clock3, CloudOff, FileQuestion, FileText,
  Gavel, Info, Loader2, LockKeyhole, RefreshCw, RotateCcw, Save, Send, ShieldCheck, Sparkles,
} from 'lucide-vue-next'

import { api } from '@/api'
import { useAuthStore } from '@/stores/auth'
import { useUiStore } from '@/stores/ui'
import { confirmDialog } from '@/utils/confirm'
import { AI_RESULT_PREFIX } from '@/utils/storage'
import { fmtScore, formatDateTime, normalizeEvidence, patientMeta, text } from '@/utils/format'
import { qcMeta } from '@/utils/constants'

import EmptyState from '@/components/EmptyState.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import StatusPill from '@/components/StatusPill.vue'
import ReportInfoColumn from '@/components/report/ReportInfoColumn.vue'
import ReportQcPanel from '@/components/report/ReportQcPanel.vue'
import ReportAiPanel from '@/components/report/ReportAiPanel.vue'
import ReportComparisonPanel from '@/components/report/ReportComparisonPanel.vue'
import ReportVersionDrawer from '@/components/report/ReportVersionDrawer.vue'

const route = useRoute()
const auth = useAuthStore()
const ui = useUiStore()

const loading = ref(true)
const refreshing = ref(false)
const loadError = ref(null)
const study = ref(null)
const patient = ref(null)
const report = ref(null)
const qcRecords = ref([])
const versions = ref([])
const priors = ref([])
const comparison = ref(null)

const form = reactive({ findings: '', impression: '', recommendation: '' })
const aiMeta = reactive({ aiGenerated: false, aiConfidence: null, aiEvidence: [], aiTemplateId: null })
const baseline = ref('')
const baselineReady = ref(false)
const lastAi = ref(null)

const templates = ref([])
const templatesLoading = ref(false)
const templateError = ref('')
const templatesModality = ref(null)
const selectedTemplateId = ref('')
const selectedPriorId = ref(null)

const contentError = ref('')
const saveError = ref('')
const submitError = ref('')
const qcError = ref('')
const aiError = ref('')
const compareError = ref('')
const reviewError = ref('')
const reviewComment = ref('')

const saving = ref(false)
const submitting = ref(false)
const submitChecking = ref(false)
const runningQc = ref(false)
const generating = ref(false)
const comparing = ref(false)
const reviewing = ref(false)
const reviewingDecision = ref(null)
const restoringNo = ref(null)

const versionsOpen = ref(false)
const versionsLoading = ref(false)
const versionsError = ref('')

const findingsEl = ref(null)
const qcPanelRef = ref(null)

let loadSeq = 0
let templateSeq = 0

const patientName = computed(() => patient.value?.name || study.value?.patientName || '—')
const patientSummary = computed(() => patientMeta(patient.value?.gender || study.value?.gender, patient.value?.age ?? study.value?.age))
const doctorName = computed(() => text(report.value?.doctorName || study.value?.doctorName || ''))
const latestQc = computed(() => qcRecords.value[0] || null)
const qcRunningForView = computed(() => runningQc.value || submitChecking.value)

function snapshot() {
  return JSON.stringify({
    findings: form.findings,
    impression: form.impression,
    recommendation: form.recommendation,
    aiGenerated: aiMeta.aiGenerated,
    aiConfidence: aiMeta.aiConfidence,
    aiEvidence: aiMeta.aiEvidence,
    aiTemplateId: aiMeta.aiTemplateId,
  })
}

const isDirty = computed(() => baselineReady.value && snapshot() !== baseline.value)
const isBusy = computed(() => saving.value || submitting.value || submitChecking.value || runningQc.value || generating.value || comparing.value || reviewing.value || restoringNo.value !== null || refreshing.value)

const canEdit = computed(() => {
  if (auth.role === 'REVIEWER') return false
  if (report.value) return report.value.status === 'DRAFT' || report.value.status === 'REJECTED'
  if (!study.value) return false
  return study.value.status === 'WAITING' || study.value.status === 'DRAFT' || study.value.status === 'REJECTED'
})

const canReview = computed(() => !!auth.canReview && !!report.value && report.value.status === 'SUBMITTED')

const modeTitle = computed(() => {
  if (!auth.canReview) return '报告书写'
  if (auth.role === 'REVIEWER') return '审核报告'
  if (report.value && report.value.status !== 'DRAFT') return '审核报告'
  return '报告书写'
})

const readonlyNotice = computed(() => {
  if (auth.role === 'REVIEWER') return '审核医师仅可查看报告并填写审核结论，不可修改报告正文。'
  if (report.value?.status === 'SUBMITTED') return '报告已提交审核，内容已锁定，等待审核结果。'
  if (report.value?.status === 'APPROVED') return '报告已审核通过并归档，内容不可修改。'
  return '当前报告处于只读状态，暂不可编辑。'
})

const syncLabel = computed(() => {
  if (isDirty.value) return '有未保存修改'
  if (!report.value) return '尚未创建草稿'
  return '已保存同步'
})

const editorSub = computed(() => {
  if (!report.value) return '尚未创建报告 · 可直接书写，或使用 AI 生成草稿后核对保存'
  return '书写医师 ' + doctorName.value + ' · 最近保存 ' + formatDateTime(report.value.updatedAt)
})

const saveDisabled = computed(() => !canEdit.value || isBusy.value || (!!report.value && !isDirty.value))
const submitDisabled = computed(() => !canEdit.value || isBusy.value)

const aiEngine = computed(() => lastAi.value?.engine || '')
const aiModel = computed(() => lastAi.value?.model || '')
const aiLatency = computed(() => (lastAi.value?.latencyMs === null || lastAi.value?.latencyMs === undefined ? null : lastAi.value.latencyMs))
const aiFallback = computed(() => !!lastAi.value?.fallback)
const aiFallbackReason = computed(() => lastAi.value?.fallbackReason || '')
const aiUnsaved = computed(() => aiMeta.aiGenerated && isDirty.value)
const aiReadonlyHint = computed(() => (canEdit.value ? '' : '当前报告为只读状态，无法生成草稿。'))

function readStoredAi(studyId) {
  try {
    const raw = sessionStorage.getItem(AI_RESULT_PREFIX + studyId)
    if (!raw) return null
    const parsed = JSON.parse(raw)
    if (!parsed || typeof parsed !== 'object') return null
    return parsed
  } catch (err) {
    try { sessionStorage.removeItem(AI_RESULT_PREFIX + studyId) } catch (e) { /* 忽略存储异常 */ }
    return null
  }
}

function writeStoredAi(studyId, value) {
  try { sessionStorage.setItem(AI_RESULT_PREFIX + studyId, JSON.stringify(value)) } catch (err) { /* 忽略存储异常 */ }
}

function clearStoredAi(studyId) {
  if (!studyId) return
  try { sessionStorage.removeItem(AI_RESULT_PREFIX + studyId) } catch (err) { /* 忽略存储异常 */ }
}

function resetFormState() {
  form.findings = ''
  form.impression = ''
  form.recommendation = ''
  aiMeta.aiGenerated = false
  aiMeta.aiConfidence = null
  aiMeta.aiEvidence = []
  aiMeta.aiTemplateId = null
  baseline.value = ''
  baselineReady.value = false
  lastAi.value = null
}

function resetPageState() {
  loadSeq += 1
  templateSeq += 1
  loading.value = true
  refreshing.value = false
  loadError.value = null
  study.value = null
  patient.value = null
  report.value = null
  qcRecords.value = []
  versions.value = []
  priors.value = []
  comparison.value = null
  templates.value = []
  templatesLoading.value = false
  templateError.value = ''
  templatesModality.value = null
  selectedTemplateId.value = ''
  selectedPriorId.value = null
  contentError.value = ''
  saveError.value = ''
  submitError.value = ''
  qcError.value = ''
  aiError.value = ''
  compareError.value = ''
  reviewError.value = ''
  reviewComment.value = ''
  saving.value = false
  submitting.value = false
  submitChecking.value = false
  runningQc.value = false
  generating.value = false
  comparing.value = false
  reviewing.value = false
  reviewingDecision.value = null
  restoringNo.value = null
  versionsOpen.value = false
  versionsLoading.value = false
  versionsError.value = ''
  resetFormState()
}

function hydrate(data) {
  study.value = data?.study || null
  patient.value = data?.patient || null
  report.value = data?.report || null
  qcRecords.value = data?.qcRecords || []
  versions.value = data?.versions || []
  priors.value = data?.priors || []
  comparison.value = data?.comparison || null

  const r = report.value
  const studyId = study.value?.id
  if (r) {
    form.findings = r.findings || ''
    form.impression = r.impression || ''
    form.recommendation = r.recommendation || ''
    aiMeta.aiGenerated = !!r.aiGenerated
    aiMeta.aiConfidence = r.aiConfidence ?? null
    aiMeta.aiEvidence = normalizeEvidence(r.aiEvidence)
    aiMeta.aiTemplateId = r.aiTemplateId ?? null
    if (r.aiGenerated) {
      lastAi.value = readStoredAi(studyId)
    } else {
      lastAi.value = null
      clearStoredAi(studyId)
    }
  } else {
    resetFormState()
    clearStoredAi(studyId)
  }

  const priorIds = new Set(priors.value.map((p) => String(p.id)))
  if (selectedPriorId.value === null || !priorIds.has(String(selectedPriorId.value))) {
    if (comparison.value?.priorStudyId !== null && comparison.value?.priorStudyId !== undefined) {
      selectedPriorId.value = comparison.value.priorStudyId
    } else if (priors.value.length) {
      selectedPriorId.value = priors.value[0].id
    } else {
      selectedPriorId.value = null
    }
  }

  baseline.value = snapshot()
  baselineReady.value = true
}

async function loadTemplates(modality) {
  if (!modality) return
  const seq = ++templateSeq
  templatesLoading.value = true
  templateError.value = ''
  try {
    const res = await api.templates.list({ modality })
    if (seq !== templateSeq) return
    const rows = Array.isArray(res) ? res : (res && res.items) || []
    templates.value = rows.filter((t) => t.isActive !== false && t.isActive !== 0 && t.isActive !== '0')
    templatesModality.value = modality
    if (selectedTemplateId.value !== '' && !templates.value.some((t) => String(t.id) === String(selectedTemplateId.value))) {
      selectedTemplateId.value = ''
    }
    if (selectedTemplateId.value === '' && aiMeta.aiGenerated && aiMeta.aiTemplateId !== null && aiMeta.aiTemplateId !== undefined) {
      const matched = templates.value.find((t) => String(t.id) === String(aiMeta.aiTemplateId))
      if (matched) selectedTemplateId.value = String(matched.id)
    }
  } catch (err) {
    if (seq !== templateSeq) return
    templates.value = []
    templateError.value = err?.message || '模板加载失败，请重试。'
  } finally {
    if (seq === templateSeq) templatesLoading.value = false
  }
}

function reloadTemplates() {
  loadTemplates(study.value?.modality)
}

async function loadDetail(options = {}) {
  const silent = !!options.silent
  const seq = ++loadSeq
  if (!silent) {
    loading.value = true
    loadError.value = null
  }
  try {
    const data = await api.studies.detail(route.params.studyId)
    if (seq !== loadSeq) return false
    hydrate(data)
    if (study.value?.modality && templatesModality.value !== study.value.modality) {
      loadTemplates(study.value.modality)
    }
    return true
  } catch (err) {
    if (seq !== loadSeq) return false
    if (silent) {
      ui.error(err?.message || '刷新报告信息失败')
    } else {
      loadError.value = { status: err?.status || 0, message: err?.message || '报告信息加载失败，请稍后重试。' }
    }
    return false
  } finally {
    if (seq === loadSeq && !silent) loading.value = false
  }
}

async function handleRefresh() {
  if (isBusy.value) return
  if (isDirty.value) {
    const ok = await confirmDialog({
      title: '刷新最新数据？',
      message: '当前有尚未保存的修改，刷新最新数据后，这些修改将丢失。',
      details: ['若需保留当前内容，请先取消并点击「保存草稿」。'],
      confirmText: '刷新并放弃修改',
      cancelText: '继续编辑',
      tone: 'amber',
    })
    if (!ok) return
  }
  refreshing.value = true
  try {
    const ok = await loadDetail({ silent: true })
    if (ok) ui.success('已刷新最新数据')
  } finally {
    refreshing.value = false
  }
}

function onFieldInput() {
  if (contentError.value) contentError.value = ''
}

function validateContent() {
  if (!form.findings.trim() && !form.impression.trim()) {
    contentError.value = '影像所见与诊断意见至少填写一项。'
    nextTick(() => { findingsEl.value?.focus() })
    return false
  }
  contentError.value = ''
  return true
}

function templateIdValue() {
  if (selectedTemplateId.value === '' || selectedTemplateId.value === null || selectedTemplateId.value === undefined) return null
  const n = Number(selectedTemplateId.value)
  return Number.isFinite(n) ? n : selectedTemplateId.value
}

function buildPayload() {
  return {
    findings: form.findings.trim(),
    impression: form.impression.trim(),
    recommendation: form.recommendation.trim(),
    aiGenerated: !!aiMeta.aiGenerated,
    aiConfidence: aiMeta.aiGenerated ? aiMeta.aiConfidence ?? null : null,
    aiEvidence: aiMeta.aiGenerated && aiMeta.aiEvidence.length ? aiMeta.aiEvidence : null,
    aiTemplateId: aiMeta.aiGenerated ? aiMeta.aiTemplateId ?? null : null,
  }
}

function applyQcRecord(rec) {
  if (!rec) return
  qcRecords.value = [rec, ...qcRecords.value.filter((r) => r.id !== rec.id)]
  if (report.value) {
    report.value = {
      ...report.value,
      qcScore: rec.score,
      qcLevel: rec.level,
      qcSummary: rec.summary,
    }
  }
  if (study.value) {
    study.value = { ...study.value, qcScore: rec.score, qcLevel: rec.level }
  }
}

async function persistReport(options = {}) {
  if (isBusy.value || !canEdit.value || !study.value) return false
  if (!validateContent()) return false
  saving.value = true
  saveError.value = ''
  try {
    const payload = buildPayload()
    let saved = null
    if (report.value) {
      saved = await api.reports.update(report.value.id, payload)
    } else {
      saved = await api.reports.create({ studyId: study.value.id, ...payload })
    }
    if (!options.silent) {
      ui.success('已保存为 v' + (saved?.currentVersion ?? report.value?.currentVersion ?? 1))
    }
    const reloaded = await loadDetail({ silent: true })
    if (!reloaded && saved) {
      report.value = saved
      baseline.value = snapshot()
      baselineReady.value = true
    }
    return true
  } catch (err) {
    saveError.value = err?.message || '保存失败，请稍后重试。'
    ui.error(saveError.value)
    return false
  } finally {
    saving.value = false
  }
}

async function handleSave() {
  if (isBusy.value || !canEdit.value) return
  if (report.value && !isDirty.value) {
    ui.info('尚未修改，无需保存。')
    return
  }
  await persistReport()
}

async function handleRunQc() {
  if (isBusy.value || !report.value) return
  qcError.value = ''
  if (canEdit.value && isDirty.value) {
    const saved = await persistReport({ silent: true })
    if (!saved) return
  }
  runningQc.value = true
  try {
    const rec = await api.reports.qc(report.value.id)
    applyQcRecord(rec)
    const meta = qcMeta(rec?.level)
    if (rec?.level === 'FAIL') ui.error('质控未通过：' + fmtScore(rec.score) + ' 分 · ' + meta.label)
    else ui.success('质控完成：' + fmtScore(rec?.score) + ' 分 · ' + meta.label)
  } catch (err) {
    qcError.value = err?.message || '质控检查失败，请稍后重试。'
    ui.error(qcError.value)
  } finally {
    runningQc.value = false
  }
}

async function scrollToQc() {
  await nextTick()
  qcPanelRef.value?.scrollIntoView({ behavior: 'smooth', block: 'center' })
}

async function handleSubmit() {
  if (isBusy.value || !canEdit.value) return
  submitError.value = ''
  if (!validateContent()) return
  if (isDirty.value || !report.value) {
    const saved = await persistReport({ silent: true })
    if (!saved) return
  }

  submitChecking.value = true
  try {
    const rec = await api.reports.qc(report.value.id)
    applyQcRecord(rec)
    if (rec?.level === 'FAIL') {
      submitError.value = '质控未通过，报告尚未提交。请查看质控问题并修订后重试。'
      ui.error('质控未通过：' + fmtScore(rec.score) + ' 分，请修订后再提交。')
      await scrollToQc()
      return
    }

    const issues = rec?.issues || []
    const warn = rec?.level === 'WARN'
    const confirmed = await confirmDialog({
      title: '确认提交审核？',
      message: warn
        ? '质控得分 ' + fmtScore(rec.score) + ' 分，存在 ' + issues.length + ' 项需关注问题。提交后报告将进入待审核状态，暂不可编辑。'
        : '质控通过（' + fmtScore(rec.score) + ' 分）。提交后报告将进入待审核状态，暂不可编辑。',
      details: warn ? issues.slice(0, 3).map((issue) => issue.message) : [],
      confirmText: '提交审核',
      cancelText: '再检查一下',
      tone: warn ? 'amber' : 'primary',
    })
    if (!confirmed) return

    submitting.value = true
    await api.reports.submit(report.value.id)
    ui.success('报告已提交，等待审核')
    await loadDetail({ silent: true })
  } catch (err) {
    submitError.value = err?.message || '提交审核失败，请稍后重试。'
    if (err?.status === 422) await loadDetail({ silent: true })
    ui.error(submitError.value)
    await scrollToQc()
  } finally {
    submitChecking.value = false
    submitting.value = false
  }
}

async function handleAiGenerate() {
  if (isBusy.value || !canEdit.value) return
  aiError.value = ''
  const hasContent = [form.findings, form.impression, form.recommendation].some((v) => v.trim() !== '')
  if (hasContent) {
    const ok = await confirmDialog({
      title: '用 AI 草稿覆盖当前内容？',
      message: 'AI 将根据检查信息与所选模板重新生成「影像所见」「诊断意见」和「建议」，并覆盖当前输入框中尚未保存的内容。',
      details: ['生成结果不会自动保存，请核对后再点击「保存草稿」。'],
      confirmText: '继续生成',
      cancelText: '取消',
      tone: 'amber',
    })
    if (!ok) return
  }

  generating.value = true
  try {
    let currentReport = report.value
    if (!currentReport) {
      const created = await api.reports.create({ studyId: study.value.id, ...buildPayload() })
      report.value = created
      await loadDetail({ silent: true })
      currentReport = report.value || created
    }
    const res = await api.ai.generate({
      studyId: study.value.id,
      reportId: currentReport.id,
      templateId: templateIdValue(),
    })
    const chosenTemplateId = templateIdValue()
    form.findings = res?.findings || ''
    form.impression = res?.impression || ''
    form.recommendation = res?.recommendation || ''
    aiMeta.aiGenerated = true
    aiMeta.aiConfidence = res?.confidence ?? null
    aiMeta.aiEvidence = normalizeEvidence(res?.evidence)
    aiMeta.aiTemplateId = chosenTemplateId
    lastAi.value = {
      studyId: study.value.id,
      engine: res?.engine || '',
      model: res?.model || '',
      latencyMs: res?.latencyMs ?? null,
      fallback: !!res?.fallback,
      fallbackReason: res?.fallbackReason || '',
      at: Date.now(),
    }
    writeStoredAi(study.value.id, lastAi.value)
    contentError.value = ''
    saveError.value = ''
    submitError.value = ''
    if (chosenTemplateId !== null) {
      api.templates.use(chosenTemplateId).catch(() => {})
    }
    ui.success('AI 草稿已生成，请核对后保存')
  } catch (err) {
    aiError.value = err?.message || 'AI 生成失败，请稍后重试。'
    ui.error(aiError.value)
  } finally {
    generating.value = false
  }
}

async function handleCompare() {
  if (isBusy.value || selectedPriorId.value === null) return
  compareError.value = ''
  if (canEdit.value && (isDirty.value || !report.value)) {
    const hasReportText = !!(form.findings.trim() || form.impression.trim())
    const hasInputFindings = !!(study.value?.inputFindings || '').trim()
    if (!hasReportText && !hasInputFindings) {
      compareError.value = '当前检查缺少可对比的影像文本，请先书写报告或补充申请所见。'
      return
    }
    if (hasReportText) {
      const saved = await persistReport({ silent: true })
      if (!saved) return
    }
  }
  comparing.value = true
  try {
    const res = await api.comparisons.create({ studyId: study.value.id, priorStudyId: selectedPriorId.value })
    comparison.value = res
    ui.success('既往对比已生成')
  } catch (err) {
    compareError.value = err?.message || '既往对比生成失败，请稍后重试。'
    ui.error(compareError.value)
  } finally {
    comparing.value = false
  }
}

async function refreshVersions() {
  if (!report.value) return
  versionsLoading.value = true
  versionsError.value = ''
  try {
    const res = await api.reports.versions(report.value.id)
    versions.value = Array.isArray(res) ? res : (res && res.items) || []
  } catch (err) {
    versionsError.value = err?.message || '历史版本加载失败，请稍后重试。'
  } finally {
    versionsLoading.value = false
  }
}

async function openVersions() {
  if (!report.value) return
  versionsOpen.value = true
  await refreshVersions()
}

async function handleRestore(versionNo) {
  if (isBusy.value || !canEdit.value || !report.value || versionNo === null || versionNo === undefined) return
  const ok = await confirmDialog({
    title: '恢复到 v' + versionNo + '？',
    message: '将把 v' + versionNo + ' 的内容写回报告，并生成一个新的历史版本。当前未保存的修改将丢失。',
    details: ['恢复后仍可继续修订，或再次恢复其他历史版本。'],
    confirmText: '恢复此版本',
    cancelText: '取消',
    tone: 'amber',
  })
  if (!ok) return
  restoringNo.value = versionNo
  try {
    const restored = await api.reports.restore(report.value.id, versionNo)
    clearStoredAi(study.value.id)
    lastAi.value = null
    versionsOpen.value = false
    await loadDetail({ silent: true })
    ui.success('已恢复 v' + versionNo + ' 的内容，当前版本为 v' + (report.value?.currentVersion ?? restored?.currentVersion ?? ''))
  } catch (err) {
    versionsError.value = err?.message || '恢复历史版本失败，请稍后重试。'
    ui.error(versionsError.value)
  } finally {
    restoringNo.value = null
  }
}

async function handleReview(decision) {
  if (isBusy.value || !canReview.value || !report.value) return
  reviewError.value = ''
  const comment = reviewComment.value.trim()
  const isApprove = decision === 'APPROVE'
  if (!isApprove && comment.length < 2) {
    reviewError.value = '退回修改时请填写审核意见，至少 2 个字。'
    return
  }
  const ok = await confirmDialog({
    title: isApprove ? '确认审核通过？' : '确认退回修改？',
    message: isApprove
      ? '审核通过后，报告将归档为「已通过」并锁定，不再允许修改。'
      : '退回后，报告将回到书写医师的待办中，由医师修订后重新提交审核。',
    details: isApprove
      ? ['请确认已核对报告正文与质控结果。']
      : ['退回意见：' + comment],
    confirmText: isApprove ? '确认通过' : '确认退回',
    cancelText: '取消',
    tone: isApprove ? 'primary' : 'danger',
  })
  if (!ok) return

  reviewing.value = true
  reviewingDecision.value = decision
  try {
    await api.reports.review(report.value.id, { decision, comment })
    reviewComment.value = ''
    await loadDetail({ silent: true })
    ui.success(isApprove ? '审核通过，报告已归档' : '已退回修改，等待书写医师修订')
  } catch (err) {
    reviewError.value = err?.message || '审核操作失败，请稍后重试。'
    ui.error(reviewError.value)
  } finally {
    reviewing.value = false
    reviewingDecision.value = null
  }
}

function handleKeydown(event) {
  if ((event.ctrlKey || event.metaKey) && String(event.key).toLowerCase() === 's') {
    if (canEdit.value) {
      event.preventDefault()
      if (!isBusy.value) handleSave()
    }
  }
}

function onBeforeUnload(event) {
  if (isDirty.value) {
    event.preventDefault()
    event.returnValue = ''
  }
}

onMounted(() => {
  window.addEventListener('keydown', handleKeydown)
  window.addEventListener('beforeunload', onBeforeUnload)
})

onBeforeUnmount(() => {
  window.removeEventListener('keydown', handleKeydown)
  window.removeEventListener('beforeunload', onBeforeUnload)
  loadSeq += 1
  templateSeq += 1
})

watch(
  () => route.params.studyId,
  (studyId, previous) => {
    if (!studyId) return
    if (previous !== undefined && studyId !== previous) resetPageState()
    if (loading.value === false && previous === undefined) loading.value = true
    loadDetail()
  },
  { immediate: true },
)

onBeforeRouteLeave(async (to) => {
  if (to.name === 'login') return true
  if (isBusy.value) {
    ui.warning('当前操作正在处理中，请稍候再离开。')
    return false
  }
  if (!isDirty.value) return true
  return await confirmDialog({
    title: '离开报告工作台？',
    message: '当前有尚未保存的修改，离开后这些修改将丢失。',
    details: ['建议先保存草稿，再离开当前页面。'],
    confirmText: '放弃修改并离开',
    cancelText: '继续编辑',
    tone: 'danger',
  })
})
</script>

<template>
  <div class="page report-page">
    <div v-if="loading" class="report-loading" aria-busy="true" aria-live="polite" aria-label="正在加载报告工作台">
      <div class="rl-topline">
        <SkeletonBlock :width="104" :height="14" />
        <SkeletonBlock :width="160" :height="14" />
      </div>
      <div class="rl-hero">
        <div class="rl-hero-main">
          <SkeletonBlock :width="70" :height="11" />
          <SkeletonBlock :width="310" :height="36" />
          <SkeletonBlock :width="'82%'" :height="14" />
        </div>
        <div class="rl-hero-side">
          <div v-for="n in 3" :key="n">
            <SkeletonBlock :width="52" :height="11" />
            <SkeletonBlock :width="76" :height="22" />
          </div>
        </div>
      </div>
      <div class="report-grid">
        <div class="report-col">
          <div class="panel rl-panel">
            <div class="rl-row">
              <SkeletonBlock :width="44" :height="44" radius="50%" />
              <div class="rl-col">
                <SkeletonBlock :width="92" :height="18" />
                <SkeletonBlock :width="58" :height="11" />
              </div>
            </div>
            <div class="rl-lines">
              <SkeletonBlock v-for="n in 6" :key="n" :width="n % 2 ? '88%' : '65%'" :height="12" />
            </div>
            <div class="rl-divider" />
            <div class="rl-lines">
              <SkeletonBlock v-for="n in 5" :key="n" :width="n % 2 ? '92%' : '72%'" :height="12" />
            </div>
          </div>
        </div>
        <div class="report-col">
          <div class="panel rl-panel rl-editor">
            <div class="rl-row">
              <SkeletonBlock :width="34" :height="34" />
              <div class="rl-col">
                <SkeletonBlock :width="118" :height="20" />
                <SkeletonBlock :width="210" :height="11" />
              </div>
            </div>
            <div class="rl-lines">
              <SkeletonBlock :width="84" :height="18" />
              <SkeletonBlock :width="'100%'" :height="206" />
              <SkeletonBlock :width="96" :height="18" />
              <SkeletonBlock :width="'100%'" :height="126" />
              <SkeletonBlock :width="70" :height="18" />
              <SkeletonBlock :width="'100%'" :height="78" />
            </div>
          </div>
        </div>
        <div class="report-col report-col-side">
          <div class="panel rl-panel">
            <SkeletonBlock :width="86" :height="18" />
            <SkeletonBlock :width="'100%'" :height="36" />
            <SkeletonBlock :width="'100%'" :height="36" />
            <SkeletonBlock :width="'100%'" :height="26" />
          </div>
          <div class="panel rl-panel">
            <SkeletonBlock :width="80" :height="18" />
            <div class="rl-row">
              <SkeletonBlock :width="82" :height="82" radius="50%" />
              <div class="rl-col">
                <SkeletonBlock :width="88" :height="16" />
                <SkeletonBlock :width="140" :height="11" />
                <SkeletonBlock :width="126" :height="11" />
              </div>
            </div>
            <SkeletonBlock :width="'100%'" :height="42" />
          </div>
          <div class="panel rl-panel">
            <SkeletonBlock :width="86" :height="18" />
            <SkeletonBlock :width="'100%'" :height="56" />
            <SkeletonBlock :width="'100%'" :height="30" />
          </div>
        </div>
      </div>
    </div>

    <div v-else-if="loadError" class="report-error-wrap">
      <div v-if="loadError.status === 404" class="panel report-error-card">
        <EmptyState
          :icon="FileQuestion"
          title="未找到该检查"
          :description="loadError.message || '该检查可能已被删除，或检查编号不存在。'"
        >
          <router-link to="/studies" class="btn btn-primary">返回检查列表</router-link>
          <button type="button" class="btn" @click="loadDetail()"><RefreshCw :size="15" aria-hidden="true" />重新加载</button>
        </EmptyState>
      </div>
      <div v-else class="panel report-error-card">
        <span class="re-mark" aria-hidden="true"><CloudOff :size="26" /></span>
        <h1>报告信息加载失败</h1>
        <p class="re-message">{{ loadError.message }}</p>
        <div class="re-actions">
          <button type="button" class="btn btn-primary" @click="loadDetail()"><RefreshCw :size="15" aria-hidden="true" />重新加载</button>
          <router-link to="/studies" class="btn">返回检查列表</router-link>
        </div>
        <p class="re-hint">若为权限或登录状态问题，请重新登录后再试。</p>
      </div>
    </div>

    <template v-else-if="study">
      <div class="report-topline">
        <router-link :to="{ name: 'studies' }" class="report-back">
          <ArrowLeft :size="15" aria-hidden="true" />返回检查列表
        </router-link>
        <div class="rt-right">
          <span v-if="report" class="rt-updated">最近保存 <span class="mono">{{ formatDateTime(report.updatedAt) }}</span></span>
          <button type="button" class="btn btn-quiet btn-sm" :disabled="isBusy" @click="handleRefresh">
            <RefreshCw :size="14" :class="{ spin: refreshing }" aria-hidden="true" />刷新
          </button>
        </div>
      </div>

      <header class="report-hero">
        <div class="rh-main">
          <p class="rh-overline">报告工作台</p>
          <div class="rh-title-row">
            <h1 class="rh-title">
              <span class="rh-mode">{{ modeTitle }}</span>
              <span class="rh-slash" aria-hidden="true">/</span>
              <span class="rh-name">{{ patientName }}</span>
            </h1>
            <span v-if="study.urgent" class="urgent-chip">加急</span>
            <StatusPill :status="report ? report.status : study.status" :type="report ? 'report' : 'study'" />
            <span v-if="report && report.aiGenerated" class="rh-ai"><Sparkles :size="12" aria-hidden="true" />AI 辅助</span>
          </div>
          <div class="rh-meta">
            <span class="rh-meta-strong">{{ patientSummary }}</span>
            <span class="rh-dot" aria-hidden="true">·</span>
            <span class="mono">{{ study.accessionNo }}</span>
            <span class="rh-dot" aria-hidden="true">·</span>
            <span>{{ study.modality }} · {{ study.bodyPart }} · {{ study.examItem }}</span>
            <span class="rh-dot" aria-hidden="true">·</span>
            <span>{{ formatDateTime(study.examDate) }}</span>
          </div>
        </div>
        <dl class="rh-record" aria-label="报告摘要">
          <div>
            <dt>书写医师</dt>
            <dd>{{ doctorName }}</dd>
          </div>
          <div>
            <dt>当前版本</dt>
            <dd class="num">{{ report ? 'v' + report.currentVersion : '—' }}</dd>
          </div>
          <div>
            <dt>最新质控</dt>
            <dd class="num">{{ latestQc ? fmtScore(latestQc.score) : '—' }}<small v-if="latestQc"> 分</small></dd>
          </div>
        </dl>
      </header>

      <div v-if="report && report.status === 'REJECTED'" class="alert alert-amber report-notice" role="status">
        <AlertTriangle :size="17" aria-hidden="true" />
        <div class="notice-body">
          <strong>报告已退回修改</strong>
          <p>退回意见：{{ report.reviewComment || '审核医师未填写退回意见。' }}</p>
          <span class="notice-meta">{{ report.reviewerName || '审核医师' }} · {{ formatDateTime(report.reviewedAt) }}</span>
        </div>
      </div>
      <div v-else-if="report && report.status === 'SUBMITTED'" class="alert alert-pine report-notice" role="status">
        <Clock3 :size="17" aria-hidden="true" />
        <div class="notice-body">
          <strong>报告已提交，等待审核</strong>
          <p>{{ auth.canReview ? '请核对报告正文与质控结果，在下方填写审核意见并给出审核结论。' : '审核期间报告内容已锁定，请等待审核结果。' }}</p>
          <span v-if="report.submittedAt" class="notice-meta">提交时间 {{ formatDateTime(report.submittedAt) }}</span>
        </div>
      </div>
      <div v-else-if="report && report.status === 'APPROVED'" class="alert alert-ok report-notice" role="status">
        <BadgeCheck :size="17" aria-hidden="true" />
        <div class="notice-body">
          <strong>报告已审核通过</strong>
          <p>审核医师 {{ report.reviewerName || '—' }} · {{ formatDateTime(report.reviewedAt) }}<template v-if="report.reviewComment"> · 审核意见：{{ report.reviewComment }}</template></p>
        </div>
      </div>
      <div v-else-if="!report && auth.role === 'REVIEWER'" class="alert alert-amber report-notice" role="status">
        <Info :size="17" aria-hidden="true" />
        <div class="notice-body">
          <strong>该检查尚未创建报告</strong>
          <p>书写医师创建并提交报告后，方可在审核中心进行处理。</p>
        </div>
      </div>

      <section v-if="canReview" class="panel review-panel" aria-labelledby="review-title">
        <header class="review-head">
          <div class="review-heading">
            <span class="review-seal" aria-hidden="true"><Gavel :size="18" /></span>
            <div>
              <h2 id="review-title">审核结论</h2>
              <p>审核通过后报告将归档并锁定；退回时请写明具体问题与修改建议。</p>
            </div>
          </div>
          <div v-if="latestQc" class="review-qc">
            <span class="review-qc-label">最新质控</span>
            <span class="review-qc-value">{{ fmtScore(latestQc.score) }}<small> 分</small></span>
            <span class="review-qc-state">{{ qcMeta(latestQc.level).label }}</span>
          </div>
        </header>
        <div class="review-body">
          <div class="review-field">
            <div class="rf-head">
              <label for="review-comment" class="rf-label review-label">审核意见</label>
              <span class="rf-hint">退回修改时必填，至少 2 个字</span>
              <span class="rf-count">{{ reviewComment.length }} / 500</span>
            </div>
            <textarea
              id="review-comment"
              v-model="reviewComment"
              class="textarea review-textarea"
              rows="3"
              maxlength="500"
              placeholder="审核通过可留空；退回修改请写明需修订的具体内容。"
              :disabled="reviewing"
              :aria-invalid="!!reviewError"
              @input="reviewError = ''"
            />
            <p v-if="reviewError" class="review-error" role="alert"><AlertCircle :size="14" aria-hidden="true" />{{ reviewError }}</p>
          </div>
          <div class="review-actions">
            <p class="review-note"><ShieldCheck :size="14" aria-hidden="true" />审核决定将记录至审计日志，提交后不可撤回。</p>
            <div class="review-btns">
              <button type="button" class="btn btn-danger-outline" :disabled="isBusy" @click="handleReview('REJECT')">
                <Loader2 v-if="reviewing && reviewingDecision === 'REJECT'" :size="15" class="spin" aria-hidden="true" />
                <RotateCcw v-else :size="15" aria-hidden="true" />
                {{ reviewing && reviewingDecision === 'REJECT' ? '退回中…' : '退回修改' }}
              </button>
              <button type="button" class="btn btn-primary" :disabled="isBusy" @click="handleReview('APPROVE')">
                <Loader2 v-if="reviewing && reviewingDecision === 'APPROVE'" :size="15" class="spin" aria-hidden="true" />
                <BadgeCheck v-else :size="16" aria-hidden="true" />
                {{ reviewing && reviewingDecision === 'APPROVE' ? '处理中…' : '审核通过' }}
              </button>
            </div>
          </div>
        </div>
      </section>

      <div class="report-grid">
        <aside class="report-col report-col-info" aria-label="患者与检查信息">
          <ReportInfoColumn
            :patient="patient || {}"
            :study="study"
            :versions-count="versions.length"
            @open-versions="openVersions"
          />
        </aside>

        <section class="report-col report-col-main" aria-label="报告正文">
          <article class="panel editor-panel" aria-labelledby="editor-title">
            <header class="editor-head">
              <div class="editor-heading">
                <span class="editor-icon" aria-hidden="true"><FileText :size="18" /></span>
                <div>
                  <div class="editor-title-line">
                    <h2 id="editor-title" class="editor-title">诊断报告</h2>
                    <span v-if="report" class="version-chip">v{{ report.currentVersion }}</span>
                    <span class="sync-chip" :class="isDirty ? 'is-dirty' : report ? 'is-synced' : 'is-empty'">
                      <i aria-hidden="true" />{{ syncLabel }}
                    </span>
                  </div>
                  <p class="editor-sub">{{ editorSub }}</p>
                </div>
              </div>
            </header>

            <div class="editor-toolbar" role="toolbar" aria-label="报告编辑操作">
              <div class="et-left">
                <button type="button" class="btn btn-primary btn-sm" :disabled="saveDisabled" @click="handleSave">
                  <Loader2 v-if="saving" :size="15" class="spin" aria-hidden="true" />
                  <Save v-else :size="15" aria-hidden="true" />
                  {{ saving ? '保存中…' : '保存草稿' }}
                </button>
                <button type="button" class="btn btn-soft btn-sm" :disabled="submitDisabled" @click="handleSubmit">
                  <Loader2 v-if="submitChecking || submitting" :size="15" class="spin" aria-hidden="true" />
                  <Send v-else :size="15" aria-hidden="true" />
                  {{ submitting ? '提交中…' : submitChecking ? '质控检查中…' : '提交审核' }}
                </button>
              </div>
              <span class="et-hint">每次保存生成新版本 · Ctrl / ⌘ + S 保存</span>
            </div>

            <div class="editor-body">
              <div v-if="!canEdit" class="readonly-strip">
                <LockKeyhole :size="14" aria-hidden="true" />
                <span>{{ readonlyNotice }}</span>
              </div>

              <p class="editor-guide">
                <Info :size="14" aria-hidden="true" />
                <span><strong>书写提示</strong>影像所见应描述主要征象与必要阴性所见；诊断意见给出明确结论；建议可按需填写。提交前系统会自动质控。</span>
              </p>

              <div v-if="saveError || submitError" class="editor-alerts">
                <p v-if="saveError" class="alert alert-danger editor-alert" role="alert">
                  <AlertCircle :size="15" aria-hidden="true" />
                  <span><strong>保存失败：</strong>{{ saveError }}</span>
                </p>
                <p v-if="submitError" class="alert alert-danger editor-alert" role="alert">
                  <AlertCircle :size="15" aria-hidden="true" />
                  <span><strong>提交未完成：</strong>{{ submitError }}</span>
                </p>
              </div>

              <div class="report-field">
                <div class="rf-head">
                  <label for="report-findings" class="rf-label">影像所见</label>
                  <span class="rf-hint">描述检查部位、影像表现及主要阴性所见</span>
                  <span class="rf-count">{{ form.findings.length }} 字</span>
                </div>
                <textarea
                  id="report-findings"
                  ref="findingsEl"
                  v-model="form.findings"
                  class="textarea report-textarea findings-area"
                  :class="{ 'is-invalid': !!contentError }"
                  :readonly="!canEdit"
                  rows="9"
                  placeholder="请描述检查部位、影像表现及主要阴性所见…"
                  :aria-invalid="!!contentError && !form.findings.trim() && !form.impression.trim()"
                  @input="onFieldInput"
                />
              </div>

              <div class="report-field">
                <div class="rf-head">
                  <label for="report-impression" class="rf-label">诊断意见</label>
                  <span class="rf-hint">给出明确的影像诊断或倾向性意见</span>
                  <span class="rf-count">{{ form.impression.length }} 字</span>
                </div>
                <textarea
                  id="report-impression"
                  v-model="form.impression"
                  class="textarea report-textarea impression-area"
                  :class="{ 'is-invalid': !!contentError }"
                  :readonly="!canEdit"
                  rows="5"
                  placeholder="请填写影像诊断意见…"
                  :aria-invalid="!!contentError && !form.findings.trim() && !form.impression.trim()"
                  @input="onFieldInput"
                />
              </div>

              <div class="report-field">
                <div class="rf-head">
                  <label for="report-recommendation" class="rf-label">建议</label>
                  <span class="rf-hint">可留空；可填写随访、复查或进一步检查建议</span>
                  <span class="rf-count">{{ form.recommendation.length }} 字</span>
                </div>
                <textarea
                  id="report-recommendation"
                  v-model="form.recommendation"
                  class="textarea report-textarea recommendation-area"
                  :readonly="!canEdit"
                  rows="3"
                  placeholder="可留空；如有需要，请填写复查或进一步检查建议…"
                  @input="onFieldInput"
                />
              </div>

              <p v-if="contentError" class="alert alert-danger field-alert" role="alert">
                <AlertCircle :size="15" aria-hidden="true" />{{ contentError }}
              </p>

              <p class="editor-footnote">
                <ShieldCheck :size="13" aria-hidden="true" />
                <span>保存草稿不会提交审核。提交审核前系统会自动再次质控，质控未通过将不予提交。</span>
              </p>
            </div>
          </article>
        </section>

        <aside class="report-col report-col-side" aria-label="AI 辅助、质控与既往对比">
          <ReportAiPanel
            :can-generate="canEdit"
            :disabled="isBusy"
            :generating="generating"
            :error="aiError"
            :confidence="aiMeta.aiConfidence"
            :evidence="aiMeta.aiEvidence"
            :engine="aiEngine"
            :model="aiModel"
            :latency-ms="aiLatency"
            :fallback="aiFallback"
            :fallback-reason="aiFallbackReason"
            :unsaved="aiUnsaved"
            :templates="templates"
            :templates-loading="templatesLoading"
            :template-error="templateError"
            :template-id="selectedTemplateId"
            :readonly-hint="aiReadonlyHint"
            @generate="handleAiGenerate"
            @update:templateId="selectedTemplateId = $event"
            @reload-templates="reloadTemplates"
          />

          <div ref="qcPanelRef">
            <ReportQcPanel
              :record="latestQc"
              :can-run="!!report"
              :disabled="isBusy"
              :running="qcRunningForView"
              :error="qcError"
              :empty-hint="report ? '报告已保存，可执行质控体检；提交审核前系统会自动再次质控。' : '完成报告并保存后，可执行质控体检。'"
              @run="handleRunQc"
            />
          </div>

          <ReportComparisonPanel
            :priors="priors"
            :comparison="comparison"
            :loading="comparing"
            :error="compareError"
            :selected-prior-id="selectedPriorId"
            @update:selectedPriorId="selectedPriorId = $event"
            @generate="handleCompare"
          />
        </aside>
      </div>

      <ReportVersionDrawer
        :open="versionsOpen"
        :versions="versions"
        :current-version="report ? report.currentVersion : null"
        :can-restore="canEdit"
        :restoring-no="restoringNo"
        :loading="versionsLoading"
        :error="versionsError"
        @close="versionsOpen = false"
        @restore="handleRestore"
        @refresh="refreshVersions"
      />
    </template>
  </div>
</template>


<style scoped>
.report-page { gap: 14px; }

/* ---------- 顶部 ---------- */
.report-topline { display: flex; align-items: center; justify-content: space-between; gap: 12px; min-height: 28px; }
.report-back { display: inline-flex; align-items: center; gap: 5px; padding: 2px 0; font-size: 12.5px; color: var(--ink-2); }
.report-back:hover { color: var(--pine-deep); }
.report-back svg { transition: transform 0.15s ease; }
.report-back:hover svg { transform: translateX(-2px); }
.rt-right { display: flex; align-items: center; gap: 12px; }
.rt-updated { font-size: 11.5px; color: var(--muted); }
.rt-updated .mono { color: var(--ink-2); margin-left: 3px; }

.report-hero { position: relative; display: flex; align-items: flex-end; justify-content: space-between; gap: 24px; padding: 2px 0 19px; border-bottom: 1px solid var(--line-strong); }
.report-hero::after { content: ""; position: absolute; left: 0; bottom: -1px; width: 46px; height: 2px; background: var(--pine); }
.rh-main { flex: 1; min-width: 0; }
.rh-overline { display: flex; align-items: center; gap: 8px; font-size: 11px; font-weight: 600; letter-spacing: 0.2em; color: var(--pine); }
.rh-overline::before { content: ""; width: 14px; height: 1px; background: var(--pine); }
.rh-title-row { display: flex; align-items: center; flex-wrap: wrap; gap: 7px 10px; margin-top: 6px; }
.rh-title { display: flex; align-items: baseline; flex-wrap: wrap; gap: 8px; font-size: 31px; line-height: 1.24; letter-spacing: 0.025em; }
.rh-slash { color: var(--line-strong); font-weight: 300; font-size: 26px; }
.rh-name { color: var(--ink); }
.rh-ai { display: inline-flex; align-items: center; gap: 4px; padding: 2px 7px; border: 1px solid #BFD4CB; border-radius: 2px; background: var(--pine-soft); color: var(--pine-deep); font-size: 11px; line-height: 1.5; }
.rh-meta { display: flex; flex-wrap: wrap; align-items: center; gap: 4px 8px; margin-top: 9px; font-size: 12.5px; color: var(--ink-2); line-height: 1.6; }
.rh-meta-strong { color: var(--ink); font-weight: 500; }
.rh-dot { color: var(--line-strong); }
.rh-record { display: flex; flex-shrink: 0; border-left: 1px solid var(--line); }
.rh-record > div { min-width: 66px; padding-left: 18px; }
.rh-record > div + div { margin-left: 18px; border-left: 1px solid var(--line); }
.rh-record dt { font-size: 10.5px; color: var(--muted); letter-spacing: 0.08em; line-height: 1.4; white-space: nowrap; }
.rh-record dd { margin-top: 3px; font-size: 12.5px; color: var(--ink); line-height: 1.4; white-space: nowrap; }
.rh-record dd.num { font-family: var(--serif); font-size: 21px; line-height: 1.15; letter-spacing: -0.01em; color: var(--pine-deep); }
.rh-record dd small { font-family: var(--sans); font-size: 10.5px; color: var(--muted); letter-spacing: 0; }

/* ---------- 状态通知 ---------- */
.report-notice { align-items: flex-start; padding: 12px 15px; }
.report-notice > svg { margin-top: 1px; }
.notice-body { flex: 1; min-width: 0; }
.notice-body strong { display: block; margin-bottom: 2px; font-size: 13px; letter-spacing: 0.01em; }
.notice-body p { font-size: 12.5px; line-height: 1.7; overflow-wrap: anywhere; }
.notice-meta { display: block; margin-top: 3px; font-size: 11px; opacity: 0.78; }

/* ---------- 审核区 ---------- */
.review-panel { border-top: 2px solid var(--pine); }
.review-head { display: flex; align-items: center; justify-content: space-between; gap: 18px; padding: 14px 20px 13px; border-bottom: 1px solid var(--line); background: var(--surface-2); }
.review-heading { display: flex; align-items: flex-start; gap: 10px; min-width: 0; }
.review-seal { display: grid; place-items: center; width: 36px; height: 36px; flex-shrink: 0; border: 1px solid #BFD4CB; border-radius: 50%; background: var(--pine-soft); color: var(--pine-deep); }
.review-heading h2 { font-size: 19px; letter-spacing: 0.04em; }
.review-heading p { margin-top: 2px; font-size: 12px; line-height: 1.6; color: var(--muted); }
.review-qc { display: flex; flex-wrap: wrap; align-items: baseline; justify-content: flex-end; gap: 3px 8px; flex-shrink: 0; max-width: 230px; padding-left: 18px; border-left: 1px solid var(--line); }
.review-qc-label { font-size: 11px; letter-spacing: 0.05em; color: var(--muted); }
.review-qc-value { font-family: var(--serif); font-size: 22px; line-height: 1; color: var(--pine-deep); }
.review-qc-value small { font-family: var(--sans); font-size: 11px; color: var(--muted); }
.review-qc-state { font-size: 11px; color: var(--ink-2); }
.review-body { padding: 13px 20px 16px; }
.review-field { display: flex; flex-direction: column; gap: 6px; }
.review-textarea { width: 100%; min-height: 86px; padding: 10px 12px; background: var(--surface); font-size: 13.5px; line-height: 1.75; resize: vertical; }
.review-error { display: flex; align-items: center; gap: 5px; margin-top: 1px; font-size: 12px; color: var(--danger); }
.review-error svg { flex-shrink: 0; }
.review-actions { display: flex; align-items: center; justify-content: space-between; gap: 16px; flex-wrap: wrap; margin-top: 12px; }
.review-note { display: flex; align-items: flex-start; gap: 6px; font-size: 11.5px; line-height: 1.6; color: var(--muted); }
.review-note svg { flex-shrink: 0; margin-top: 2px; color: var(--muted); }
.review-btns { display: flex; align-items: center; gap: 8px; flex-shrink: 0; }

/* ---------- 三栏主体 ---------- */
.report-grid { display: grid; grid-template-columns: 252px minmax(0, 1fr) 318px; align-items: start; gap: 14px; }
.report-col { display: flex; flex-direction: column; gap: 14px; min-width: 0; }
.report-col > * { min-width: 0; }

/* ---------- 编辑区 ---------- */
.editor-head { display: flex; align-items: flex-start; justify-content: space-between; gap: 16px; padding: 15px 20px 12px; }
.editor-heading { display: flex; align-items: flex-start; gap: 10px; min-width: 0; }
.editor-icon { display: grid; place-items: center; width: 34px; height: 34px; flex-shrink: 0; border: 1px solid var(--line); border-radius: 3px; background: var(--surface-2); color: var(--pine); }
.editor-title-line { display: flex; align-items: center; flex-wrap: wrap; gap: 7px 8px; }
.editor-title { font-size: 21px; letter-spacing: 0.03em; }
.version-chip { padding: 1px 6px; border: 1px solid var(--line); border-radius: 2px; background: var(--surface-2); color: var(--ink-2); font-family: var(--mono); font-size: 11px; line-height: 1.6; }
.sync-chip { display: inline-flex; align-items: center; gap: 5px; font-size: 11.5px; color: var(--muted); white-space: nowrap; }
.sync-chip i { display: block; width: 5px; height: 5px; border-radius: 50%; background: currentColor; }
.sync-chip.is-dirty { color: var(--amber); }
.sync-chip.is-synced { color: var(--ok); }
.sync-chip.is-empty { color: var(--muted); }
.editor-sub { margin-top: 3px; font-size: 11.5px; line-height: 1.55; color: var(--muted); }

.editor-toolbar { position: sticky; top: 58px; z-index: 20; display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 8px 20px; border-top: 1px solid var(--line); border-bottom: 1px solid var(--line); background: var(--surface); }
.et-left { display: flex; align-items: center; gap: 7px; flex-wrap: wrap; }
.et-hint { font-size: 11px; line-height: 1.45; color: var(--muted); white-space: nowrap; }

.editor-body { display: flex; flex-direction: column; gap: 13px; padding: 13px 20px 18px; }
.readonly-strip { display: flex; align-items: flex-start; gap: 7px; padding: 8px 11px; border: 1px solid var(--line); border-left: 2px solid var(--line-strong); border-radius: 2px; background: var(--surface-2); font-size: 12px; line-height: 1.65; color: var(--ink-2); }
.readonly-strip svg { flex-shrink: 0; margin-top: 2px; color: var(--ink-2); }
.editor-guide { display: flex; align-items: flex-start; gap: 7px; font-size: 12px; line-height: 1.7; color: var(--ink-2); }
.editor-guide svg { flex-shrink: 0; margin-top: 3px; color: var(--pine); }
.editor-guide strong { margin-right: 6px; color: var(--ink); font-weight: 600; }
.editor-alerts { display: flex; flex-direction: column; gap: 8px; }
.editor-alert { margin: 0; }
.report-field { display: flex; flex-direction: column; gap: 6px; }
.rf-head { display: flex; align-items: baseline; flex-wrap: wrap; gap: 4px 8px; }
.rf-label { display: inline-flex; align-items: center; font-family: var(--serif); font-size: 16px; font-weight: 600; letter-spacing: 0.03em; color: var(--ink); }
.rf-label::before { content: ""; display: inline-block; width: 3px; height: 13px; margin-right: 7px; border-radius: 1px; background: var(--pine); }
.rf-hint { font-size: 11.5px; line-height: 1.5; color: var(--muted); }
.rf-count { margin-left: auto; font-size: 11px; color: var(--muted); font-variant-numeric: tabular-nums; white-space: nowrap; }
.report-textarea { display: block; width: 100%; padding: 12px 15px; border-color: var(--line); border-radius: 3px; background: var(--surface); color: var(--ink); font-family: var(--serif); font-size: 15.5px; line-height: 1.95; letter-spacing: 0.015em; resize: vertical; }
.report-textarea:hover { border-color: #A9A28E; }
.report-textarea:focus { border-color: var(--pine); background: #FFFEFB; box-shadow: 0 0 0 3px rgba(12, 92, 80, 0.08); outline: none; }
.report-textarea:focus-visible { outline: 2px solid var(--pine); outline-offset: 1px; }
.report-textarea[readonly] { background: var(--paper-2); color: var(--ink-2); border-color: var(--line); box-shadow: none; cursor: default; resize: none; }
.report-textarea.is-invalid { border-color: var(--danger); background: #FCF8F5; }
.report-textarea.is-invalid:focus { box-shadow: 0 0 0 3px rgba(163, 58, 43, 0.08); }
.findings-area { min-height: 236px; }
.impression-area { min-height: 134px; }
.recommendation-area { min-height: 86px; }
.field-alert { margin-top: 0; }
.editor-footnote { display: flex; align-items: flex-start; gap: 6px; margin-top: 2px; padding-top: 11px; border-top: 1px dashed var(--line); font-size: 11.5px; line-height: 1.65; color: var(--muted); }
.editor-footnote svg { flex-shrink: 0; margin-top: 2px; color: var(--pine); }

/* ---------- 加载骨架 ---------- */
.report-loading { display: flex; flex-direction: column; gap: 16px; }
.rl-topline { display: flex; align-items: center; justify-content: space-between; gap: 12px; }
.rl-hero { display: flex; align-items: flex-end; justify-content: space-between; gap: 24px; padding: 4px 0 20px; border-bottom: 1px solid var(--line); }
.rl-hero-main { display: flex; flex: 1; flex-direction: column; gap: 10px; }
.rl-hero-side { display: flex; gap: 30px; }
.rl-hero-side > div { display: flex; flex-direction: column; gap: 6px; }
.rl-panel { display: flex; flex-direction: column; gap: 12px; padding: 18px; }
.rl-row { display: flex; align-items: center; gap: 12px; }
.rl-col { display: flex; flex: 1; flex-direction: column; gap: 8px; min-width: 0; }
.rl-lines { display: flex; flex-direction: column; gap: 9px; }
.rl-divider { height: 1px; background: var(--line); margin: 2px 0; }
.rl-editor { min-height: 500px; }

/* ---------- 加载失败 ---------- */
.report-error-wrap { display: flex; justify-content: center; padding: 48px 0 24px; }
.report-error-card { display: flex; flex-direction: column; align-items: center; width: 100%; max-width: 620px; padding: 36px 30px; gap: 8px; text-align: center; }
.report-error-card h1 { font-size: 22px; }
.re-mark { display: grid; place-items: center; width: 56px; height: 56px; margin-bottom: 6px; border: 1px solid #DFCBAE; border-radius: 50%; background: var(--amber-soft); color: var(--amber); }
.re-message { max-width: 460px; font-size: 13px; line-height: 1.7; color: var(--ink-2); overflow-wrap: anywhere; }
.re-actions { display: flex; flex-wrap: wrap; justify-content: center; gap: 8px; margin-top: 8px; }
.re-hint { margin-top: 8px; font-size: 11.5px; color: var(--muted); }

/* ---------- 响应式 ---------- */
@media (max-width: 1380px) {
  .report-grid { grid-template-columns: 236px minmax(0, 1fr); }
  .report-col-side { grid-column: 1 / -1; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); align-items: start; }
}
@media (max-width: 1120px) {
  .report-hero { flex-direction: column; align-items: stretch; gap: 13px; }
  .rh-record { padding-top: 12px; border-top: 1px solid var(--line); border-left: 0; }
  .rh-record > div { flex: 1; min-width: 0; padding-left: 0; }
  .rh-record > div + div { margin-left: 0; padding-left: 16px; border-left: 1px solid var(--line); }
  .report-grid { grid-template-columns: minmax(0, 1fr); }
  .report-col-side { grid-column: auto; grid-template-columns: minmax(0, 1fr); }
  .review-head { flex-wrap: wrap; }
  .review-qc { max-width: none; justify-content: flex-start; padding-left: 0; border-left: 0; }
}
@media (max-width: 760px) {
  .report-page { gap: 12px; }
  .report-topline { flex-wrap: wrap; }
  .rt-updated { font-size: 11px; }
  .rh-title { font-size: 25px; }
  .rh-overline { font-size: 10.5px; }
  .rh-meta { font-size: 12px; }
  .rh-record { flex-wrap: wrap; }
  .rh-record > div { flex: 0 1 auto; min-width: 100px; }
  .report-notice { padding: 10px 12px; }
  .review-head { padding: 12px 14px 11px; gap: 10px; }
  .review-body { padding: 12px 14px 14px; }
  .review-actions { flex-direction: column; align-items: stretch; gap: 10px; }
  .review-btns { justify-content: flex-end; }
  .editor-head { padding: 13px 14px 11px; }
  .editor-toolbar { flex-wrap: wrap; gap: 6px; padding: 8px 14px; }
  .et-hint { display: none; }
  .editor-body { gap: 12px; padding: 12px 14px 16px; }
  .report-textarea { padding: 10px 12px; font-size: 15px; line-height: 1.9; }
  .findings-area { min-height: 210px; }
  .rl-hero { flex-direction: column; align-items: stretch; gap: 14px; }
  .rl-hero-side { gap: 18px; }
  .rl-panel { padding: 14px; }
  .report-error-wrap { padding: 24px 0 12px; }
  .report-error-card { padding: 26px 18px; }
}
@media (max-width: 520px) {
  .rh-title { gap: 5px; font-size: 23px; }
  .rh-slash { font-size: 20px; }
  .rh-title-row { gap: 5px 7px; }
  .rh-record > div { min-width: 0; }
  .rh-record dd.num { font-size: 18px; }
  .et-left { width: 100%; }
  .et-left .btn { flex: 1; }
  .review-btns { width: 100%; }
  .review-btns .btn { flex: 1; }
}
</style>
