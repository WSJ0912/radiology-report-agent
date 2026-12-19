import http from './http'

/** 去掉空串 / null / undefined，避免把无意义的筛选参数发给后端。 */
export function cleanParams(params = {}) {
  const out = {}
  Object.keys(params).forEach((key) => {
    const v = params[key]
    if (v === '' || v === null || v === undefined || v === false) return
    out[key] = v
  })
  return out
}

const authApi = {
  login: (body) => http.post('/auth/login', body, { skipAuthRedirect: true }),
  me: () => http.get('/auth/me'),
  logout: () => http.post('/auth/logout'),
  changePassword: (body) => http.put('/auth/password', body),
  updateProfile: (body) => http.put('/auth/profile', body),
}

const usersApi = {
  list: (params) => http.get('/users', { params: cleanParams(params) }),
  options: (params) => http.get('/users/options', { params: cleanParams(params) }),
  create: (body) => http.post('/users', body),
  update: (id, body) => http.put('/users/' + id, body),
}

const studiesApi = {
  list: (params) => http.get('/studies', { params: cleanParams(params) }),
  detail: (id) => http.get('/studies/' + id),
  create: (body) => http.post('/studies', body),
  update: (id, body) => http.put('/studies/' + id, body),
  assign: (id, doctorId) => http.post('/studies/' + id + '/assign', { doctorId }),
  priors: (id) => http.get('/studies/' + id + '/priors'),
}

const reportsApi = {
  byStudy: (studyId) => http.get('/reports/by-study/' + studyId),
  create: (body) => http.post('/reports', body),
  update: (id, body) => http.put('/reports/' + id, body),
  submit: (id) => http.post('/reports/' + id + '/submit', {}, { timeout: 120000 }),
  review: (id, body) => http.post('/reports/' + id + '/review', body),
  versions: (id) => http.get('/reports/' + id + '/versions'),
  restore: (id, versionNo) => http.post('/reports/' + id + '/versions/' + versionNo + '/restore'),
  qc: (id) => http.post('/reports/' + id + '/qc', {}, { timeout: 120000 }),
  qcs: (id) => http.get('/reports/' + id + '/qcs'),
}

const reviewsApi = {
  list: (params) => http.get('/reviews', { params: cleanParams(params) }),
}

const aiApi = {
  generate: (body) => http.post('/ai/generate', body, { timeout: 180000 }),
}

const comparisonsApi = {
  list: (studyId) => http.get('/comparisons', { params: { studyId } }),
  create: (body) => http.post('/comparisons', body, { timeout: 120000 }),
}

const templatesApi = {
  list: (params) => http.get('/templates', { params: cleanParams(params) }),
  create: (body) => http.post('/templates', body),
  update: (id, body) => http.put('/templates/' + id, body),
  remove: (id) => http.delete('/templates/' + id),
  use: (id) => http.post('/templates/' + id + '/use'),
}

const dashboardApi = {
  overview: () => http.get('/dashboard/overview'),
  analytics: (days) => http.get('/dashboard/analytics', { params: { days } }),
}

const auditApi = {
  list: (params) => http.get('/audit-logs', { params: cleanParams(params) }),
}

const systemApi = {
  meta: () => http.get('/system/meta', { skipAuthRedirect: true }),
  aiStatus: () => http.get('/system/ai-status', { skipAuthRedirect: true }),
  aiConfig: () => http.get('/system/ai-config'),
  updateAiConfig: (body) => http.put('/system/ai-config', body, { timeout: 30000 }),
  testAiConfig: (body) => http.post('/system/ai-config/test', body, { timeout: 60000 }),
}

export const api = {
  auth: authApi,
  users: usersApi,
  studies: studiesApi,
  reports: reportsApi,
  reviews: reviewsApi,
  ai: aiApi,
  comparisons: comparisonsApi,
  templates: templatesApi,
  dashboard: dashboardApi,
  audit: auditApi,
  system: systemApi,
}

export default api
