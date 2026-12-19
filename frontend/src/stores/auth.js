import { defineStore } from 'pinia'
import api from '@/api'
import { TOKEN_KEY, USER_KEY } from '@/utils/storage'

function readStoredUser() {
  try {
    const raw = localStorage.getItem(USER_KEY)
    return raw ? JSON.parse(raw) : null
  } catch (e) {
    return null
  }
}

export const useAuthStore = defineStore('auth', {
  state: () => ({
    token: localStorage.getItem(TOKEN_KEY) || '',
    user: readStoredUser(),
  }),
  getters: {
    isAuthed: (s) => !!s.token,
    role: (s) => (s.user ? s.user.role : ''),
    isAdmin: (s) => !!s.user && s.user.role === 'ADMIN',
    canReview: (s) => !!s.user && (s.user.role === 'REVIEWER' || s.user.role === 'ADMIN'),
    displayName: (s) => (s.user ? s.user.realName || s.user.username || '未登录' : '未登录'),
    surname: (s) => {
      const n = s.user ? s.user.realName || s.user.username || '阅' : '阅'
      return n.trim().charAt(0) || '阅'
    },
  },
  actions: {
    persistUser() {
      if (this.user) localStorage.setItem(USER_KEY, JSON.stringify(this.user))
      else localStorage.removeItem(USER_KEY)
    },
    setSession(token, user) {
      this.token = token || ''
      this.user = user || null
      if (this.token) localStorage.setItem(TOKEN_KEY, this.token)
      else localStorage.removeItem(TOKEN_KEY)
      this.persistUser()
    },
    clearSession() {
      this.token = ''
      this.user = null
      localStorage.removeItem(TOKEN_KEY)
      localStorage.removeItem(USER_KEY)
    },
    async login(payload) {
      const data = await api.auth.login(payload)
      this.setSession(data.token, data.user)
      return data.user
    },
    async fetchMe() {
      const user = await api.auth.me()
      this.user = user
      this.persistUser()
      return user
    },
    async logout() {
      try {
        if (this.token) await api.auth.logout()
      } catch (e) {
        // 契约要求：无论成功失败都清除本地登录态
      } finally {
        this.clearSession()
      }
    },
    async updateProfile(payload) {
      const user = await api.auth.updateProfile(payload)
      this.user = user
      this.persistUser()
      return user
    },
    async changePassword(payload) {
      await api.auth.changePassword(payload)
    },
    setUser(user) {
      this.user = user
      this.persistUser()
    },
  },
})
