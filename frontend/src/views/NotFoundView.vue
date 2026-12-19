<script setup>
import { useRouter } from 'vue-router'
import { ArrowLeft, FileQuestion, Search } from 'lucide-vue-next'

const router = useRouter()

function goBack() {
  if (window.history.length > 1) router.back()
  else router.push({ name: 'workbench' })
}
</script>

<template>
  <div class="error-page">
    <section class="error-card" aria-labelledby="notfound-title">
      <div class="error-code" aria-hidden="true">404</div>
      <div class="error-body">
        <p class="error-kicker"><Search :size="14" aria-hidden="true" /> 页面未找到</p>
        <h1 id="notfound-title" class="error-title">你访问的页面不存在</h1>
        <p class="error-desc">
          地址可能输入有误，或者该页面已经移动。你可以回到工作台，或前往检查列表继续查看报告任务。
        </p>

        <div class="error-actions">
          <router-link :to="{ name: 'workbench' }" class="btn btn-primary">
            <ArrowLeft :size="15" aria-hidden="true" />
            返回工作台
          </router-link>
          <router-link :to="{ name: 'studies' }" class="btn btn-ghost">
            <FileQuestion :size="15" aria-hidden="true" />
            打开检查列表
          </router-link>
          <button type="button" class="btn btn-ghost" @click="goBack">返回上一页</button>
        </div>
        <p class="error-hint">
          如果你认为这是系统问题，请把当前地址告知管理员以便排查。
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
  color: var(--ink-2); background: var(--surface-2);
  border-right: 1px solid var(--line); line-height: 1;
}
.error-body { padding: 30px 34px 26px; }
.error-kicker { display: inline-flex; align-items: center; gap: 5px; margin: 0 0 10px; font-size: 11.5px; color: var(--muted); letter-spacing: 0.05em; }
.error-title { margin: 0 0 10px; font-family: var(--serif); font-size: 25px; font-weight: 600; line-height: 1.35; color: var(--ink); }
.error-desc { margin: 0 0 20px; max-width: 560px; font-size: 13px; line-height: 1.8; color: var(--ink-2); }
.error-actions { display: flex; flex-wrap: wrap; gap: 8px; }
.error-hint { margin: 17px 0 0; padding-top: 13px; border-top: 1px solid var(--line); font-size: 11.5px; line-height: 1.6; color: var(--muted); }

@media (max-width: 640px) {
  .error-page { min-height: calc(100vh - 180px); }
  .error-card { grid-template-columns: 1fr; }
  .error-code { font-size: 58px; padding: 16px 0 12px; border-right: 0; border-bottom: 1px solid var(--line); }
  .error-body { padding: 22px 20px 20px; }
  .error-title { font-size: 22px; }
}
</style>
