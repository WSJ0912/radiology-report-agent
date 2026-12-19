<script setup>
import { ref, watch } from 'vue'
import { ChevronDown, Clock3, History, Loader2, RefreshCw, RotateCcw, UserRound } from 'lucide-vue-next'
import SideDrawer from '../SideDrawer.vue'
import { changeSourceLabel, changeSourceTone } from '../../utils/constants'
import { formatDateTime, text } from '../../utils/format'

const props = defineProps({
  open: { type: Boolean, default: false },
  versions: { type: Array, default: () => [] },
  currentVersion: { type: Number, default: null },
  canRestore: { type: Boolean, default: false },
  restoringNo: { type: Number, default: null },
  loading: { type: Boolean, default: false },
  error: { type: String, default: '' },
})
const emit = defineEmits(['close', 'restore', 'refresh'])

const expandedNo = ref(null)

watch(() => props.open, (open) => {
  if (open) expandedNo.value = null
})

function toggle(versionNo) {
  expandedNo.value = expandedNo.value === versionNo ? null : versionNo
}
</script>

<template>
  <SideDrawer
    :open="open"
    title="历史版本"
    subtitle="每次保存都会生成一个版本；恢复历史版本会生成新的当前版本。"
    width="480px"
    @close="emit('close')"
  >
    <div v-if="loading && versions.length === 0" class="version-loading" aria-busy="true" aria-label="正在加载历史版本">
      <div v-for="n in 3" :key="n" class="skeleton version-skel" />
    </div>

    <div v-else-if="error && versions.length === 0" class="version-error-box">
      <p class="alert alert-danger" role="alert">{{ error }}</p>
      <button type="button" class="btn btn-sm" @click="emit('refresh')">
        <RefreshCw :size="14" aria-hidden="true" />重新加载
      </button>
    </div>

    <div v-else-if="versions.length" class="version-list">
      <p v-if="error" class="alert alert-danger version-inline-error" role="alert">{{ error }}</p>

      <article
        v-for="v in versions"
        :key="v.id ?? v.versionNo"
        class="version-card"
        :class="{ current: v.versionNo === currentVersion, open: expandedNo === v.versionNo }"
      >
        <button
          type="button"
          class="version-toggle"
          :aria-expanded="expandedNo === v.versionNo"
          :aria-controls="'version-body-' + v.versionNo"
          @click="toggle(v.versionNo)"
        >
          <span class="version-top">
            <span class="version-no">v{{ v.versionNo }}</span>
            <span v-if="v.versionNo === currentVersion" class="version-current-tag">当前</span>
            <span class="version-source" :class="'tone-' + changeSourceTone(v.changeSource)">
              {{ changeSourceLabel(v.changeSource) }}
            </span>
            <ChevronDown class="version-chev" :class="{ rotated: expandedNo === v.versionNo }" :size="16" aria-hidden="true" />
          </span>
          <span class="version-meta">
            <span class="version-meta-item"><Clock3 :size="12" aria-hidden="true" />{{ formatDateTime(v.createdAt) }}</span>
            <span class="version-meta-item"><UserRound :size="12" aria-hidden="true" />{{ text(v.createdByName) }}</span>
          </span>
        </button>

        <div v-if="expandedNo === v.versionNo" :id="'version-body-' + v.versionNo" class="version-body">
          <section class="version-field">
            <h3>影像所见</h3>
            <p class="pre-wrap">{{ text(v.findings, '（未填写）') }}</p>
          </section>
          <section class="version-field">
            <h3>诊断意见</h3>
            <p class="pre-wrap">{{ text(v.impression, '（未填写）') }}</p>
          </section>
          <section class="version-field">
            <h3>建议</h3>
            <p class="pre-wrap">{{ text(v.recommendation, '（未填写）') }}</p>
          </section>
          <p v-if="v.changeNote" class="version-change-note">版本说明：{{ v.changeNote }}</p>

          <div v-if="canRestore && v.versionNo !== currentVersion" class="version-restore">
            <p>恢复后将按此版本内容生成新版本，当前未保存的修改将被覆盖。</p>
            <button
              type="button"
              class="btn btn-sm btn-soft"
              :disabled="restoringNo !== null"
              @click="emit('restore', v.versionNo)"
            >
              <Loader2 v-if="restoringNo === v.versionNo" :size="14" class="spin" aria-hidden="true" />
              <RotateCcw v-else :size="14" aria-hidden="true" />
              {{ restoringNo === v.versionNo ? '恢复中…' : '恢复此版本' }}
            </button>
          </div>
          <p v-else-if="v.versionNo === currentVersion" class="version-current-note">这是当前版本，无需恢复。</p>
          <p v-else class="version-current-note">仅草稿或已退回的报告可以恢复历史版本。</p>
        </div>
      </article>
    </div>

    <div v-else class="version-empty">
      <div class="version-empty-mark" aria-hidden="true"><History :size="22" /></div>
      <p class="version-empty-title">暂无历史版本</p>
      <p class="version-empty-desc">保存报告后将在此显示版本记录。</p>
    </div>

    <template #footer>
      <button type="button" class="btn btn-quiet btn-sm" :disabled="loading" @click="emit('refresh')">
        <RefreshCw :size="14" :class="{ spin: loading }" aria-hidden="true" />刷新列表
      </button>
      <button type="button" class="btn btn-sm" @click="emit('close')">关闭</button>
    </template>
  </SideDrawer>
</template>

<style scoped>
.version-loading { display: flex; flex-direction: column; gap: 10px; }
.version-skel { height: 72px; border-radius: 3px; }
.version-error-box { display: flex; flex-direction: column; align-items: flex-start; gap: 10px; }
.version-error-box .alert { margin: 0; }
.version-list { display: flex; flex-direction: column; gap: 8px; }
.version-inline-error { margin: 0 0 2px; padding: 8px 10px; font-size: 12px; }
.version-card { border: 1px solid var(--line); border-radius: 3px; background: var(--surface); overflow: hidden; }
.version-card.current { border-color: #B9CEC5; }
.version-card.open { box-shadow: var(--shadow-sm); }
.version-toggle { display: block; width: 100%; text-align: left; padding: 10px 12px; border: 0; background: transparent; color: var(--ink); cursor: pointer; font: inherit; }
.version-toggle:hover { background: var(--surface-2); }
.version-top { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }
.version-no { font-family: var(--serif); font-size: 18px; font-weight: 600; letter-spacing: 0.02em; color: var(--ink); }
.version-current-tag { font-size: 10.5px; padding: 1px 5px; border-radius: 2px; background: var(--pine-soft); color: var(--pine-deep); font-weight: 600; }
.version-source { font-size: 10.5px; padding: 1px 5px; border-radius: 2px; background: var(--sand-soft); color: var(--ink-2); }
.version-source.tone-amber { background: var(--amber-soft); color: var(--amber); }
.version-source.tone-pine { background: var(--pine-soft); color: var(--pine-deep); }
.version-source.tone-ok { background: var(--ok-soft); color: var(--ok); }
.version-chev { margin-left: auto; color: var(--muted); transition: transform 0.16s ease; }
.version-chev.rotated { transform: rotate(180deg); }
.version-meta { display: flex; flex-wrap: wrap; gap: 4px 12px; margin-top: 5px; }
.version-meta-item { display: inline-flex; align-items: center; gap: 4px; font-size: 11px; color: var(--muted); }
.version-body { border-top: 1px solid var(--line); padding: 9px 12px 12px; background: var(--surface-2); }
.version-field { padding: 6px 0; border-bottom: 1px dashed rgba(188, 181, 163, 0.45); }
.version-field:last-of-type { border-bottom: 0; }
.version-field h3 { margin: 0 0 3px; font-size: 11px; font-weight: 600; color: var(--muted); letter-spacing: 0.03em; }
.version-field p { margin: 0; font-size: 12.5px; line-height: 1.7; color: var(--ink); word-break: break-word; }
.version-change-note { margin: 4px 0 0; font-size: 11.5px; color: var(--ink-2); line-height: 1.55; }
.version-restore { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin-top: 8px; padding-top: 9px; border-top: 1px solid var(--line); }
.version-restore p { margin: 0; font-size: 11px; color: var(--muted); line-height: 1.55; }
.version-restore .btn { flex-shrink: 0; }
.version-current-note { margin: 7px 0 0; font-size: 11px; color: var(--muted); }
.version-empty { display: flex; flex-direction: column; align-items: center; text-align: center; padding: 42px 16px; }
.version-empty-mark { width: 48px; height: 48px; display: flex; align-items: center; justify-content: center; border-radius: 50%; background: var(--paper); color: var(--muted); margin-bottom: 10px; }
.version-empty-title { margin: 0 0 4px; font-size: 14px; font-weight: 600; color: var(--ink); }
.version-empty-desc { margin: 0; font-size: 12px; color: var(--muted); }
</style>
