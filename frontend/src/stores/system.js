import { defineStore } from 'pinia'
import api from '@/api'
import { BODY_PARTS, DEFAULT_GITHUB_URL, MODALITIES } from '@/utils/constants'

let aiConfigSeq = 0

const AI_EFFORT_SHORT = { off: '关闭思考', low: '低思考', high: '高思考', max: '最大思考' }

const FALLBACK_META = {
  appName: '阅影',
  appSubtitle: '医学影像报告智能生成系统',
  version: '1.0.0',
  githubUrl: DEFAULT_GITHUB_URL,
  modalities: MODALITIES,
  bodyParts: BODY_PARTS,
}

export const useSystemStore = defineStore('system', {
  state: () => ({
    meta: null,
    aiStatus: null,
    metaLoaded: false,
    aiLoaded: false,
    metaError: '',
    aiError: '',
    aiConfig: null,
    aiConfigLoaded: false,
    aiConfigLoading: false,
    aiConfigError: '',
  }),
  getters: {
    appMeta: (s) => ({ ...FALLBACK_META, ...(s.meta || {}) }),
    githubUrl() { return this.appMeta.githubUrl || DEFAULT_GITHUB_URL },
    version() { return this.appMeta.version || '1.0.0' },
    bodyParts() { return Array.isArray(this.appMeta.bodyParts) && this.appMeta.bodyParts.length ? this.appMeta.bodyParts : BODY_PARTS },
    modalities() { return Array.isArray(this.appMeta.modalities) && this.appMeta.modalities.length ? this.appMeta.modalities : MODALITIES },
    aiConfigured: (s) => !!(s.aiStatus && s.aiStatus.configured),
    aiStatusText: (s) => {
      if (s.aiStatus) {
        if (s.aiStatus.configured) {
          const base = 'AI 引擎已连接 · ' + (s.aiStatus.model || s.aiStatus.provider || '模型')
          if (s.aiStatus.thinkingEnabled === false) return base + ' · 关闭思考'
          const effort = String(s.aiStatus.reasoningEffort || '').toLowerCase()
          return effort ? base + ' · ' + (AI_EFFORT_SHORT[effort] || effort) : base
        }
        return '演示引擎 · 未配置模型'
      }
      return s.aiLoaded ? 'AI 状态未知' : '检测 AI 引擎…'
    },
    aiStatusTone: (s) => {
      if (!s.aiStatus) return 'muted'
      return s.aiStatus.configured ? 'ok' : 'amber'
    },
  },
  actions: {
    async loadMeta(force = false) {
      if (this.metaLoaded && !force) return this.meta
      try {
        const data = await api.system.meta()
        if (data && typeof data === 'object') {
          this.meta = data
          this.metaLoaded = true
          this.metaError = ''
        }
        return this.meta
      } catch (e) {
        this.metaError = e.message || '系统信息加载失败'
        return this.meta
      }
    },
    async loadAiStatus(force = false) {
      if (this.aiLoaded && !force) return this.aiStatus
      try {
        const data = await api.system.aiStatus()
        if (data && typeof data === 'object') {
          this.aiStatus = data
          this.aiLoaded = true
          this.aiError = ''
        }
        return this.aiStatus
      } catch (e) {
        this.aiError = e.message || 'AI 状态加载失败'
        this.aiLoaded = true
        return this.aiStatus
      }
    },
    async loadAiConfig(force = false) {
      if (this.aiConfigLoaded && !force) return this.aiConfig
      const current = ++aiConfigSeq
      this.aiConfigLoading = true
      this.aiConfigError = ''
      try {
        const data = await api.system.aiConfig()
        if (current !== aiConfigSeq) return this.aiConfig
        if (data && typeof data === 'object') {
          this.aiConfig = data
          this.aiConfigLoaded = true
        }
        return this.aiConfig
      } catch (e) {
        if (current === aiConfigSeq) this.aiConfigError = e.message || 'AI 设置加载失败'
        return null
      } finally {
        if (current === aiConfigSeq) this.aiConfigLoading = false
      }
    },
    async saveAiConfig(payload) {
      const saved = await api.system.updateAiConfig(payload)
      if (saved && typeof saved === 'object' && Object.keys(saved).length) {
        this.aiConfig = { ...(this.aiConfig || {}), ...saved }
        this.aiConfigLoaded = true
        this.aiConfigError = ''
      }
      if (!this.aiConfig || !Array.isArray(this.aiConfig.availableModels)) {
        await this.loadAiConfig(true)
      }
      await this.loadAiStatus(true)
      return this.aiConfig
    },
    async testAiConfig(payload) {
      return api.system.testAiConfig(payload)
    },
    async load(force = false) {
      await Promise.allSettled([this.loadMeta(force), this.loadAiStatus(force)])
    },
  },
})
