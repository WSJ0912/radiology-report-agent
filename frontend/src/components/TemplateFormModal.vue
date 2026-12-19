<script setup>
import { nextTick, reactive, ref, watch } from 'vue'
import { Loader2, Save } from 'lucide-vue-next'
import Modal from '@/components/Modal.vue'
import { MODALITIES, BODY_PARTS } from '@/utils/constants'

const props = defineProps({
  open: { type: Boolean, default: false },
  template: { type: Object, default: null },
  busy: { type: Boolean, default: false },
  error: { type: String, default: '' },
})
const emit = defineEmits(['close', 'submit', 'clear-error'])

const isEdit = ref(false)
const form = reactive({
  name: '',
  modality: 'CT',
  bodyPart: '',
  examItem: '',
  description: '',
  findingsTemplate: '',
  impressionTemplate: '',
  recommendationTemplate: '',
  isActive: true,
})
const errors = reactive({})
const fieldOrder = ['name', 'modality', 'bodyPart', 'examItem', 'description', 'findingsTemplate', 'impressionTemplate', 'recommendationTemplate']

function clearErrors() {
  for (const key of Object.keys(errors)) delete errors[key]
}

function hydrate() {
  const t = props.template
  clearErrors()
  isEdit.value = !!(t && t.id)
  form.name = t ? t.name || '' : ''
  form.modality = t ? t.modality || 'CT' : 'CT'
  form.bodyPart = t ? t.bodyPart || '' : ''
  form.examItem = t ? t.examItem || '' : ''
  form.description = t ? t.description || '' : ''
  form.findingsTemplate = t ? t.findingsTemplate || '' : ''
  form.impressionTemplate = t ? t.impressionTemplate || '' : ''
  form.recommendationTemplate = t ? t.recommendationTemplate || '' : ''
  form.isActive = t ? !(t.isActive === false || t.isActive === 0) : true
}

watch(() => props.open, (open) => {
  if (open) {
    hydrate()
    emit('clear-error')
  }
})

function clearField(key) {
  if (errors[key]) delete errors[key]
  if (props.error) emit('clear-error')
}

function validate() {
  clearErrors()
  const name = form.name.trim()
  if (!name) errors.name = '请填写模板名称。'
  else if (name.length > 100) errors.name = '模板名称不能超过 100 个字。'
  if (!form.modality) errors.modality = '请选择检查模态。'
  else if (!MODALITIES.includes(form.modality)) errors.modality = '请选择有效的检查模态。'
  if (!form.bodyPart) errors.bodyPart = '请选择检查部位。'
  else if (!BODY_PARTS.includes(form.bodyPart)) errors.bodyPart = '请选择有效的检查部位。'
  if (form.examItem.trim().length > 100) errors.examItem = '检查项目不能超过 100 个字。'
  if (form.description.trim().length > 500) errors.description = '模板说明不能超过 500 个字。'
  if (!form.findingsTemplate.trim()) errors.findingsTemplate = '请填写影像所见模板。'
  else if (form.findingsTemplate.length > 60000) errors.findingsTemplate = '影像所见模板不能超过 60000 个字。'
  if (!form.impressionTemplate.trim()) errors.impressionTemplate = '请填写诊断意见模板。'
  else if (form.impressionTemplate.length > 60000) errors.impressionTemplate = '诊断意见模板不能超过 60000 个字。'
  if (form.recommendationTemplate.length > 60000) errors.recommendationTemplate = '建议模板不能超过 60000 个字。'
  const first = fieldOrder.find((key) => errors[key])
  if (first) {
    nextTick(() => {
      const el = document.getElementById('tpl-' + first)
      if (el && typeof el.focus === 'function') el.focus()
    })
    return false
  }
  return true
}

function handleSubmit() {
  if (props.busy) return
  if (!validate()) return
  emit('submit', {
    name: form.name.trim(),
    modality: form.modality,
    bodyPart: form.bodyPart,
    examItem: form.examItem.trim(),
    description: form.description.trim(),
    findingsTemplate: form.findingsTemplate.trim(),
    impressionTemplate: form.impressionTemplate.trim(),
    recommendationTemplate: form.recommendationTemplate.trim(),
    isActive: form.isActive,
  })
}

function close() {
  if (props.busy) return
  emit('close')
}
</script>

<template>
  <Modal
    :open="open"
    :title="isEdit ? '编辑报告模板' : '新建报告模板'"
    subtitle="设定模板的名称、适用范围与正文。医师在报告工作台使用 AI 生成时可按模态选用。"
    width="760px"
    :busy="busy"
    @close="close"
  >
    <form id="template-form" class="tpl-form" novalidate @submit.prevent="handleSubmit">
      <div v-if="error" class="alert alert-danger tpl-form-alert" role="alert">
        <span>{{ error }}</span>
      </div>

      <section class="tpl-form-section" aria-labelledby="tpl-basic-title">
        <div class="tpl-section-head">
          <h3 id="tpl-basic-title">基本信息</h3>
          <span>用于检索、归类与在报告工作台匹配模板。</span>
        </div>
        <div class="tpl-form-grid">
          <div class="field tpl-span-2">
            <label class="field-label" for="tpl-name">模板名称 <span class="req">*</span></label>
            <input
              id="tpl-name"
              v-model="form.name"
              class="input"
              :class="{ 'is-invalid': errors.name }"
              type="text"
              maxlength="100"
              autocomplete="off"
              placeholder="例如：胸部 CT 平扫常规模板"
              :aria-invalid="!!errors.name"
              aria-describedby="tpl-name-error"
              @input="clearField('name')"
            />
            <p v-if="errors.name" id="tpl-name-error" class="field-error">{{ errors.name }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="tpl-modality">检查模态 <span class="req">*</span></label>
            <select
              id="tpl-modality"
              v-model="form.modality"
              class="select"
              :class="{ 'is-invalid': errors.modality }"
              :aria-invalid="!!errors.modality"
              @change="clearField('modality')"
            >
              <option v-for="m in MODALITIES" :key="m" :value="m">{{ m }}</option>
            </select>
            <p v-if="errors.modality" class="field-error">{{ errors.modality }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="tpl-bodyPart">检查部位 <span class="req">*</span></label>
            <select
              id="tpl-bodyPart"
              v-model="form.bodyPart"
              class="select"
              :class="{ 'is-invalid': errors.bodyPart }"
              :aria-invalid="!!errors.bodyPart"
              @change="clearField('bodyPart')"
            >
              <option value="" disabled>请选择检查部位</option>
              <option v-for="part in BODY_PARTS" :key="part" :value="part">{{ part }}</option>
            </select>
            <p v-if="errors.bodyPart" class="field-error">{{ errors.bodyPart }}</p>
          </div>

          <div class="field tpl-span-2">
            <label class="field-label" for="tpl-examItem">检查项目 <span class="opt">选填</span></label>
            <input
              id="tpl-examItem"
              v-model="form.examItem"
              class="input"
              :class="{ 'is-invalid': errors.examItem }"
              type="text"
              maxlength="100"
              autocomplete="off"
              placeholder="例如：胸部 CT 平扫"
              @input="clearField('examItem')"
            />
            <p v-if="errors.examItem" class="field-error">{{ errors.examItem }}</p>
          </div>

          <div class="field tpl-span-2">
            <div class="tpl-label-row">
              <label class="field-label" for="tpl-description">模板说明 <span class="opt">选填</span></label>
              <span class="field-hint">{{ form.description.length }} / 500</span>
            </div>
            <textarea
              id="tpl-description"
              v-model="form.description"
              class="textarea"
              :class="{ 'is-invalid': errors.description }"
              rows="2"
              maxlength="500"
              placeholder="简要说明该模板的适用场景与书写要点"
              @input="clearField('description')"
            ></textarea>
            <p v-if="errors.description" class="field-error">{{ errors.description }}</p>
          </div>
        </div>
      </section>

      <section class="tpl-form-section" aria-labelledby="tpl-content-title">
        <div class="tpl-section-head">
          <h3 id="tpl-content-title">模板正文</h3>
          <span>影像所见与诊断意见为必填，建议模板可以留空。</span>
        </div>
        <div class="tpl-form-stack">
          <div class="field">
            <label class="field-label" for="tpl-findingsTemplate">影像所见模板 <span class="req">*</span></label>
            <textarea
              id="tpl-findingsTemplate"
              v-model="form.findingsTemplate"
              class="textarea tpl-body-textarea"
              :class="{ 'is-invalid': errors.findingsTemplate }"
              rows="5"
              placeholder="例如：双肺纹理清晰，肺野内未见明确实变及结节影……"
              :aria-invalid="!!errors.findingsTemplate"
              @input="clearField('findingsTemplate')"
            ></textarea>
            <p v-if="errors.findingsTemplate" class="field-error">{{ errors.findingsTemplate }}</p>
          </div>
          <div class="field">
            <label class="field-label" for="tpl-impressionTemplate">诊断意见模板 <span class="req">*</span></label>
            <textarea
              id="tpl-impressionTemplate"
              v-model="form.impressionTemplate"
              class="textarea tpl-body-textarea"
              :class="{ 'is-invalid': errors.impressionTemplate }"
              rows="4"
              placeholder="例如：胸部 CT 平扫未见明确异常。"
              :aria-invalid="!!errors.impressionTemplate"
              @input="clearField('impressionTemplate')"
            ></textarea>
            <p v-if="errors.impressionTemplate" class="field-error">{{ errors.impressionTemplate }}</p>
          </div>
          <div class="field">
            <label class="field-label" for="tpl-recommendationTemplate">建议模板 <span class="opt">选填</span></label>
            <textarea
              id="tpl-recommendationTemplate"
              v-model="form.recommendationTemplate"
              class="textarea tpl-body-textarea"
              :class="{ 'is-invalid': errors.recommendationTemplate }"
              rows="2"
              placeholder="例如：建议结合临床，必要时定期复查。"
              @input="clearField('recommendationTemplate')"
            ></textarea>
            <p v-if="errors.recommendationTemplate" class="field-error">{{ errors.recommendationTemplate }}</p>
          </div>
        </div>
      </section>

      <label class="tpl-active-toggle">
        <input v-model="form.isActive" type="checkbox" @change="clearField('isActive')" />
        <span class="tpl-active-copy">
          <strong>启用此模板</strong>
          <span>停用后不会出现在报告工作台的模板选择中，历史报告不受影响。</span>
        </span>
      </label>
    </form>

    <template #footer>
      <button type="button" class="btn btn-quiet" :disabled="busy" @click="close">取消</button>
      <button type="submit" form="template-form" class="btn btn-primary" :disabled="busy">
        <Loader2 v-if="busy" :size="15" class="spin" />
        <Save v-else :size="15" />
        {{ busy ? '正在保存…' : (isEdit ? '保存修改' : '创建模板') }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.tpl-form { display: flex; flex-direction: column; gap: 18px; }
.tpl-form-alert { font-size: 13px; }
.tpl-form-section { display: flex; flex-direction: column; gap: 12px; }
.tpl-form-section + .tpl-form-section { padding-top: 16px; border-top: 1px solid var(--line); }
.tpl-section-head { display: flex; align-items: baseline; justify-content: space-between; gap: 12px; flex-wrap: wrap; }
.tpl-section-head h3 { font-size: 14px; font-weight: 600; letter-spacing: 0.02em; margin: 0; }
.tpl-section-head span { font-size: 11.5px; color: var(--muted); }
.tpl-form-grid { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 12px 14px; }
.tpl-form-stack { display: flex; flex-direction: column; gap: 12px; }
.tpl-span-2 { grid-column: span 2; }
.tpl-label-row { display: flex; align-items: center; justify-content: space-between; gap: 10px; }
.req { color: var(--danger); font-weight: 500; }
.opt { margin-left: 4px; font-size: 11px; font-weight: 400; color: var(--muted); }
.tpl-body-textarea { font-family: var(--serif); font-size: 14px; line-height: 1.8; resize: vertical; }
.tpl-active-toggle { display: flex; align-items: flex-start; gap: 9px; padding: 11px 12px; background: var(--paper); border: 1px solid var(--line); border-radius: 3px; cursor: pointer; }
.tpl-active-toggle input { margin-top: 3px; accent-color: var(--pine); }
.tpl-active-copy { display: flex; flex-direction: column; gap: 2px; }
.tpl-active-copy strong { font-size: 13px; font-weight: 600; }
.tpl-active-copy span { font-size: 11.5px; color: var(--ink-2); line-height: 1.55; }
.is-invalid { border-color: var(--danger) !important; box-shadow: 0 0 0 1px rgba(163, 58, 43, 0.18); }

@media (max-width: 600px) {
  .tpl-form-grid { grid-template-columns: 1fr; }
  .tpl-span-2 { grid-column: auto; }
}
</style>
