<script setup>
import { computed, nextTick, onMounted, reactive, ref } from 'vue'
import {
  AlertTriangle, Briefcase, Building2, CalendarDays, CheckCircle2, Clock3, Eye, EyeOff,
  KeyRound, Loader2, Phone, RotateCcw, Save, ShieldCheck, UserRound,
} from 'lucide-vue-next'
import { useAuthStore } from '@/stores/auth'
import { useUiStore } from '@/stores/ui'
import PageHeader from '@/components/PageHeader.vue'
import { ROLE_OPTIONS, roleLabel } from '@/utils/constants'
import { formatDate, formatDateTime, text } from '@/utils/format'

const auth = useAuthStore()
const ui = useUiStore()

const roleDescription = computed(() => {
  const found = ROLE_OPTIONS.find((item) => item.value === auth.role)
  return found ? found.desc : ''
})

/* ---------- 基本资料 ---------- */
const profileForm = reactive({ title: '', phone: '' })
const profileBaseline = ref({ title: '', phone: '' })
const profileErrors = reactive({ title: '', phone: '' })
const profileError = ref('')
const profileBusy = ref(false)
const profileSavedAt = ref('')
const profileFormEl = ref(null)

const profileDirty = computed(() =>
  profileForm.title.trim() !== profileBaseline.value.title.trim()
  || profileForm.phone.trim() !== profileBaseline.value.phone.trim(),
)
const profileStateText = computed(() => {
  if (profileBusy.value) return '保存中…'
  if (profileDirty.value) return '有未保存的修改'
  if (profileSavedAt.value) return '已保存于 ' + formatDateTime(profileSavedAt.value)
  return '已同步'
})
const profileStateClass = computed(() => {
  if (profileDirty.value) return 'is-dirty'
  if (profileSavedAt.value) return 'is-saved'
  return 'is-idle'
})

function hydrateProfile(user) {
  const title = (user && user.title) || ''
  const phone = (user && user.phone) || ''
  profileForm.title = title
  profileForm.phone = phone
  profileBaseline.value = { title, phone }
  profileErrors.title = ''
  profileErrors.phone = ''
  profileError.value = ''
  profileSavedAt.value = ''
}

function clearProfileError(field) {
  if (field === 'title') profileErrors.title = ''
  if (field === 'phone') profileErrors.phone = ''
  profileError.value = ''
  profileSavedAt.value = ''
}

function validateProfile() {
  profileErrors.title = ''
  profileErrors.phone = ''
  profileError.value = ''
  if (profileForm.title.trim().length > 50) profileErrors.title = '职称不能超过 50 个字符。'
  if (profileForm.phone.trim().length > 20) profileErrors.phone = '联系电话不能超过 20 个字符。'
  return !profileErrors.title && !profileErrors.phone
}

function focusProfileError() {
  if (!profileFormEl.value) return
  const target = profileFormEl.value.querySelector('[aria-invalid="true"]')
  if (target && typeof target.focus === 'function') target.focus()
}

function resetProfileForm() {
  profileForm.title = profileBaseline.value.title
  profileForm.phone = profileBaseline.value.phone
  profileErrors.title = ''
  profileErrors.phone = ''
  profileError.value = ''
  profileSavedAt.value = ''
}

async function saveProfile() {
  if (profileBusy.value) return
  if (!validateProfile()) {
    await nextTick()
    focusProfileError()
    return
  }
  if (!profileDirty.value) {
    ui.info('个人资料尚未修改。')
    return
  }
  profileBusy.value = true
  try {
    const updated = await auth.updateProfile({
      title: profileForm.title.trim(),
      phone: profileForm.phone.trim(),
    })
    hydrateProfile(updated)
    profileSavedAt.value = new Date().toISOString()
    ui.success('个人资料已保存')
  } catch (err) {
    profileError.value = (err && err.message) || '个人资料保存失败，请稍后重试。'
    ui.error(profileError.value)
  } finally {
    profileBusy.value = false
  }
}

/* ---------- 登录密码 ---------- */
const passwordForm = reactive({ oldPassword: '', newPassword: '', confirmPassword: '' })
const passwordErrors = reactive({ oldPassword: '', newPassword: '', confirmPassword: '' })
const passwordError = ref('')
const passwordBusy = ref(false)
const passwordChanged = ref(false)
const showPasswords = ref(false)
const passwordFormEl = ref(null)

const passwordFilled = computed(() =>
  Boolean(passwordForm.oldPassword || passwordForm.newPassword || passwordForm.confirmPassword),
)

function clearPasswordError(field) {
  if (field && Object.prototype.hasOwnProperty.call(passwordErrors, field)) passwordErrors[field] = ''
  passwordError.value = ''
  passwordChanged.value = false
}

function validatePassword() {
  Object.keys(passwordErrors).forEach((key) => { passwordErrors[key] = '' })
  passwordError.value = ''
  const oldPw = passwordForm.oldPassword
  const newPw = passwordForm.newPassword
  const confirmPw = passwordForm.confirmPassword
  if (!oldPw) passwordErrors.oldPassword = '请输入当前密码。'
  if (!newPw) passwordErrors.newPassword = '请输入新密码。'
  else if (newPw.length < 6) passwordErrors.newPassword = '新密码长度不能少于 6 位。'
  else if (oldPw && newPw === oldPw) passwordErrors.newPassword = '新密码不能与当前密码相同。'
  if (!confirmPw) passwordErrors.confirmPassword = '请再次输入新密码。'
  else if (confirmPw !== newPw) passwordErrors.confirmPassword = '两次输入的新密码不一致。'
  return !passwordErrors.oldPassword && !passwordErrors.newPassword && !passwordErrors.confirmPassword
}

function focusPasswordError() {
  if (!passwordFormEl.value) return
  const target = passwordFormEl.value.querySelector('[aria-invalid="true"]')
  if (target && typeof target.focus === 'function') target.focus()
}

function resetPasswordForm() {
  passwordForm.oldPassword = ''
  passwordForm.newPassword = ''
  passwordForm.confirmPassword = ''
  Object.keys(passwordErrors).forEach((key) => { passwordErrors[key] = '' })
  passwordError.value = ''
  passwordChanged.value = false
}

async function changePassword() {
  if (passwordBusy.value) return
  passwordChanged.value = false
  if (!validatePassword()) {
    await nextTick()
    focusPasswordError()
    return
  }
  passwordBusy.value = true
  try {
    await auth.changePassword({
      oldPassword: passwordForm.oldPassword,
      newPassword: passwordForm.newPassword,
    })
    resetPasswordForm()
    passwordChanged.value = true
    showPasswords.value = false
    ui.success('登录密码已修改')
  } catch (err) {
    const message = (err && err.message) || '密码修改失败，请稍后重试。'
    if (message.includes('原密码')) passwordErrors.oldPassword = message
    else if (message.includes('新密码')) passwordErrors.newPassword = message
    else passwordError.value = message
    ui.error(message)
  } finally {
    passwordBusy.value = false
  }
}

function togglePasswords() {
  showPasswords.value = !showPasswords.value
}

if (auth.user) hydrateProfile(auth.user)

onMounted(async () => {
  try {
    await auth.fetchMe()
    if (!profileDirty.value && !profileBusy.value) hydrateProfile(auth.user)
  } catch (e) {
    // 登录失效由全局 401 处理；其余网络错误保留本地缓存的账号信息。
  }
})
</script>

<template>
  <div class="page profile-page">
    <PageHeader
      title="个人中心"
      description="查看账号档案与执业信息，维护职称、联系方式并管理登录密码。"
    />

    <div v-if="!auth.user" class="panel profile-loading" role="status">
      <Loader2 :size="18" class="spin" aria-hidden="true" />
      正在读取账号信息…
    </div>

    <div v-else class="profile-grid">
      <aside class="idcard" aria-label="账号档案">
        <div class="idcard-top">
          <span class="idcard-kicker">账号档案</span>
          <span class="idcard-active"><span class="idcard-dot" aria-hidden="true"></span>启用中</span>
        </div>

        <div class="idcard-avatar" aria-hidden="true">{{ auth.surname }}</div>
        <h2 class="idcard-name">{{ auth.displayName }}</h2>
        <div class="idcard-roleline">
          <span class="idcard-role">{{ roleLabel(auth.user.role) }}</span>
          <span class="idcard-username">@{{ auth.user.username }}</span>
        </div>
        <p class="idcard-desc">{{ roleDescription }}</p>

        <dl class="idcard-facts">
          <div class="idcard-fact">
            <dt><Briefcase :size="13" aria-hidden="true" /> 职称</dt>
            <dd>{{ text(auth.user.title) }}</dd>
          </div>
          <div class="idcard-fact">
            <dt><Building2 :size="13" aria-hidden="true" /> 科室</dt>
            <dd>{{ text(auth.user.department) }}</dd>
          </div>
          <div class="idcard-fact">
            <dt><Phone :size="13" aria-hidden="true" /> 联系电话</dt>
            <dd>{{ text(auth.user.phone) }}</dd>
          </div>
          <div class="idcard-fact">
            <dt><Clock3 :size="13" aria-hidden="true" /> 最近登录</dt>
            <dd>{{ auth.user.lastLoginAt ? formatDateTime(auth.user.lastLoginAt) : '—' }}</dd>
          </div>
          <div class="idcard-fact">
            <dt><CalendarDays :size="13" aria-hidden="true" /> 账号创建</dt>
            <dd>{{ formatDate(auth.user.createdAt) }}</dd>
          </div>
        </dl>

        <p class="idcard-foot">账号、用户名与角色由系统管理员维护；职称与联系电话可在右侧自行更新。</p>
      </aside>

      <div class="profile-panels">
        <section class="panel profile-panel" aria-labelledby="profile-basic-title">
          <div class="profile-panel-head">
            <div class="profile-panel-heading">
              <span class="profile-panel-icon" aria-hidden="true"><UserRound :size="17" /></span>
              <div>
                <h2 id="profile-basic-title" class="profile-panel-title">基本资料</h2>
                <p class="profile-panel-desc">职称与联系电话将用于报告署名信息及工作联系。</p>
              </div>
            </div>
            <span class="profile-state" :class="profileStateClass" role="status" aria-live="polite">
              {{ profileStateText }}
            </span>
          </div>

          <form ref="profileFormEl" class="profile-form" novalidate @submit.prevent="saveProfile">
            <div class="profile-form-grid">
              <div class="field">
                <label class="field-label" for="profile-title">
                  职称
                  <span class="field-count">{{ profileForm.title.length }}/50</span>
                </label>
                <input
                  id="profile-title"
                  v-model="profileForm.title"
                  name="title"
                  type="text"
                  class="input"
                  :class="{ 'is-invalid': profileErrors.title }"
                  maxlength="50"
                  autocomplete="organization-title"
                  placeholder="例如 主任医师、主治医师"
                  :aria-invalid="profileErrors.title ? 'true' : 'false'"
                  :aria-describedby="profileErrors.title ? 'profile-title-error' : 'profile-title-hint'"
                  @input="clearProfileError('title')"
                />
                <p v-if="profileErrors.title" id="profile-title-error" class="field-error" role="alert">{{ profileErrors.title }}</p>
                <p v-else id="profile-title-hint" class="field-hint">将展示在报告与审核记录中，留空则不显示。</p>
              </div>

              <div class="field">
                <label class="field-label" for="profile-phone">
                  联系电话
                  <span class="field-count">{{ profileForm.phone.length }}/20</span>
                </label>
                <input
                  id="profile-phone"
                  v-model="profileForm.phone"
                  name="phone"
                  type="tel"
                  class="input"
                  :class="{ 'is-invalid': profileErrors.phone }"
                  maxlength="20"
                  autocomplete="tel"
                  placeholder="选填，便于院内工作联系"
                  :aria-invalid="profileErrors.phone ? 'true' : 'false'"
                  :aria-describedby="profileErrors.phone ? 'profile-phone-error' : 'profile-phone-hint'"
                  @input="clearProfileError('phone')"
                />
                <p v-if="profileErrors.phone" id="profile-phone-error" class="field-error" role="alert">{{ profileErrors.phone }}</p>
                <p v-else id="profile-phone-hint" class="field-hint">仅用于系统内工作联系，请勿填写患者信息。</p>
              </div>
            </div>

            <div v-if="profileError" class="alert alert-danger" role="alert">
              <AlertTriangle :size="16" aria-hidden="true" />
              <span>{{ profileError }}</span>
            </div>

            <div class="profile-form-actions">
              <button type="submit" class="btn btn-primary" :disabled="profileBusy || !profileDirty">
                <Loader2 v-if="profileBusy" :size="15" class="spin" aria-hidden="true" />
                <Save v-else :size="15" aria-hidden="true" />
                {{ profileBusy ? '保存中…' : '保存资料' }}
              </button>
              <button
                type="button"
                class="btn btn-ghost"
                :disabled="profileBusy || !profileDirty"
                @click="resetProfileForm"
              >
                <RotateCcw :size="14" aria-hidden="true" />
                重置
              </button>
              <span class="profile-form-note">姓名、用户名与角色不可在此修改。</span>
            </div>
          </form>
        </section>

        <section class="panel profile-panel" aria-labelledby="profile-password-title">
          <div class="profile-panel-head">
            <div class="profile-panel-heading">
              <span class="profile-panel-icon" aria-hidden="true"><KeyRound :size="17" /></span>
              <div>
                <h2 id="profile-password-title" class="profile-panel-title">登录密码</h2>
                <p class="profile-panel-desc">定期更换登录密码，保护患者信息与报告内容安全。</p>
              </div>
            </div>
            <button
              type="button"
              class="password-visibility"
              :aria-pressed="showPasswords"
              @click="togglePasswords"
            >
              <EyeOff v-if="showPasswords" :size="15" aria-hidden="true" />
              <Eye v-else :size="15" aria-hidden="true" />
              {{ showPasswords ? '隐藏密码' : '显示密码' }}
            </button>
          </div>

          <form ref="passwordFormEl" class="profile-form" novalidate @submit.prevent="changePassword">
            <div v-if="passwordChanged" class="alert alert-ok" role="status">
              <CheckCircle2 :size="16" aria-hidden="true" />
              <span>登录密码已更新，下次登录请使用新密码。</span>
            </div>
            <div v-if="passwordError" class="alert alert-danger" role="alert">
              <AlertTriangle :size="16" aria-hidden="true" />
              <span>{{ passwordError }}</span>
            </div>

            <div class="field">
              <label class="field-label" for="password-old">当前密码 <span class="req" aria-hidden="true">*</span></label>
              <input
                id="password-old"
                v-model="passwordForm.oldPassword"
                name="oldPassword"
                :type="showPasswords ? 'text' : 'password'"
                class="input"
                :class="{ 'is-invalid': passwordErrors.oldPassword }"
                autocomplete="current-password"
                placeholder="请输入当前使用的登录密码"
                aria-required="true"
                :aria-invalid="passwordErrors.oldPassword ? 'true' : 'false'"
                :aria-describedby="passwordErrors.oldPassword ? 'password-old-error' : undefined"
                @input="clearPasswordError('oldPassword')"
              />
              <p v-if="passwordErrors.oldPassword" id="password-old-error" class="field-error" role="alert">{{ passwordErrors.oldPassword }}</p>
            </div>

            <div class="profile-password-grid">
              <div class="field">
                <label class="field-label" for="password-new">新密码 <span class="req" aria-hidden="true">*</span></label>
                <input
                  id="password-new"
                  v-model="passwordForm.newPassword"
                  name="newPassword"
                  :type="showPasswords ? 'text' : 'password'"
                  class="input"
                  :class="{ 'is-invalid': passwordErrors.newPassword }"
                  autocomplete="new-password"
                  placeholder="至少 6 位"
                  aria-required="true"
                  :aria-invalid="passwordErrors.newPassword ? 'true' : 'false'"
                  :aria-describedby="passwordErrors.newPassword ? 'password-new-error' : 'password-new-hint'"
                  @input="clearPasswordError('newPassword')"
                />
                <p v-if="passwordErrors.newPassword" id="password-new-error" class="field-error" role="alert">{{ passwordErrors.newPassword }}</p>
                <p v-else id="password-new-hint" class="field-hint">新密码长度不能少于 6 位。</p>
              </div>

              <div class="field">
                <label class="field-label" for="password-confirm">确认新密码 <span class="req" aria-hidden="true">*</span></label>
                <input
                  id="password-confirm"
                  v-model="passwordForm.confirmPassword"
                  name="confirmPassword"
                  :type="showPasswords ? 'text' : 'password'"
                  class="input"
                  :class="{ 'is-invalid': passwordErrors.confirmPassword }"
                  autocomplete="new-password"
                  placeholder="再次输入新密码"
                  aria-required="true"
                  :aria-invalid="passwordErrors.confirmPassword ? 'true' : 'false'"
                  :aria-describedby="passwordErrors.confirmPassword ? 'password-confirm-error' : undefined"
                  @input="clearPasswordError('confirmPassword')"
                />
                <p v-if="passwordErrors.confirmPassword" id="password-confirm-error" class="field-error" role="alert">{{ passwordErrors.confirmPassword }}</p>
              </div>
            </div>

            <div class="password-tip">
              <ShieldCheck :size="15" aria-hidden="true" />
              <span>建议组合使用字母、数字与符号，并避免与其他系统共用同一密码。</span>
            </div>

            <div class="profile-form-actions">
              <button type="submit" class="btn btn-primary" :disabled="passwordBusy">
                <Loader2 v-if="passwordBusy" :size="15" class="spin" aria-hidden="true" />
                <KeyRound v-else :size="15" aria-hidden="true" />
                {{ passwordBusy ? '更新中…' : '更新密码' }}
              </button>
              <button
                type="button"
                class="btn btn-ghost"
                :disabled="passwordBusy || !passwordFilled"
                @click="resetPasswordForm"
              >
                清空
              </button>
              <span class="profile-form-note">修改成功后，当前登录状态仍然有效。</span>
            </div>
          </form>
        </section>
      </div>
    </div>
  </div>
</template>

<style scoped>
.profile-page { max-width: 1240px; }

.profile-grid {
  display: grid; grid-template-columns: 300px minmax(0, 1fr);
  gap: 16px; align-items: start;
}
.profile-panels { display: flex; flex-direction: column; gap: 16px; min-width: 0; }

.profile-loading { display: flex; align-items: center; justify-content: center; gap: 8px; padding: 44px 20px; color: var(--muted); font-size: 13px; }

/* ---------- 账号档案卡 ---------- */
.idcard {
  position: sticky; top: 76px; overflow: hidden;
  background: var(--sidebar); color: #EDE9DD; border: 1px solid #263A33;
  border-top: 3px solid #B5966B; border-radius: var(--radius);
  padding: 18px 20px 20px; box-shadow: var(--shadow-md);
}
.idcard-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 20px; }
.idcard-kicker { font-size: 11px; letter-spacing: 0.12em; color: rgba(237, 233, 221, 0.56); }
.idcard-active { display: inline-flex; align-items: center; gap: 5px; font-size: 11px; color: #A9CBBD; }
.idcard-dot { width: 5px; height: 5px; border-radius: 50%; background: #7FB8A2; flex-shrink: 0; }
.idcard-avatar {
  width: 62px; height: 62px; display: grid; place-items: center; margin-bottom: 14px;
  border: 1px solid rgba(237, 233, 221, 0.28); border-radius: 4px;
  background: rgba(237, 233, 221, 0.07); color: #F5F1E4;
  font-family: var(--serif); font-size: 30px; font-weight: 600; line-height: 1;
}
.idcard-name { margin: 0 0 8px; font-family: var(--serif); font-size: 27px; font-weight: 600; letter-spacing: 0.02em; color: #F7F4E9; line-height: 1.25; }
.idcard-roleline { display: flex; align-items: center; flex-wrap: wrap; gap: 7px; }
.idcard-role {
  display: inline-flex; align-items: center; padding: 1px 7px; border-radius: 2px;
  border: 1px solid rgba(213, 187, 150, 0.38); background: rgba(213, 187, 150, 0.1);
  color: #DCC7A6; font-size: 11.5px; line-height: 1.7;
}
.idcard-username { font-family: var(--mono); font-size: 11.5px; color: rgba(237, 233, 221, 0.55); }
.idcard-desc { margin: 12px 0 18px; font-size: 12px; line-height: 1.75; color: rgba(237, 233, 221, 0.62); }
.idcard-facts { margin: 0; padding: 0; border-top: 1px solid rgba(237, 233, 221, 0.13); }
.idcard-fact {
  display: flex; align-items: flex-start; justify-content: space-between; gap: 12px;
  padding: 9px 0; border-bottom: 1px solid rgba(237, 233, 221, 0.1);
}
.idcard-fact dt { display: inline-flex; align-items: center; gap: 5px; font-size: 11.5px; color: rgba(237, 233, 221, 0.5); white-space: nowrap; }
.idcard-fact dd { margin: 0; font-size: 12.5px; color: rgba(245, 241, 232, 0.88); text-align: right; line-height: 1.55; word-break: break-word; }
.idcard-foot { margin: 15px 0 0; padding-top: 12px; border-top: 1px solid rgba(237, 233, 221, 0.13); font-size: 11px; line-height: 1.75; color: rgba(237, 233, 221, 0.42); }

/* ---------- 表单面板 ---------- */
.profile-panel { overflow: hidden; }
.profile-panel-head {
  display: flex; align-items: flex-start; justify-content: space-between; gap: 14px; flex-wrap: wrap;
  padding: 17px 20px 14px; border-bottom: 1px solid var(--line);
}
.profile-panel-heading { display: flex; align-items: flex-start; gap: 10px; }
.profile-panel-icon {
  width: 32px; height: 32px; flex: 0 0 32px; display: grid; place-items: center;
  border: 1px solid var(--line); border-radius: 3px; background: var(--surface-2); color: var(--pine);
}
.profile-panel-title { margin: 0; font-family: var(--serif); font-size: 18px; font-weight: 600; color: var(--ink); line-height: 1.3; }
.profile-panel-desc { margin: 4px 0 0; font-size: 12px; line-height: 1.65; color: var(--muted); }
.profile-state { font-size: 11.5px; color: var(--muted); white-space: nowrap; padding-top: 7px; }
.profile-state.is-dirty { color: var(--amber); }
.profile-state.is-saved { color: var(--ok); }
.profile-state.is-idle { color: var(--muted); }

.profile-form { display: flex; flex-direction: column; gap: 14px; padding: 17px 20px 19px; }
.profile-form-grid, .profile-password-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 14px 16px; }
.field-count { float: right; font-size: 10.5px; font-weight: 400; color: var(--muted); font-variant-numeric: tabular-nums; }
.req { color: var(--danger); margin-left: 1px; }
.input.is-invalid { border-color: var(--danger); }
.input.is-invalid:focus { outline-color: var(--danger); }
.profile-form .field-hint { line-height: 1.6; }

.profile-form-actions { display: flex; align-items: center; flex-wrap: wrap; gap: 8px; padding-top: 2px; }
.profile-form-note { margin-left: auto; font-size: 11.5px; color: var(--muted); line-height: 1.6; }

.password-visibility {
  display: inline-flex; align-items: center; gap: 5px; margin-top: 5px; padding: 4px 7px;
  border: 0; border-radius: 2px; background: transparent; color: var(--ink-2); font-size: 11.5px;
}
.password-visibility:hover { background: var(--paper-2); color: var(--ink); }
.password-visibility:focus-visible { outline: 2px solid var(--pine); outline-offset: 1px; }

.password-tip {
  display: flex; align-items: flex-start; gap: 7px; padding: 9px 11px;
  border-left: 2px solid var(--line-strong); background: var(--surface-2);
  font-size: 11.5px; line-height: 1.65; color: var(--ink-2);
}
.password-tip svg { flex-shrink: 0; margin-top: 2px; color: var(--pine); }

@media (max-width: 1040px) {
  .profile-grid { grid-template-columns: 1fr; }
  .idcard { position: static; }
  .idcard-facts { display: grid; grid-template-columns: 1fr 1fr; column-gap: 26px; }
  .idcard-desc { max-width: 520px; }
}
@media (max-width: 680px) {
  .profile-form-grid, .profile-password-grid { grid-template-columns: 1fr; }
  .profile-form-note { margin-left: 0; width: 100%; }
  .idcard-facts { grid-template-columns: 1fr; }
  .profile-panel-head { padding: 15px 16px 13px; }
  .profile-form { padding: 15px 16px 17px; }
}
</style>
