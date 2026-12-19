<script setup>
import { CheckCircle2, AlertCircle, AlertTriangle, Info, X } from 'lucide-vue-next'
import { useUiStore } from '@/stores/ui'

const ui = useUiStore()
const icons = { success: CheckCircle2, error: AlertCircle, warning: AlertTriangle, info: Info }
</script>

<template>
  <Teleport to="body">
    <div class="toast-viewport" aria-live="polite" aria-atomic="false">
      <TransitionGroup name="toast">
        <div
          v-for="toast in ui.toasts"
          :key="toast.id"
          class="toast-item"
          :class="'toast-' + toast.type"
          :role="toast.type === 'error' ? 'alert' : 'status'"
        >
          <component :is="icons[toast.type] || Info" :size="17" class="toast-icon" />
          <p class="toast-msg">{{ toast.message }}</p>
          <button type="button" class="toast-close" aria-label="关闭提示" @click="ui.dismiss(toast.id)">
            <X :size="14" />
          </button>
        </div>
      </TransitionGroup>
    </div>
  </Teleport>
</template>

<style scoped>
.toast-viewport {
  position: fixed; top: 14px; right: 18px; z-index: 1300;
  width: min(390px, calc(100vw - 32px));
  display: flex; flex-direction: column; gap: 8px;
  pointer-events: none;
}
.toast-item {
  pointer-events: auto; display: flex; align-items: flex-start; gap: 8px;
  background: var(--ink); color: #F4F1E7; border: 1px solid rgba(220, 231, 225, 0.14);
  border-left: 3px solid #9DBBAE; border-radius: 3px;
  padding: 10px 9px 10px 11px; box-shadow: var(--shadow-md);
  font-size: 12.5px; line-height: 1.6;
}
.toast-success { border-left-color: #92BAA5; }
.toast-error { border-left-color: #DD9B8E; }
.toast-warning { border-left-color: #DAB47D; }
.toast-info { border-left-color: #A8C3BA; }
.toast-icon { flex-shrink: 0; margin-top: 2px; opacity: 0.92; }
.toast-msg { flex: 1; min-width: 0; word-break: break-word; white-space: pre-wrap; }
.toast-close {
  flex-shrink: 0; width: 24px; height: 24px; display: inline-flex; align-items: center; justify-content: center;
  color: rgba(244, 241, 231, 0.6); border-radius: 2px; margin-top: -1px;
}
.toast-close:hover { background: rgba(244, 241, 231, 0.12); color: #F4F1E7; }

.toast-enter-active, .toast-leave-active { transition: opacity 0.2s ease, transform 0.2s ease; }
.toast-enter-from { opacity: 0; transform: translateX(18px); }
.toast-leave-to { opacity: 0; transform: translateX(10px); }
.toast-leave-active { position: absolute; right: 0; left: 0; }
.toast-move { transition: transform 0.2s ease; }
</style>
