<script setup>
import { computed, nextTick, reactive, ref, watch } from 'vue'
import { AlertCircle, LoaderCircle } from 'lucide-vue-next'
import Modal from '@/components/Modal.vue'
import { api } from '@/api'
import { BODY_PARTS, GENDERS, MODALITIES } from '@/utils/constants'
import { localInputToDateTime, todayDateString } from '@/utils/format'
import { confirmDialog } from '@/utils/confirm'

const props = defineProps({
  open: { type: Boolean, default: false },
})
const emit = defineEmits(['close', 'created'])

function emptyForm() {
  return {
    patientName: '', gender: '', birthDate: '', phone: '', patientNo: '', allergyHistory: '',
    modality: '', bodyPart: '', examItem: '', examDate: '', room: '', device: '', urgent: false,
    assignedDoctorId: '', clinicalHistory: '', inputFindings: '', indication: '',
  }
}

const form = reactive(emptyForm())
const errors = reactive({})
const submitError = ref('')
const submitting = ref(false)
const baseline = ref('')
const doctors = ref([])
const doctorsLoading = ref(false)
const doctorsError = ref('')

const isDirty = computed(() => JSON.stringify(form) !== baseline.value)

function resetForm() {
  Object.assign(form, emptyForm())
  Object.keys(errors).forEach((key) => delete errors[key])
  submitError.value = ''
  baseline.value = JSON.stringify(form)
}

async function loadDoctors() {
  doctorsLoading.value = true
  doctorsError.value = ''
  try {
    const list = await api.users.options({ role: 'DOCTOR' })
    doctors.value = Array.isArray(list) ? list : []
  } catch (err) {
    doctorsError.value = (err && err.message) || '医师列表加载失败'
  } finally {
    doctorsLoading.value = false
  }
}

watch(() => props.open, (open) => {
  if (open) {
    resetForm()
    loadDoctors()
  }
}, { immediate: true })

function clearError(key) {
  if (errors[key]) delete errors[key]
  if (submitError.value) submitError.value = ''
}

function validate() {
  const next = {}
  if (!form.patientName.trim()) next.patientName = '请填写患者姓名'
  if (!form.gender) next.gender = '请选择患者性别'
  if (form.birthDate && form.birthDate > todayDateString()) next.birthDate = '出生日期不能晚于今天'
  if (form.phone.trim() && !/^[0-9+\-\s()]{5,20}$/.test(form.phone.trim())) next.phone = '请输入有效的联系电话'
  if (!form.modality) next.modality = '请选择检查模态'
  if (!form.bodyPart) next.bodyPart = '请选择检查部位'
  if (!form.examItem.trim()) next.examItem = '请填写检查项目'
  if (!form.examDate) next.examDate = '请选择检查时间'
  else if (Number.isNaN(new Date(form.examDate).getTime())) next.examDate = '请输入有效的检查时间'
  Object.keys(errors).forEach((key) => delete errors[key])
  Object.assign(errors, next)
  return Object.keys(next).length === 0
}

async function focusFirstInvalid() {
  await nextTick()
  const el = document.querySelector('.study-form .is-invalid')
  if (el && typeof el.focus === 'function') el.focus()
}

function buildPayload() {
  const trimmed = (value) => (value || '').trim()
  return {
    patientName: trimmed(form.patientName),
    gender: form.gender,
    birthDate: form.birthDate || undefined,
    phone: trimmed(form.phone) || undefined,
    patientNo: trimmed(form.patientNo) || undefined,
    allergyHistory: trimmed(form.allergyHistory) || undefined,
    modality: form.modality,
    bodyPart: form.bodyPart,
    examItem: trimmed(form.examItem),
    examDate: localInputToDateTime(form.examDate),
    room: trimmed(form.room) || undefined,
    device: trimmed(form.device) || undefined,
    urgent: !!form.urgent,
    assignedDoctorId: form.assignedDoctorId === '' ? null : Number(form.assignedDoctorId),
    clinicalHistory: trimmed(form.clinicalHistory) || undefined,
    inputFindings: trimmed(form.inputFindings) || undefined,
    indication: trimmed(form.indication) || undefined,
  }
}

async function submit() {
  if (submitting.value) return
  submitError.value = ''
  if (!validate()) {
    await focusFirstInvalid()
    return
  }
  submitting.value = true
  try {
    const created = await api.studies.create(buildPayload())
    emit('created', created || null)
  } catch (err) {
    submitError.value = (err && err.message) || '新建检查失败，请稍后重试'
    await nextTick()
    const panel = document.querySelector('.study-form')
    if (panel && typeof panel.scrollIntoView === 'function') panel.scrollIntoView({ block: 'start' })
  } finally {
    submitting.value = false
  }
}

async function requestClose() {
  if (submitting.value) return
  if (!isDirty.value) {
    emit('close')
    return
  }
  const ok = await confirmDialog({
    title: '放弃新建检查？',
    message: '已填写的患者与检查信息尚未保存，关闭后将丢失。',
    confirmText: '放弃填写',
    cancelText: '继续编辑',
    tone: 'danger',
  })
  if (ok) emit('close')
}
</script>

<template>
  <Modal
    :open="open"
    title="新建检查"
    subtitle="登记患者与检查信息，保存后即可进入报告书写。"
    width="780px"
    :busy="submitting"
    @close="requestClose"
  >
    <form id="study-create-form" class="study-form" novalidate @submit.prevent="submit">
      <div v-if="submitError" class="alert alert-danger alert-top" role="alert">
        <AlertCircle :size="16" />
        <span>{{ submitError }}</span>
      </div>

      <section class="form-section">
        <div class="section-head">
          <span class="section-index">01</span>
          <h3 class="section-title">患者信息</h3>
          <span class="section-note">患者编号留空时将自动生成</span>
        </div>
        <div class="form-grid">
          <div class="field">
            <label class="field-label" for="study-patientName">患者姓名 <span class="required-mark">*</span></label>
            <input
              id="study-patientName"
              v-model="form.patientName"
              class="input"
              :class="{ 'is-invalid': errors.patientName }"
              type="text"
              maxlength="40"
              autocomplete="off"
              placeholder="请输入患者姓名"
              :aria-invalid="!!errors.patientName"
              @input="clearError('patientName')"
            />
            <div v-if="errors.patientName" class="field-error" role="alert">{{ errors.patientName }}</div>
          </div>
          <div class="field">
            <span class="field-label">性别 <span class="required-mark">*</span></span>
            <div class="radio-row" role="radiogroup" aria-label="患者性别">
              <label v-for="g in GENDERS" :key="g" class="radio">
                <input v-model="form.gender" type="radio" name="study-gender" :value="g" @change="clearError('gender')" />{{ g }}
              </label>
            </div>
            <div v-if="errors.gender" class="field-error" role="alert">{{ errors.gender }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-birthDate">出生日期</label>
            <input
              id="study-birthDate"
              v-model="form.birthDate"
              class="input"
              :class="{ 'is-invalid': errors.birthDate }"
              type="date"
              :max="todayDateString()"
              @input="clearError('birthDate')"
            />
            <div v-if="errors.birthDate" class="field-error" role="alert">{{ errors.birthDate }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-phone">联系电话</label>
            <input
              id="study-phone"
              v-model="form.phone"
              class="input"
              :class="{ 'is-invalid': errors.phone }"
              type="tel"
              maxlength="20"
              autocomplete="off"
              placeholder="选填"
              @input="clearError('phone')"
            />
            <div v-if="errors.phone" class="field-error" role="alert">{{ errors.phone }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-patientNo">患者编号</label>
            <input
              id="study-patientNo"
              v-model="form.patientNo"
              class="input"
              type="text"
              maxlength="40"
              autocomplete="off"
              placeholder="留空自动生成"
            />
          </div>
          <div class="field">
            <label class="field-label" for="study-allergyHistory">过敏史</label>
            <input
              id="study-allergyHistory"
              v-model="form.allergyHistory"
              class="input"
              type="text"
              maxlength="200"
              autocomplete="off"
              placeholder="如：青霉素过敏；无"
            />
          </div>
        </div>
      </section>

      <section class="form-section">
        <div class="section-head">
          <span class="section-index">02</span>
          <h3 class="section-title">检查信息</h3>
        </div>
        <div class="form-grid">
          <div class="field">
            <label class="field-label" for="study-modality">检查模态 <span class="required-mark">*</span></label>
            <select
              id="study-modality"
              v-model="form.modality"
              class="select"
              :class="{ 'is-invalid': errors.modality }"
              :aria-invalid="!!errors.modality"
              @change="clearError('modality')"
            >
              <option value="" disabled>请选择模态</option>
              <option v-for="m in MODALITIES" :key="m" :value="m">{{ m }}</option>
            </select>
            <div v-if="errors.modality" class="field-error" role="alert">{{ errors.modality }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-bodyPart">检查部位 <span class="required-mark">*</span></label>
            <select
              id="study-bodyPart"
              v-model="form.bodyPart"
              class="select"
              :class="{ 'is-invalid': errors.bodyPart }"
              :aria-invalid="!!errors.bodyPart"
              @change="clearError('bodyPart')"
            >
              <option value="" disabled>请选择检查部位</option>
              <option v-for="part in BODY_PARTS" :key="part" :value="part">{{ part }}</option>
            </select>
            <div v-if="errors.bodyPart" class="field-error" role="alert">{{ errors.bodyPart }}</div>
          </div>
          <div class="field span-2">
            <label class="field-label" for="study-examItem">检查项目 <span class="required-mark">*</span></label>
            <input
              id="study-examItem"
              v-model="form.examItem"
              class="input"
              :class="{ 'is-invalid': errors.examItem }"
              type="text"
              maxlength="100"
              autocomplete="off"
              placeholder="如：胸部 CT 平扫"
              :aria-invalid="!!errors.examItem"
              @input="clearError('examItem')"
            />
            <div v-if="errors.examItem" class="field-error" role="alert">{{ errors.examItem }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-examDate">检查时间 <span class="required-mark">*</span></label>
            <input
              id="study-examDate"
              v-model="form.examDate"
              class="input"
              :class="{ 'is-invalid': errors.examDate }"
              type="datetime-local"
              :aria-invalid="!!errors.examDate"
              @input="clearError('examDate')"
            />
            <div v-if="errors.examDate" class="field-error" role="alert">{{ errors.examDate }}</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-doctor">书写医师</label>
            <select
              id="study-doctor"
              v-model="form.assignedDoctorId"
              class="select"
              :disabled="doctorsLoading"
            >
              <option value="">{{ doctorsLoading ? '正在加载医师…' : '默认由当前用户负责' }}</option>
              <option v-for="doc in doctors" :key="doc.id" :value="String(doc.id)">
                {{ doc.realName }} · {{ doc.title || doc.username }}
              </option>
            </select>
            <div v-if="doctorsError" class="inline-warn">
              <span>{{ doctorsError }}，可不指定医师</span>
              <button type="button" class="btn-link" @click="loadDoctors">重试</button>
            </div>
            <div v-else class="field-hint">留空则默认由当前用户负责。</div>
          </div>
          <div class="field">
            <label class="field-label" for="study-room">机房</label>
            <input id="study-room" v-model="form.room" class="input" type="text" maxlength="60" autocomplete="off" placeholder="如：CT-2 室" />
          </div>
          <div class="field">
            <label class="field-label" for="study-device">设备</label>
            <input id="study-device" v-model="form.device" class="input" type="text" maxlength="80" autocomplete="off" placeholder="如：Siemens Somatom Force" />
          </div>
          <div class="span-2 urgent-line">
            <label class="checkbox">
              <input v-model="form.urgent" type="checkbox" />
              <span>标记为加急检查</span>
            </label>
            <span class="field-hint">加急检查会在工作台与检查列表中醒目标记，请优先处理。</span>
          </div>
          <div class="field span-2">
            <label class="field-label" for="study-clinicalHistory">临床病史</label>
            <textarea id="study-clinicalHistory" v-model="form.clinicalHistory" class="textarea" rows="2" maxlength="1000" placeholder="主诉、现病史、相关检验结果等"></textarea>
          </div>
          <div class="field span-2">
            <label class="field-label" for="study-inputFindings">检查所见（供参考）</label>
            <textarea id="study-inputFindings" v-model="form.inputFindings" class="textarea" rows="2" maxlength="2000" placeholder="技师或初步检查记录的原始所见，将作为 AI 生成报告的参考依据"></textarea>
          </div>
          <div class="field span-2">
            <label class="field-label" for="study-indication">申请说明</label>
            <textarea id="study-indication" v-model="form.indication" class="textarea" rows="2" maxlength="1000" placeholder="临床申请目的、需重点关注的征象等"></textarea>
          </div>
        </div>
      </section>
    </form>

    <template #footer>
      <button type="button" class="btn btn-quiet" :disabled="submitting" @click="requestClose">取消</button>
      <button type="submit" form="study-create-form" class="btn btn-primary" :disabled="submitting">
        <LoaderCircle v-if="submitting" :size="15" class="spin" />
        {{ submitting ? '正在保存…' : '保存检查' }}
      </button>
    </template>
  </Modal>
</template>

<style scoped>
.study-form { display: flex; flex-direction: column; gap: 4px; }
.alert-top { margin-bottom: 12px; }
.form-section { padding-bottom: 16px; }
.form-section + .form-section { border-top: 1px solid var(--line); padding-top: 16px; }
.section-head { display: flex; align-items: baseline; gap: 8px; margin-bottom: 11px; flex-wrap: wrap; }
.section-index { font-family: var(--mono); font-size: 11px; color: var(--pine); letter-spacing: 0.04em; }
.section-title { font-family: var(--serif); font-size: 16.5px; font-weight: 600; letter-spacing: 0.03em; color: var(--ink); }
.section-note { margin-left: auto; font-size: 11.5px; color: var(--muted); }
.radio-row { display: flex; align-items: center; gap: 18px; height: 36px; padding: 0 2px; }
.radio-row .radio { font-size: 13px; color: var(--ink); }
.urgent-line { display: flex; align-items: center; gap: 14px; flex-wrap: wrap; padding: 9px 12px; border: 1px dashed var(--line-strong); border-radius: 3px; background: var(--surface-2); }
.urgent-line .checkbox span { font-size: 13px; color: var(--ink); font-weight: 500; }
.inline-warn { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; font-size: 11.5px; color: var(--amber); line-height: 1.5; }
.inline-warn .btn-link { font-size: 11.5px; }
</style>
