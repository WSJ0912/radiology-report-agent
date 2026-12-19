import axios from 'axios'
import { TOKEN_KEY } from '@/utils/storage'

let unauthorizedHandler = null

export function setUnauthorizedHandler(fn) {
  unauthorizedHandler = fn
}

export class ApiError extends Error {
  constructor(message, status = 0, code = null, data = null) {
    super(message || '请求失败')
    this.name = 'ApiError'
    this.status = status
    this.code = code
    this.data = data
  }
}

const http = axios.create({
  baseURL: '/api',
  timeout: 90000,
  headers: { 'Content-Type': 'application/json' },
})

http.interceptors.request.use((config) => {
  let token = ''
  try { token = localStorage.getItem(TOKEN_KEY) || '' } catch (e) { token = '' }
  if (token) config.headers.Authorization = 'Bearer ' + token
  return config
})

http.interceptors.response.use(
  (response) => {
    const body = response.data
    if (body && typeof body === 'object' && Object.prototype.hasOwnProperty.call(body, 'code')) {
      if (body.code === 0) return body.data
      throw new ApiError(body.message || '请求失败，请稍后重试', response.status, body.code, body.data ?? null)
    }
    return body
  },
  (error) => {
    if (axios.isCancel(error)) return Promise.reject(error)
    const status = error.response ? error.response.status : 0
    const payload = error.response ? error.response.data : null
    let message = payload && typeof payload === 'object' ? payload.message : ''
    if (!message) {
      if (status === 401) message = '登录状态已失效，请重新登录'
      else if (status === 403) message = '当前账号没有执行该操作的权限'
      else if (status === 404) message = '请求的内容不存在或已被删除'
      else if (status === 409) message = '当前状态不允许该操作，请刷新后重试'
      else if (status === 422) message = '提交的内容未通过校验，请检查后重试'
      else if (status >= 500) message = '服务暂时不可用，请稍后重试'
      else if (error.code === 'ECONNABORTED') message = '请求超时，请稍后重试'
      else message = '网络异常，请确认服务是否已启动'
    }
    const apiError = new ApiError(message, status, payload && payload.code ? payload.code : status, payload && payload.data ? payload.data : null)
    if (status === 401 && !(error.config && error.config.skipAuthRedirect) && typeof unauthorizedHandler === 'function') {
      unauthorizedHandler(apiError)
    }
    return Promise.reject(apiError)
  },
)

export default http
