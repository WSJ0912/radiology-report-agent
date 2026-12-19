<script setup>
import Modal from '@/components/Modal.vue'
import { confirmState, settleConfirm } from '@/utils/confirm'
</script>

<template>
  <Modal :open="confirmState.open" :title="confirmState.title" width="460px" @close="settleConfirm(false)">
    <p class="confirm-message">{{ confirmState.message }}</p>
    <ul v-if="confirmState.details && confirmState.details.length" class="confirm-details">
      <li v-for="(item, index) in confirmState.details" :key="index">{{ item }}</li>
    </ul>
    <template #footer>
      <button type="button" class="btn" @click="settleConfirm(false)">{{ confirmState.cancelText }}</button>
      <button
        type="button"
        class="btn"
        :class="confirmState.tone === 'danger' ? 'btn-danger' : 'btn-primary'"
        @click="settleConfirm(true)"
      >
        {{ confirmState.confirmText }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.confirm-message { font-size: 13.5px; line-height: 1.8; color: var(--ink-2); }
.confirm-details {
  margin-top: 10px; padding: 9px 12px; border: 1px solid var(--line);
  border-left: 2px solid var(--amber); background: var(--surface-2);
  border-radius: 2px; display: flex; flex-direction: column; gap: 4px;
}
.confirm-details li { font-size: 12.5px; color: var(--ink-2); line-height: 1.6; }
</style>
