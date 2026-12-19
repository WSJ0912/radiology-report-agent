<script>
let modalSeq = 0
const modalStack = []
let lockCount = 0
let previousBodyOverflow = ''
</script>

<script setup>
import { nextTick, onBeforeUnmount, ref, watch } from 'vue'
import { X } from 'lucide-vue-next'

const props = defineProps({
  open: { type: Boolean, default: false },
  title: { type: String, default: '' },
  subtitle: { type: String, default: '' },
  width: { type: String, default: '640px' },
  busy: { type: Boolean, default: false },
})
const emit = defineEmits(['close'])
const dialogRef = ref(null)
const token = ++modalSeq
let previousFocus = null

function requestClose() {
  if (!props.busy) emit('close')
}

function getFocusable() {
  if (!dialogRef.value) return []
  const selector = 'a[href], button:not([disabled]), textarea:not([disabled]), input:not([disabled]), select:not([disabled]), [tabindex]:not([tabindex="-1"])'
  return Array.from(dialogRef.value.querySelectorAll(selector)).filter((el) => el.offsetParent !== null || el === document.activeElement)
}

function onKeydown(event) {
  if (modalStack[modalStack.length - 1] !== token) return
  if (event.key === 'Escape') {
    event.preventDefault()
    event.stopPropagation()
    if (!props.busy) emit('close')
    return
  }
  if (event.key === 'Tab') {
    event.stopPropagation()
    const list = getFocusable()
    if (list.length === 0) {
      event.preventDefault()
      if (dialogRef.value) dialogRef.value.focus()
      return
    }
    const first = list[0]
    const last = list[list.length - 1]
    const active = document.activeElement
    if (!dialogRef.value || !dialogRef.value.contains(active)) {
      event.preventDefault()
      first.focus()
    } else if (event.shiftKey && active === first) {
      event.preventDefault()
      last.focus()
    } else if (!event.shiftKey && active === last) {
      event.preventDefault()
      first.focus()
    }
  }
}

function activate() {
  previousFocus = document.activeElement
  modalStack.push(token)
  if (lockCount === 0) {
    previousBodyOverflow = document.body.style.overflow
    document.body.style.overflow = 'hidden'
  }
  lockCount += 1
  document.addEventListener('keydown', onKeydown, true)
  nextTick(() => {
    if (dialogRef.value) dialogRef.value.focus()
  })
}

function deactivate() {
  const index = modalStack.indexOf(token)
  if (index >= 0) modalStack.splice(index, 1)
  document.removeEventListener('keydown', onKeydown, true)
  if (lockCount > 0) {
    lockCount -= 1
    if (lockCount === 0) document.body.style.overflow = previousBodyOverflow
  }
  if (previousFocus && typeof previousFocus.focus === 'function') {
    try { previousFocus.focus() } catch (e) { /* ignore */ }
  }
  previousFocus = null
}

watch(() => props.open, (open) => {
  if (open) activate()
  else deactivate()
}, { immediate: true })

onBeforeUnmount(deactivate)
</script>

<template>
  <Teleport to="body">
    <Transition name="modal">
      <div v-if="open" class="modal-layer" role="presentation" @mousedown.self="requestClose">
        <div
          ref="dialogRef"
          class="modal-dialog"
          role="dialog"
          aria-modal="true"
          :aria-label="title || '对话框'"
          tabindex="-1"
          :style="{ width }"
        >
          <header class="modal-head">
            <div class="modal-head-text">
              <h2 class="modal-title">{{ title }}</h2>
              <p v-if="subtitle" class="modal-sub">{{ subtitle }}</p>
            </div>
            <button type="button" class="modal-close" aria-label="关闭对话框" :disabled="busy" @click="requestClose">
              <X :size="18" />
            </button>
          </header>
          <div class="modal-body">
            <slot />
          </div>
          <footer v-if="$slots.footer" class="modal-foot">
            <slot name="footer" />
          </footer>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.modal-layer {
  position: fixed; inset: 0; z-index: 1000; padding: 24px;
  display: flex; align-items: center; justify-content: center;
  background: rgba(13, 24, 21, 0.55);
  overflow-y: auto;
}
.modal-dialog {
  width: 640px; max-width: 100%; max-height: calc(100vh - 48px);
  display: flex; flex-direction: column;
  background: var(--surface); border: 1px solid var(--line-strong);
  border-radius: 5px; box-shadow: var(--shadow-lg); outline: none;
}
.modal-head {
  display: flex; align-items: flex-start; justify-content: space-between; gap: 16px;
  padding: 18px 22px 14px; border-bottom: 1px solid var(--line); flex-shrink: 0;
}
.modal-title { font-size: 20px; letter-spacing: 0.02em; color: var(--ink); }
.modal-sub { margin-top: 5px; font-size: 12.5px; color: var(--ink-2); line-height: 1.6; }
.modal-close {
  flex-shrink: 0; width: 30px; height: 30px; margin: -3px -5px 0 0;
  display: inline-flex; align-items: center; justify-content: center;
  border-radius: 3px; color: var(--ink-2); background: transparent; border: 0;
}
.modal-close:hover { background: var(--paper-2); color: var(--ink); }
.modal-close:disabled { opacity: 0.45; cursor: not-allowed; }
.modal-body { padding: 20px 22px; overflow-y: auto; flex: 1; min-height: 0; }
.modal-foot {
  flex-shrink: 0; display: flex; justify-content: flex-end; align-items: center; gap: 8px;
  padding: 13px 22px; border-top: 1px solid var(--line); background: var(--surface-2);
  border-radius: 0 0 5px 5px; flex-wrap: wrap;
}
@media (max-width: 640px) {
  .modal-layer { padding: 10px; align-items: flex-end; }
  .modal-dialog { max-height: calc(100vh - 20px); width: 100% !important; }
  .modal-head { padding: 15px 16px 12px; }
  .modal-body { padding: 16px; }
  .modal-foot { padding: 12px 16px; }
}
</style>
