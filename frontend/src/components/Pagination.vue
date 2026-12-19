<script setup>
import { computed } from 'vue'
import { ChevronLeft, ChevronRight } from 'lucide-vue-next'

const props = defineProps({
  page: { type: Number, default: 1 },
  size: { type: Number, default: 10 },
  total: { type: Number, default: 0 },
  pages: { type: Number, default: 0 },
  sizes: { type: Array, default: () => [10, 20] },
  showSize: { type: Boolean, default: true },
})
const emit = defineEmits(['update:page', 'update:size'])

const totalPages = computed(() => {
  if (props.pages && props.pages > 0) return props.pages
  return Math.max(1, Math.ceil((props.total || 0) / (props.size || 10)))
})

const pageItems = computed(() => {
  const total = totalPages.value
  const cur = Math.min(Math.max(1, props.page || 1), total)
  if (total <= 7) {
    const arr = []
    for (let i = 1; i <= total; i += 1) arr.push(i)
    return arr
  }
  if (cur <= 4) return [1, 2, 3, 4, 5, '...', total]
  if (cur >= total - 3) return [1, '...', total - 4, total - 3, total - 2, total - 1, total]
  return [1, '...', cur - 1, cur, cur + 1, '...', total]
})

function go(n) {
  if (n < 1 || n > totalPages.value || n === props.page) return
  emit('update:page', n)
}

function onSizeChange(event) {
  emit('update:size', Number(event.target.value))
}

function onPageInput(event) {
  const val = Number(event.target.value)
  if (Number.isInteger(val)) go(val)
  event.target.value = props.page
}
</script>

<template>
  <div class="pagination">
    <div class="pagination-info">
      共 <strong>{{ total }}</strong> 条
      <span v-if="total > 0"> · 第 {{ page }} / {{ totalPages }} 页</span>
    </div>
    <div class="pagination-controls">
      <label v-if="showSize && sizes.length" class="page-size">
        每页
        <select :value="size" aria-label="每页条数" @change="onSizeChange">
          <option v-for="s in sizes" :key="s" :value="s">{{ s }} 条</option>
        </select>
      </label>
      <button type="button" class="page-btn page-nav" :disabled="page <= 1 || total === 0" aria-label="上一页" @click="go(page - 1)">
        <ChevronLeft :size="15" />
      </button>
      <template v-for="(item, index) in pageItems" :key="index">
        <span v-if="item === '...'" class="page-dots" aria-hidden="true">…</span>
        <button
          v-else
          type="button"
          class="page-btn"
          :class="{ active: item === page }"
          :aria-current="item === page ? 'page' : undefined"
          :aria-label="'第 ' + item + ' 页'"
          @click="go(item)"
        >
          {{ item }}
        </button>
      </template>
      <button
        type="button"
        class="page-btn page-nav"
        :disabled="page >= totalPages || total === 0"
        aria-label="下一页"
        @click="go(page + 1)"
      >
        <ChevronRight :size="15" />
      </button>
    </div>
  </div>
</template>

<style scoped>
.pagination {
  display: flex; align-items: center; justify-content: space-between; gap: 14px; flex-wrap: wrap;
  padding: 12px 4px 2px;
}
.pagination-info { font-size: 12px; color: var(--muted); }
.pagination-info strong { color: var(--ink-2); font-weight: 600; font-variant-numeric: tabular-nums; }
.pagination-controls { display: flex; align-items: center; gap: 4px; flex-wrap: wrap; }
.page-size { display: inline-flex; align-items: center; gap: 5px; font-size: 12px; color: var(--muted); margin-right: 6px; }
.page-size select { height: 30px; border: 1px solid var(--line); border-radius: 3px; background: var(--surface); padding: 0 4px; font-size: 12px; color: var(--ink-2); }
.page-btn {
  min-width: 30px; height: 30px; padding: 0 7px; border: 1px solid transparent; border-radius: 3px;
  display: inline-flex; align-items: center; justify-content: center;
  font-size: 12.5px; color: var(--ink-2); font-variant-numeric: tabular-nums; background: transparent;
  transition: background-color 0.13s ease, border-color 0.13s ease, color 0.13s ease;
}
.page-btn:hover:not(:disabled) { background: var(--paper-2); border-color: var(--line); color: var(--ink); }
.page-btn:disabled { opacity: 0.35; cursor: not-allowed; }
.page-btn.active { background: var(--pine); border-color: var(--pine); color: #F7F4EA; }
.page-nav { border-color: var(--line); background: var(--surface); }
.page-dots { padding: 0 3px; color: var(--muted); font-size: 12px; }
</style>
