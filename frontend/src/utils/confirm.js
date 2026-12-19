import { reactive } from 'vue'

export const confirmState = reactive({
  open: false,
  title: '请确认',
  message: '',
  details: [],
  confirmText: '确认',
  cancelText: '取消',
  tone: 'primary',
  resolver: null,
})

export function confirmDialog(options = {}) {
  if (confirmState.resolver) {
    const previous = confirmState.resolver
    confirmState.resolver = null
    previous(false)
  }
  return new Promise((resolve) => {
    Object.assign(
      confirmState,
      {
        open: true,
        title: '请确认',
        message: '',
        details: [],
        confirmText: '确认',
        cancelText: '取消',
        tone: 'primary',
      },
      options,
      { details: Array.isArray(options.details) ? options.details : [], resolver: resolve },
    )
  })
}

export function settleConfirm(value) {
  const resolver = confirmState.resolver
  confirmState.resolver = null
  confirmState.open = false
  if (resolver) resolver(!!value)
}
