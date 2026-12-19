import { defineStore } from 'pinia'

const studyDefaults = () => ({
  keyword: '', status: '', modality: '', bodyPart: '',
  assignedToMe: false, urgent: false, page: 1, size: 10,
})

export const useStudyFilterStore = defineStore('studyFilter', {
  state: studyDefaults,
  actions: {
    reset() { const size = this.size; Object.assign(this, studyDefaults()); this.size = size },
  },
})

const reviewDefaults = () => ({ scope: 'pending', keyword: '', page: 1, size: 10 })

export const useReviewFilterStore = defineStore('reviewFilter', {
  state: reviewDefaults,
  actions: {
    reset() { Object.assign(this, reviewDefaults()) },
  },
})

const templateDefaults = () => ({ keyword: '', modality: '' })

export const useTemplateFilterStore = defineStore('templateFilter', {
  state: templateDefaults,
  actions: {
    reset() { Object.assign(this, templateDefaults()) },
  },
})

const auditDefaults = () => ({ keyword: '', action: '', page: 1, size: 20 })

export const useAuditFilterStore = defineStore('auditFilter', {
  state: auditDefaults,
  actions: {
    reset() { Object.assign(this, auditDefaults()) },
  },
})

const userDefaults = () => ({ keyword: '', role: '', status: '', page: 1, size: 10 })

export const useUserFilterStore = defineStore('userFilter', {
  state: userDefaults,
  actions: {
    reset() { const size = this.size; Object.assign(this, userDefaults()); this.size = size },
  },
})
