export const ROLE_LABELS = {
  ADMIN: '系统管理员',
  REVIEWER: '审核医师',
  DOCTOR: '书写医师',
}

export const ROLE_OPTIONS = [
  { value: 'DOCTOR', label: '书写医师', desc: '负责影像报告书写与提交审核' },
  { value: 'REVIEWER', label: '审核医师', desc: '负责审核报告、通过或退回修改' },
  { value: 'ADMIN', label: '系统管理员', desc: '管理用户、模板与审计日志' },
]

export const MODALITIES = ['CT', 'MR', 'DR', 'US']

export const BODY_PARTS = ['胸部', '头颅', '腹部', '腰椎', '盆腔', '甲状腺', '乳腺', '膝关节', '颈部血管']

export const GENDERS = ['男', '女']

export const STUDY_STATUS = {
  WAITING: { label: '待书写', tone: 'neutral' },
  DRAFT: { label: '书写中', tone: 'amber' },
  SUBMITTED: { label: '待审核', tone: 'pine' },
  APPROVED: { label: '已通过', tone: 'ok' },
  REJECTED: { label: '已退回', tone: 'danger' },
}

export const REPORT_STATUS = {
  DRAFT: { label: '草稿', tone: 'amber' },
  SUBMITTED: { label: '待审核', tone: 'pine' },
  APPROVED: { label: '已通过', tone: 'ok' },
  REJECTED: { label: '已退回', tone: 'danger' },
}

export const QC_LEVELS = {
  PASS: { label: '通过', tone: 'ok' },
  WARN: { label: '需关注', tone: 'amber' },
  FAIL: { label: '不通过', tone: 'danger' },
}

export const SEVERITY = {
  HIGH: { label: '重要', tone: 'danger' },
  MEDIUM: { label: '提醒', tone: 'amber' },
  LOW: { label: '提示', tone: 'neutral' },
}

export const TREND_LABELS = {
  NEW: '新增',
  PROGRESS: '进展',
  IMPROVE: '好转',
  STABLE: '相仿',
  RESOLVED: '消失',
  UNKNOWN: '未知',
}

export const TREND_TONES = {
  NEW: 'amber',
  PROGRESS: 'danger',
  IMPROVE: 'ok',
  STABLE: 'neutral',
  RESOLVED: 'pine',
  UNKNOWN: 'neutral',
}

export const CHANGE_SOURCE_LABELS = {
  INITIAL: '初始创建',
  AI: 'AI 辅助草稿',
  MANUAL: '医师人工修订',
  RESTORE: '恢复历史版本',
}

export const CHANGE_SOURCE_TONES = {
  INITIAL: 'neutral',
  AI: 'amber',
  MANUAL: 'pine',
  RESTORE: 'ok',
}

export const AUDIT_ACTIONS = [
  { value: 'LOGIN', label: '用户登录', tone: 'neutral' },
  { value: 'STUDY_CREATE', label: '新建检查', tone: 'pine' },
  { value: 'STUDY_ASSIGN', label: '分配医师', tone: 'pine' },
  { value: 'REPORT_SAVE', label: '保存报告', tone: 'neutral' },
  { value: 'REPORT_SUBMIT', label: '提交审核', tone: 'pine' },
  { value: 'REPORT_APPROVE', label: '审核通过', tone: 'ok' },
  { value: 'REPORT_REJECT', label: '退回修改', tone: 'danger' },
  { value: 'QC_RUN', label: '运行质控', tone: 'amber' },
  { value: 'AI_GENERATE', label: 'AI 辅助生成', tone: 'amber' },
  { value: 'COMPARISON_RUN', label: '生成既往对比', tone: 'amber' },
  { value: 'TEMPLATE_CREATE', label: '新建模板', tone: 'neutral' },
  { value: 'TEMPLATE_UPDATE', label: '编辑模板', tone: 'neutral' },
  { value: 'TEMPLATE_DELETE', label: '删除模板', tone: 'neutral' },
  { value: 'USER_CREATE', label: '新建用户', tone: 'pine' },
  { value: 'USER_UPDATE', label: '编辑用户', tone: 'neutral' },
  { value: 'PASSWORD_CHANGE', label: '修改密码', tone: 'neutral' },
  { value: 'PROFILE_UPDATE', label: '更新个人资料', tone: 'neutral' },
  { value: 'LOGOUT', label: '退出登录', tone: 'neutral' },
]

export const AUDIT_ACTION_MAP = Object.fromEntries(AUDIT_ACTIONS.map((a) => [a.value, a]))

export const TARGET_TYPE_LABELS = {
  STUDY: '检查',
  REPORT: '报告',
  TEMPLATE: '模板',
  USER: '用户',
  AUTH: '账号',
  QC: '质控',
  COMPARISON: '既往对比',
  AI_INVOCATION: 'AI 调用',
}

export const DEFAULT_GITHUB_URL = 'https://github.com/WSJ0912/radiology-report-agent'

export function roleLabel(role) {
  return ROLE_LABELS[role] || role || '—'
}

export function statusMeta(status, type = 'study') {
  const map = type === 'report' ? REPORT_STATUS : STUDY_STATUS
  return map[status] || { label: status || '未知', tone: 'neutral' }
}

export function qcMeta(level) {
  return QC_LEVELS[level] || { label: level || '—', tone: 'neutral' }
}

export function changeSourceLabel(source) {
  return CHANGE_SOURCE_LABELS[source] || source || '—'
}

export function changeSourceTone(source) {
  return CHANGE_SOURCE_TONES[source] || 'neutral'
}

export function auditActionMeta(action) {
  return AUDIT_ACTION_MAP[action] || { value: action, label: action || '—', tone: 'neutral' }
}

export function targetTypeLabel(type) {
  return TARGET_TYPE_LABELS[type] || type || '—'
}
