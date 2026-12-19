import { defineStore } from 'pinia'

let toastSeq = 0

export const useUiStore = defineStore('ui', {
  state: () => ({ toasts: [] }),
  actions: {
    push(message, type = 'success', duration) {
      if (!message) return null
      const id = ++toastSeq
      this.toasts.push({ id, message, type })
      if (this.toasts.length > 4) this.toasts.shift()
      const ms = duration === undefined ? (type === 'error' ? 5200 : 3200) : duration
      if (ms > 0) {
        window.setTimeout(() => this.dismiss(id), ms)
      }
      return id
    },
    dismiss(id) {
      const index = this.toasts.findIndex((t) => t.id === id)
      if (index >= 0) this.toasts.splice(index, 1)
    },
    success(message) { return this.push(message, 'success') },
    error(message) { return this.push(message, 'error') },
    warning(message) { return this.push(message, 'warning') },
    info(message) { return this.push(message, 'info') },
  },
})
