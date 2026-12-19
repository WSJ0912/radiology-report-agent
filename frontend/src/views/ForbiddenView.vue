<script setup>
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowLeft, LockKeyhole, ShieldAlert } from 'lucide-vue-next'
import { useAuthStore } from '@/stores/auth'
import { roleLabel } from '@/utils/constants'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()

const attemptedPath = computed(() => {
  const from = route.query.from
  return typeof from === 'string' && from.startsWith('/') ? from : ''
})

function goBack() {
  if (window.history.length > 1) router.back()
  else router.push({ name: 'workbench' })
}
</script>

<template>
  <div class="error-page">
    <section class="error-card" aria-labelledby="forbidden-title">
      <div class="error-code" aria-hidden="true">403</div>
      <div class="error-body">
        <p class="error-kicker"><LockKeyhole :size="14" aria-hidden="true" /> 访问受限</p>
        <h1 id="forbidden-title" class="error-title">当前账号无法访问此页面</h1>
        <p class="error-desc">
          你已登录，但当前账号的角色没有该页面的访问权限。审核中心、审计日志与用户管理仅对相应授权的账号开放。
        </p>

        <p v-if="auth.user" class="error-account">
          <span class="error-account-avatar" aria-hidden="true">{{ auth.surname }}</span>
          <span>当前账号：{{ auth.displayName }}（{{ roleLabel(auth.role) }}）</span>
        </p>

        <p v-if="attemptedPath" class="error-path">
          <span>尝试访问</span>
          <code>{{ attemptedPath }}</code>
        </p>

        <div class="error-actions">
          <router-link :to="{ name: 'workbench' }" class="btn btn-primary">
            <ArrowLeft :size="15" aria-hidden="true" />
            返回工作台
          </router-link>
          <button type="button" class="btn btn-ghost" @click="goBack">返回上一页</button>
        </div>
        <p class="error-hint">
          <ShieldAlert :size="14" aria-hidden="true" />
          如需调整权限，请联系系统管理员修改账号角色。
        </p>
      </div>
    </section>
  </div>
</template>

<style scoped>
.error-page { display: grid; place-items: center; min-height: calc(100vh - 210px); padding: 26px 0 36px; }
.error-card {
  display: grid; grid-template-columns: 168px minmax(0, 1fr); width: min(100%, 820px);
  background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius);
  box-shadow: var(--shadow-sm); overflow: hidden;
}
.error-code {
  display: flex; align-items: center; justify-content: center;
  font-family: var(--serif); font-size: 76px; font-weight: 600; letter-spacing: -0.03em;
  color: var(--pine); background: var(--surface-2);
  border-right: 1px solid var(--line); line-height: 1;
}
.error-body { padding: 30px 34px 26px; }
.error-kicker { display: inline-flex; align-items: center; gap: 5px; margin: 0 0 10px; font-size: 11.5px; color: var(--amber); letter-spacing: 0.06em; }
.error-title { margin: 0 0 10px; font-family: var(--serif); font-size: 25px; font-weight: 600; line-height: 1.35; color: var(--ink); }
.error-desc { margin: 0 0 18px; max-width: 560px; font-size: 13px; line-height: 1.8; color: var(--ink-2); }
.error-account { display: flex; align-items: center; gap: 8px; margin: 0 0 10px; font-size: 12.5px; color: var(--ink-2); }
.error-account-avatar { display: inline-grid; place-items: center; width: 23px; height: 23px; background: var(--pine-soft); color: var(--pine-deep); font-family: var(--serif); font-size: 13px; border-radius: 2px; }
.error-path { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; margin: 0 0 20px; font-size: 12px; color: var(--muted); }
.error-path code { font-family: var(--mono); font-size: 11.5px; color: var(--ink-2); background: var(--paper); border: 1px solid var(--line); border-radius: 2px; padding: 2px 7px; word-break: break-all; }
.error-actions { display: flex; flex-wrap: wrap; gap: 8px; }
.error-hint { display: flex; align-items: flex-start; gap: 6px; margin: 17px 0 0; padding-top: 13px; border-top: 1px solid var(--line); font-size: 11.5px; line-height: 1.6; color: var(--muted); }
.error-hint svg { flex-shrink: 0; margin-top: 2px; }

@media (max-width: 640px) {
  .error-page { min-height: calc(100vh - 180px); }
  .error-card { grid-template-columns: 1fr; }
  .error-code { font-size: 58px; padding: 16px 0 12px; border-right: 0; border-bottom: 1px solid var(--line); }
  .error-body { padding: 22px 20px 20px; }
  .error-title { font-size: 22px; }
}
</style>
