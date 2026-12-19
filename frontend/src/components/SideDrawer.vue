<script setup>
import { nextTick, onBeforeUnmount, ref, watch } from 'vue'
import { X } from 'lucide-vue-next'

const props = defineProps({
  open: { type: Boolean, default: false },
  title: { type: String, default: '' },
  subtitle: { type: String, default: '' },
  width: { type: String, default: '440px' },
})
const emit = defineEmits(['close'])

const panelRef = ref(null)
let previousFocus = null
let previousOverflow = ''

function close() { emit('close') }

function focusables() {
  if (!panelRef.value) return []
  const selector = 'a[href], button:not([disabled]), textarea:not([disabled]), input:not([disabled]), select:not([disabled]), [tabindex]:not([tabindex="-1"])'
  return Array.from(panelRef.value.querySelectorAll(selector)).filter((el) => el.offsetParent !== null)
}

function onKeydown(event) {
  if (document.querySelector('.modal-layer')) return
  if (event.key === 'Escape') {
    event.stopPropagation()
    emit('close')
    return
  }
  if (event.key === 'Tab') {
    const list = focusables()
    if (list.length === 0) {
      event.preventDefault()
      if (panelRef.value) panelRef.value.focus()
      return
    }
    const first = list[0]
    const last = list[list.length - 1]
    const active = document.activeElement
    if (!panelRef.value || !panelRef.value.contains(active)) {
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
  previousOverflow = document.body.style.overflow
  document.body.style.overflow = 'hidden'
  document.addEventListener('keydown', onKeydown)
  nextTick(() => { if (panelRef.value) panelRef.value.focus() })
}

function deactivate() {
  document.removeEventListener('keydown', onKeydown)
  document.body.style.overflow = previousOverflow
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
    <Transition name="drawer">
      <div v-if="open" class="drawer-layer" role="presentation" @mousedown.self="close">
        <aside
          ref="panelRef"
          class="drawer-panel"
          role="dialog"
          aria-modal="true"
          :aria-label="title || '侧边面板'"
          tabindex="-1"
          :style="{ width }"
        >
          <header class="drawer-head">
            <div class="drawer-head-text">
              <h2 class="drawer-title">{{ title }}</h2>
              <p v-if="subtitle" class="drawer-sub">{{ subtitle }}</p>
            </div>
            <button type="button" class="drawer-close" aria-label="关闭侧边面板" @click="close">
              <X :size="18" />
            </button>
          </header>
          <div class="drawer-body">
            <slot />
          </div>
          <footer v-if="$slots.footer" class="drawer-foot">
            <slot name="footer" />
          </footer>
        </aside>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.drawer-layer {
  position: fixed; inset: 0; z-index: 900;
  display: flex; justify-content: flex-end;
  background: rgba(13, 24, 21, 0.46);
}
.drawer-panel {
  height: 100%; max-width: 100vw; width: 440px;
  display: flex; flex-direction: column;
  background: var(--surface); border-left: 1px solid var(--line-strong);
  box-shadow: var(--shadow-lg); outline: none;
}
.drawer-head {
  flex-shrink: 0; display: flex; align-items: flex-start; justify-content: space-between; gap: 14px;
  padding: 20px 22px 15px; border-bottom: 1px solid var(--line);
}
.drawer-title { font-size: 21px; color: var(--ink); letter-spacing: 0.02em; }
.drawer-sub { margin-top: 5px; font-size: 12.5px; color: var(--ink-2); line-height: 1.6; }
.drawer-close {
  flex-shrink: 0; width: 30px; height: 30px; margin: -3px -5px 0 0;
  display: inline-flex; align-items: center; justify-content: center;
  border: 0; border-radius: 3px; color: var(--ink-2); background: transparent;
}
.drawer-close:hover { background: var(--paper-2); color: var(--ink); }
.drawer-body { flex: 1; min-height: 0; overflow-y: auto; padding: 18px 22px 24px; }
.drawer-foot {
  flex-shrink: 0; display: flex; justify-content: flex-end; gap: 8px; flex-wrap: wrap;
  padding: 13px 22px; border-top: 1px solid var(--line); background: var(--surface-2);
}
.drawer-enter-active, .drawer-leave-active { transition: opacity 0.2s ease; }
.drawer-enter-active .drawer-panel, .drawer-leave-active .drawer-panel { transition: transform 0.22s ease; }
.drawer-enter-from, .drawer-leave-to { opacity: 0; }
.drawer-enter-from .drawer-panel, .drawer-leave-to .drawer-panel { transform: translateX(28px); }
@media (max-width: 560px) {
  .drawer-panel { width: 100% !important; }
  .drawer-head { padding: 16px 16px 12px; }
  .drawer-body { padding: 14px 16px 20px; }
  .drawer-foot { padding: 12px 16px; }
}
</style>
