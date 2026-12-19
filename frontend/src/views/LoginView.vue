<script setup>
import { computed, nextTick, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  AlertCircle, ArrowRight, Check, ExternalLink, Eye, EyeOff, LoaderCircle, LockKeyhole, ShieldCheck, UserRound,
} from 'lucide-vue-next'
import { useAuthStore } from '@/stores/auth'
import { useUiStore } from '@/stores/ui'
import { DEFAULT_GITHUB_URL } from '@/utils/constants'

const router = useRouter()
const route = useRoute()
const auth = useAuthStore()
const ui = useUiStore()

const demoAccounts = [
  { name: '林知远', title: '主治医师', username: 'linzy', password: 'Doctor@2026', initial: '林' },
  { name: '沈明澜', title: '主任医师 · 审核', username: 'shenml', password: 'Review@2026', initial: '沈' },
  { name: '周予安', title: '住院医师', username: 'zhouya', password: 'Doctor@2026', initial: '周' },
  { name: '系统管理员', title: '审计与用户管理', username: 'admin', password: 'Admin@2026', initial: '管' },
]

const form = reactive({ username: '', password: '' })
const errors = reactive({ username: '', password: '' })
const serverError = ref('')
const loading = ref(false)
const showPassword = ref(false)
const submitRef = ref(null)
const githubUrl = DEFAULT_GITHUB_URL

const filledAccount = computed(() => demoAccounts.find((a) => a.username === form.username.trim() && a.password === form.password) || null)

function clearError(field) {
  if (field === 'username') errors.username = ''
  if (field === 'password') errors.password = ''
  serverError.value = ''
}

function validate() {
  errors.username = form.username.trim() ? '' : '请输入用户名'
  errors.password = form.password ? '' : '请输入密码'
  return !errors.username && !errors.password
}

function fillDemo(account) {
  form.username = account.username
  form.password = account.password
  errors.username = ''
  errors.password = ''
  serverError.value = ''
  nextTick(() => { if (submitRef.value) submitRef.value.focus() })
}

function togglePassword() { showPassword.value = !showPassword.value }

function safeRedirectTarget() {
  const raw = route.query.redirect
  if (typeof raw === 'string' && raw.startsWith('/') && !raw.startsWith('//') && !raw.startsWith('/login')) return raw
  return '/workbench'
}

async function onSubmit() {
  serverError.value = ''
  if (!validate() || loading.value) return
  loading.value = true
  try {
    await auth.login({ username: form.username.trim(), password: form.password })
    ui.success('登录成功，欢迎回来')
    await router.replace(safeRedirectTarget())
  } catch (err) {
    serverError.value = err && err.message ? err.message : '登录失败，请稍后重试'
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <div class="login-page">
    <section class="login-brand" aria-label="阅影 医学影像报告智能生成系统">
      <div class="brand-top">
        <div class="brand-seal" aria-hidden="true">阅</div>
        <div class="brand-top-text">
          <strong>阅影</strong>
          <span>放射科影像报告工作台</span>
        </div>
      </div>

      <div class="brand-body">
        <p class="brand-kicker"><span aria-hidden="true" />放射科 · 影像报告</p>
        <h1 class="brand-display">阅影</h1>
        <p class="brand-system">医学影像报告智能生成系统</p>
        <p class="brand-slogan">放射科医师的影像报告书写与质控工作台</p>
        <div class="brand-flow" aria-hidden="true">
          <span>检查登记</span><i />
          <span>AI 辅助草稿</span><i />
          <span>医师修订</span><i />
          <span>质控审核</span><i />
          <span>归档</span>
        </div>
      </div>

      <div class="brand-foot">
        <span>课程设计 · 轨道 B · 2026</span>
        <span class="brand-foot-mark">阅片 · 书写 · 审核</span>
      </div>

      <svg class="brand-rings" viewBox="0 0 640 640" fill="none" aria-hidden="true">
        <g stroke="#B7CFC3" stroke-width="1">
          <circle cx="320" cy="320" r="62" opacity=".16" />
          <circle cx="320" cy="320" r="96" opacity=".13" />
          <circle cx="320" cy="320" r="138" opacity=".11" />
          <circle cx="320" cy="320" r="186" opacity=".09" />
          <circle cx="320" cy="320" r="238" opacity=".07" />
          <circle cx="320" cy="320" r="294" opacity=".055" />
          <path d="M0 320H640M320 0V640" opacity=".07" />
          <path d="M174 174L466 466M466 174L174 466" opacity=".045" />
        </g>
        <circle cx="320" cy="320" r="3.5" fill="#B7CFC3" opacity=".4" />
      </svg>
    </section>

    <main class="login-main">
      <div class="login-shell">
        <header class="login-head">
          <p class="login-overline"><span aria-hidden="true" />账号登录</p>
          <h2 class="login-title">登录工作台</h2>
          <p class="login-desc">使用科室分配的账号进入</p>
        </header>

        <div v-if="serverError" class="alert alert-danger login-alert" role="alert">
          <AlertCircle :size="16" />
          <span>{{ serverError }}</span>
        </div>

        <form class="login-form" novalidate @submit.prevent="onSubmit">
          <div class="field">
            <label class="field-label" for="login-username">用户名</label>
            <div class="input-icon">
              <UserRound :size="16" :stroke-width="1.7" />
              <input
                id="login-username"
                v-model="form.username"
                class="input login-input"
                :class="{ 'is-invalid': errors.username }"
                type="text"
                name="username"
                autocomplete="username"
                placeholder="请输入用户名"
                :aria-invalid="errors.username ? 'true' : undefined"
                aria-describedby="errors.username ? 'login-username-error' : undefined"
                @input="clearError('username')"
              />
            </div>
            <p v-if="errors.username" id="login-username-error" class="field-error" role="alert">
              <AlertCircle :size="13" />{{ errors.username }}
            </p>
          </div>

          <div class="field">
            <label class="field-label" for="login-password">密码</label>
            <div class="input-icon login-password">
              <LockKeyhole :size="16" :stroke-width="1.7" />
              <input
                id="login-password"
                v-model="form.password"
                class="input login-input"
                :class="{ 'is-invalid': errors.password }"
                :type="showPassword ? 'text' : 'password'"
                name="password"
                autocomplete="current-password"
                placeholder="请输入登录密码"
                :aria-invalid="errors.password ? 'true' : undefined"
                aria-describedby="errors.password ? 'login-password-error' : undefined"
                @input="clearError('password')"
              />
              <button
                type="button"
                class="input-affix-btn login-eye"
                :aria-label="showPassword ? '隐藏密码' : '显示密码'"
                :aria-pressed="showPassword"
                @click="togglePassword"
              >
                <EyeOff v-if="showPassword" :size="16" />
                <Eye v-else :size="16" />
              </button>
            </div>
            <p v-if="errors.password" id="login-password-error" class="field-error" role="alert">
              <AlertCircle :size="13" />{{ errors.password }}
            </p>
          </div>

          <button ref="submitRef" type="submit" class="btn btn-primary btn-lg btn-block login-submit" :disabled="loading">
            <LoaderCircle v-if="loading" :size="16" class="spin" />
            <span>{{ loading ? '正在登录…' : '登录' }}</span>
            <ArrowRight v-if="!loading" :size="16" />
          </button>
        </form>

        <div class="login-note">
          <ShieldCheck :size="14" :stroke-width="1.7" />
          <span>账号由科室管理员统一分配，登录行为将记入审计日志。</span>
        </div>

        <section class="demo-block" aria-label="演示账号">
          <div class="demo-head">
            <span class="demo-title">演示账号</span>
            <span class="demo-hint">点击填入，可直接登录</span>
          </div>
          <div class="demo-list">
            <button
              v-for="account in demoAccounts"
              :key="account.username"
              type="button"
              class="demo-account"
              :class="{ active: filledAccount && filledAccount.username === account.username }"
              :aria-pressed="!!(filledAccount && filledAccount.username === account.username)"
              @click="fillDemo(account)"
            >
              <span class="demo-avatar" aria-hidden="true">{{ account.initial }}</span>
              <span class="demo-main">
                <span class="demo-name">{{ account.name }}<span class="demo-role">{{ account.title }}</span></span>
                <span class="demo-cred"><span class="mono">{{ account.username }}</span><span class="demo-sep">/</span><span class="mono">{{ account.password }}</span></span>
              </span>
              <span class="demo-action"><Check v-if="filledAccount && filledAccount.username === account.username" :size="13" />{{ filledAccount && filledAccount.username === account.username ? '已填入' : '填入' }}</span>
            </button>
          </div>
        </section>

        <footer class="login-foot">
          <span class="login-disclaimer">本系统为教学演示，不用于临床诊断</span>
          <a :href="githubUrl" target="_blank" rel="noopener noreferrer" class="login-github">
            <ExternalLink :size="13" />GitHub 源码
          </a>
        </footer>
      </div>
    </main>
  </div>
</template>

<style scoped>
.login-page { min-height: 100vh; display: grid; grid-template-columns: minmax(380px, 46%) minmax(0, 1fr); }

.login-brand {
  position: relative; isolation: isolate; overflow: hidden;
  display: flex; flex-direction: column;
  padding: 38px 52px 30px; color: var(--sidebar-text);
  background: radial-gradient(720px 560px at 76% 16%, #284C42 0%, rgba(40, 76, 66, 0) 70%), linear-gradient(168deg, #1B2F29 0%, #101C18 100%);
}
.login-brand::before {
  content: ""; position: absolute; inset: auto 0 0 0; height: 46%; z-index: -1;
  background-image: linear-gradient(to bottom, transparent 0 39px, rgba(220, 231, 225, 0.045) 39px 40px);
  -webkit-mask-image: linear-gradient(to top, rgba(0, 0, 0, 0.9), transparent);
  mask-image: linear-gradient(to top, rgba(0, 0, 0, 0.9), transparent);
  pointer-events: none;
}
.brand-top { display: flex; align-items: center; gap: 12px; position: relative; z-index: 2; }
.brand-seal {
  width: 44px; height: 44px; display: grid; place-items: center; flex-shrink: 0;
  border: 1px solid rgba(220, 231, 225, 0.42); border-radius: 3px;
  box-shadow: inset 0 0 0 3px #1B2F29, inset 0 0 0 4px rgba(220, 231, 225, 0.22);
  font-family: var(--serif); font-size: 24px; line-height: 1; color: #F2EFE4;
}
.brand-top-text { display: flex; flex-direction: column; gap: 2px; }
.brand-top-text strong { font-family: var(--serif); font-size: 16px; font-weight: 600; letter-spacing: 0.12em; color: #F2EFE4; }
.brand-top-text span { font-size: 11px; letter-spacing: 0.09em; color: rgba(220, 231, 225, 0.56); }

.brand-body { position: relative; z-index: 2; margin: auto 0; padding: 30px 0 34px; }
.brand-kicker { display: flex; align-items: center; gap: 10px; font-size: 12px; letter-spacing: 0.22em; color: #A7C0B4; }
.brand-kicker span { width: 26px; height: 1px; background: rgba(167, 192, 180, 0.6); }
.brand-display {
  margin-top: 16px; font-family: var(--serif); font-weight: 500;
  font-size: clamp(66px, 7vw, 92px); line-height: 1; letter-spacing: 0.1em; color: #F3F0E4;
}
.brand-system { margin-top: 20px; font-family: var(--serif); font-size: clamp(20px, 2.1vw, 25px); letter-spacing: 0.08em; color: #E2E9E2; }
.brand-slogan { margin-top: 12px; font-size: 13.5px; letter-spacing: 0.04em; color: rgba(220, 231, 225, 0.66); line-height: 1.8; }
.brand-flow { display: flex; align-items: center; flex-wrap: wrap; gap: 8px; margin-top: 40px; font-size: 12px; color: rgba(220, 231, 225, 0.6); letter-spacing: 0.03em; }
.brand-flow i { display: block; width: 18px; height: 1px; background: rgba(220, 231, 225, 0.22); }

.brand-foot { position: relative; z-index: 2; display: flex; justify-content: space-between; align-items: center; gap: 14px; flex-wrap: wrap; font-size: 11.5px; letter-spacing: 0.06em; color: rgba(220, 231, 225, 0.42); }
.brand-foot-mark { letter-spacing: 0.16em; }
.brand-rings { position: absolute; z-index: 0; right: -190px; bottom: -220px; width: 620px; height: 620px; pointer-events: none; }

.login-main { display: flex; justify-content: center; padding: 34px 40px 26px; min-width: 0; }
.login-shell { width: 100%; max-width: 404px; display: flex; flex-direction: column; justify-content: center; }
.login-head { margin-bottom: 22px; }
.login-overline { display: flex; align-items: center; gap: 8px; font-size: 11.5px; letter-spacing: 0.16em; color: var(--pine); }
.login-overline span { width: 18px; height: 1px; background: var(--pine); opacity: 0.55; }
.login-title { margin-top: 9px; font-size: 32px; letter-spacing: 0.04em; color: var(--ink); }
.login-desc { margin-top: 7px; font-size: 13px; color: var(--ink-2); }
.login-alert { margin-bottom: 14px; }
.login-form { display: flex; flex-direction: column; gap: 15px; }
.login-input { height: 42px; background: rgba(251, 250, 246, 0.8); padding-left: 34px; }
.login-password .login-input { padding-right: 38px; }
.login-eye { width: 32px; height: 32px; }
.login-submit { margin-top: 5px; height: 44px; letter-spacing: 0.08em; }
.login-submit svg:last-child { margin-left: 2px; }
.login-note { display: flex; align-items: flex-start; gap: 6px; margin-top: 12px; font-size: 11.5px; color: var(--muted); line-height: 1.6; }
.login-note svg { flex-shrink: 0; margin-top: 2px; color: var(--pine); opacity: 0.8; }

.demo-block { margin-top: 24px; border-top: 1px solid var(--line); padding-top: 16px; }
.demo-head { display: flex; align-items: baseline; justify-content: space-between; gap: 10px; margin-bottom: 8px; }
.demo-title { font-size: 12px; font-weight: 600; letter-spacing: 0.08em; color: var(--ink-2); }
.demo-hint { font-size: 11px; color: var(--muted); }
.demo-list { display: flex; flex-direction: column; gap: 5px; }
.demo-account {
  display: flex; align-items: center; gap: 10px; width: 100%; text-align: left;
  padding: 7px 9px; border: 1px solid transparent; border-radius: 3px; background: transparent;
  transition: background-color 0.14s ease, border-color 0.14s ease;
}
.demo-account:hover { background: rgba(251, 250, 246, 0.85); border-color: var(--line); }
.demo-account.active { background: var(--pine-soft); border-color: #A8C5B9; }
.demo-avatar { width: 28px; height: 28px; border-radius: 50%; flex-shrink: 0; display: grid; place-items: center; background: var(--paper-2); color: var(--ink-2); font-family: var(--serif); font-size: 13px; }
.demo-account.active .demo-avatar { background: var(--pine); color: #F7F4EA; }
.demo-main { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px; }
.demo-name { font-size: 12.5px; color: var(--ink); font-weight: 500; display: flex; align-items: center; gap: 6px; }
.demo-role { font-size: 11px; font-weight: 400; color: var(--muted); }
.demo-cred { font-size: 11px; color: var(--muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.demo-sep { margin: 0 5px; opacity: 0.55; }
.demo-action { flex-shrink: 0; display: inline-flex; align-items: center; gap: 3px; font-size: 11px; color: var(--pine); opacity: 0.75; }
.demo-account.active .demo-action { opacity: 1; font-weight: 500; }

.login-foot { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 8px 14px; margin-top: 24px; padding-top: 14px; border-top: 1px solid var(--line); font-size: 11.5px; color: var(--muted); }
.login-disclaimer { letter-spacing: 0.02em; }
.login-github { display: inline-flex; align-items: center; gap: 4px; color: var(--ink-2); font-size: 11.5px; }
.login-github:hover { color: var(--pine); text-decoration: underline; }

@media (max-width: 1080px) {
  .login-brand { padding-left: 36px; padding-right: 36px; }
  .login-main { padding-left: 28px; padding-right: 28px; }
}
@media (max-width: 900px) {
  .login-page { grid-template-columns: 1fr; min-height: 100vh; }
  .login-brand { padding: 22px 26px 24px; min-height: 0; }
  .brand-top { display: none; }
  .brand-body { margin: 0; padding: 4px 0 0; }
  .brand-display { font-size: 44px; margin-top: 10px; display: inline-block; }
  .brand-system { margin-top: 8px; font-size: 17px; display: inline-block; margin-left: 12px; }
  .brand-slogan { margin-top: 6px; font-size: 12.5px; }
  .brand-flow { display: none; }
  .brand-kicker { display: none; }
  .brand-rings { width: 380px; height: 380px; right: -140px; bottom: -190px; }
  .brand-foot { margin-top: 16px; }
  .login-main { padding: 26px 26px 30px; }
  .login-shell { max-width: 460px; }
}
@media (max-width: 520px) {
  .login-brand { padding: 16px 20px 18px; }
  .brand-foot-mark { display: none; }
  .login-main { padding: 22px 20px 26px; }
  .login-title { font-size: 28px; }
  .demo-account { padding-left: 5px; padding-right: 5px; }
}
</style>
