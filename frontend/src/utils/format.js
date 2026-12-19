const WEEKDAYS = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六']

export function text(value, fallback = '—') {
  if (value === null || value === undefined) return fallback
  const s = String(value).trim()
  return s === '' ? fallback : s
}

export function formatDate(value) {
  if (!value) return '—'
  return String(value).replace('T', ' ').slice(0, 10)
}

export function formatDateTime(value, withSeconds = false) {
  if (!value) return '—'
  const s = String(value).replace('T', ' ')
  return withSeconds ? s.slice(0, 19) : s.slice(0, 16)
}

export function formatMonthDayTime(value) {
  if (!value) return '—'
  const s = String(value).replace('T', ' ')
  return s.slice(5, 16)
}

export function formatLongDate(date = new Date()) {
  return date.getFullYear() + '年' + (date.getMonth() + 1) + '月' + date.getDate() + '日 ' + WEEKDAYS[date.getDay()]
}

/** 契约中所有比例字段均为 0–100，保留一位小数展示。 */
export function formatPercent(value, digits = 1) {
  if (value === null || value === undefined || value === '') return '—'
  const n = Number(value)
  if (!Number.isFinite(n)) return '—'
  const rounded = Math.round(n * 10 ** digits) / 10 ** digits
  return (Number.isInteger(rounded) ? String(rounded) : rounded.toFixed(digits)) + '%'
}

export function clampPercent(value) {
  const n = Number(value)
  if (!Number.isFinite(n)) return 0
  return Math.min(100, Math.max(0, n))
}

export function fmtScore(value) {
  if (value === null || value === undefined || value === '') return '—'
  const n = Number(value)
  if (!Number.isFinite(n)) return '—'
  return Number.isInteger(n) ? String(n) : n.toFixed(1)
}

export function formatCount(value) {
  const n = Number(value ?? 0)
  if (!Number.isFinite(n)) return '0'
  return n.toLocaleString('zh-CN')
}

export function formatMs(ms) {
  if (ms === null || ms === undefined || ms === '') return '—'
  const n = Number(ms)
  if (!Number.isFinite(n)) return '—'
  if (n < 1000) return Math.round(n) + ' ms'
  if (n < 60000) return (n / 1000).toFixed(1).replace(/\.0$/, '') + ' 秒'
  return Math.floor(n / 60000) + ' 分 ' + Math.round((n % 60000) / 1000) + ' 秒'
}

export function truncate(value, max = 80) {
  const s = value === null || value === undefined ? '' : String(value)
  if (s.length <= max) return s
  return s.slice(0, max).trimEnd() + '…'
}

export function ageLabel(age) {
  if (age === null || age === undefined || age === '') return '—'
  return age + ' 岁'
}

export function patientMeta(gender, age) {
  const parts = []
  if (gender) parts.push(gender)
  if (age !== null && age !== undefined && age !== '') parts.push(age + ' 岁')
  return parts.join(' · ') || '—'
}

export function pad2(n) {
  return String(n).padStart(2, '0')
}

/** Date -> datetime-local 输入值 yyyy-MM-ddTHH:mm */
export function toLocalInputValue(date = new Date()) {
  const d = date instanceof Date ? date : new Date(date)
  if (Number.isNaN(d.getTime())) return ''
  return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + 'T' + pad2(d.getHours()) + ':' + pad2(d.getMinutes())
}

/** datetime-local 值 -> 契约日期时间 yyyy-MM-dd HH:mm:ss */
export function localInputToDateTime(value) {
  if (!value) return ''
  const s = String(value).replace('T', ' ')
  return s.length === 16 ? s + ':00' : s.slice(0, 19)
}

export function todayDateString() {
  const d = new Date()
  return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate())
}

export function escapeHtml(value) {
  const map = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }
  return String(value ?? '').replace(/[&<>"']/g, (ch) => map[ch])
}

/** aiEvidence 契约是 string[]，兼容后端偶发字符串 JSON / 换行文本。 */
export function normalizeEvidence(evidence) {
  if (!evidence) return []
  if (Array.isArray(evidence)) return evidence.filter((x) => x !== null && x !== undefined && String(x).trim() !== '').map(String)
  if (typeof evidence === 'string') {
    const s = evidence.trim()
    if (!s) return []
    if (s.startsWith('[')) {
      try {
        const arr = JSON.parse(s)
        if (Array.isArray(arr)) return arr.map(String).filter((x) => x.trim() !== '')
      } catch (e) { /* 按普通文本处理 */ }
    }
    return s.split(/\n+/).map((x) => x.trim()).filter(Boolean)
  }
  return []
}

export function initialsOf(name) {
  const s = String(name || '阅').trim()
  return s ? s.charAt(0) : '阅'
}

export function stableSortByDateDesc(list, key = 'examDate') {
  return [...list].sort((a, b) => String(b[key] || '').localeCompare(String(a[key] || '')))
}
