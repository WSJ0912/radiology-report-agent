<script setup>
import { computed } from 'vue'
import { ChevronRight, History } from 'lucide-vue-next'
import { formatDateTime, patientMeta, text } from '../../utils/format'

const props = defineProps({
  patient: { type: Object, default: () => ({}) },
  study: { type: Object, default: () => ({}) },
  versionsCount: { type: Number, default: 0 },
})
defineEmits(['open-versions'])

const meta = computed(() => patientMeta(props.patient?.gender ?? props.study?.gender, props.patient?.age ?? props.study?.age))
const deviceText = computed(() => [props.study?.device, props.study?.room].filter(Boolean).join(' · ') || '—')

const allergyText = computed(() => {
  const raw = String(props.patient?.allergyHistory ?? '').trim()
  return raw || '未记录'
})
const hasAllergy = computed(() => {
  const raw = allergyText.value
  if (!raw || raw === '未记录') return false
  return !['无', '无过敏史', '否认', '否认过敏史', '未发现'].includes(raw)
})
</script>

<template>
  <aside class="report-info" aria-label="患者与检查信息">
    <section class="info-panel">
      <header class="info-head">
        <h2 class="info-title">患者信息</h2>
        <span class="info-index">01</span>
      </header>
      <dl class="kv">
        <div><dt>姓名</dt><dd class="patient-name">{{ text(patient.name) }}</dd></div>
        <div><dt>性别年龄</dt><dd>{{ meta }}</dd></div>
        <div><dt>患者编号</dt><dd class="mono break">{{ text(patient.patientNo) }}</dd></div>
        <div><dt>联系电话</dt><dd class="mono">{{ text(patient.phone) }}</dd></div>
        <div class="kv-block">
          <dt>过敏史</dt>
          <dd :class="hasAllergy ? 'allergy-warn' : ''">{{ allergyText }}</dd>
        </div>
      </dl>
    </section>

    <section class="info-panel">
      <header class="info-head">
        <h2 class="info-title">检查信息</h2>
        <span class="info-index">02</span>
      </header>
      <dl class="kv">
        <div><dt>检查号</dt><dd class="mono break">{{ text(study.accessionNo) }}</dd></div>
        <div><dt>模态部位</dt><dd>{{ text(study.modality) }}<span v-if="study.bodyPart"> · {{ study.bodyPart }}</span></dd></div>
        <div><dt>检查项目</dt><dd>{{ text(study.examItem) }}</dd></div>
        <div><dt>检查时间</dt><dd>{{ formatDateTime(study.examDate) }}</dd></div>
        <div><dt>设备机房</dt><dd>{{ deviceText }}</dd></div>
        <div><dt>书写医师</dt><dd>{{ text(study.doctorName, '未分配') }}</dd></div>
      </dl>
      <div class="notes">
        <div class="note">
          <h3>临床病史</h3>
          <p class="pre-wrap">{{ text(study.clinicalHistory, '未提供') }}</p>
        </div>
        <div v-if="study.inputFindings" class="note">
          <h3>检查所见<span class="note-sub">原始记录</span></h3>
          <p class="pre-wrap">{{ study.inputFindings }}</p>
        </div>
        <div class="note">
          <h3>申请说明</h3>
          <p class="pre-wrap">{{ text(study.indication, '未提供') }}</p>
        </div>
      </div>
    </section>

    <button
      type="button"
      class="history-link"
      :disabled="versionsCount === 0"
      :title="versionsCount === 0 ? '暂无历史版本' : '查看历史版本'"
      @click="$emit('open-versions')"
    >
      <History :size="16" aria-hidden="true" />
      <span>历史版本</span>
      <span class="count-tag">{{ versionsCount }}</span>
      <ChevronRight class="chev" :size="15" aria-hidden="true" />
    </button>
  </aside>
</template>

<style scoped>
.report-info { display: flex; flex-direction: column; gap: 12px; min-width: 0; }
.info-panel { background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius); box-shadow: var(--shadow-sm); }
.info-head { display: flex; align-items: center; justify-content: space-between; padding: 13px 15px 10px; border-bottom: 1px solid var(--line); }
.info-title { font-family: var(--serif); font-size: 17px; letter-spacing: 0.04em; font-weight: 600; color: var(--ink); display: flex; align-items: center; gap: 7px; margin: 0; }
.info-title::before { content: ''; width: 3px; height: 14px; background: var(--pine); border-radius: 1px; }
.info-index { font-family: var(--mono); font-size: 10px; color: var(--muted); letter-spacing: 0.08em; }
.kv { margin: 0; padding: 5px 15px 11px; }
.kv > div { display: grid; grid-template-columns: 60px minmax(0, 1fr); column-gap: 10px; align-items: baseline; padding: 6px 0; border-bottom: 1px dashed rgba(188, 181, 163, 0.38); }
.kv > div:last-child { border-bottom: 0; }
.kv dt { font-size: 11.5px; color: var(--muted); margin: 0; }
.kv dd { margin: 0; font-size: 12.5px; color: var(--ink); line-height: 1.55; word-break: break-word; }
.kv .kv-block { display: block; padding-top: 8px; }
.kv-block dt { margin-bottom: 4px; }
.patient-name { font-family: var(--serif); font-size: 16px; font-weight: 600; }
.allergy-warn { color: var(--danger); background: var(--danger-soft); padding: 3px 7px; border-radius: 2px; display: inline-block; font-weight: 600; }
.notes { border-top: 1px solid var(--line); padding: 3px 15px 14px; }
.note { padding-top: 9px; }
.note h3 { font-size: 11.5px; color: var(--muted); font-weight: 500; margin: 0 0 3px; letter-spacing: 0.03em; }
.note-sub { color: var(--line-strong); font-size: 10.5px; margin-left: 4px; }
.note p { margin: 0; font-size: 12.5px; line-height: 1.72; color: var(--ink); word-break: break-word; }
.break { word-break: break-all; }
.history-link { display: flex; align-items: center; gap: 8px; width: 100%; padding: 11px 14px; border: 1px solid var(--line); border-radius: var(--radius); background: var(--surface); color: var(--ink); font-size: 12.5px; cursor: pointer; text-align: left; transition: border-color 0.16s ease, background-color 0.16s ease; }
.history-link:hover:not(:disabled) { border-color: var(--pine); background: var(--surface-2); }
.history-link:disabled { opacity: 0.55; cursor: default; }
.history-link .count-tag { margin-left: auto; }
.history-link .chev { color: var(--muted); }
</style>
