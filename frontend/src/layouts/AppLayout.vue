<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import {
  LayoutDashboard, ClipboardList, FileCheck2, NotebookPen, ChartNoAxesColumn,
  FileSearch, Users, UserRound, LogOut, ChevronDown, Menu, X, SlidersHorizontal,
} from 'lucide-vue-next'
import AiSettingsModal from '@/components/AiSettingsModal.vue'
import { useAuthStore } from '@/stores/auth'
import { useSystemStore } from '@/stores/system'
import { useUiStore } from '@/stores/ui'
import { confirmDialog } from '@/utils/confirm'
import { roleLabel } from '@/utils/constants'
import { formatLongDate } from '@/utils/format'
import {
  useStudyFilterStore, useReviewFilterStore, useTemplateFilterStore,
  useAuditFilterStore, useUserFilterStore,
} from '@/stores/filters'

const route = useRoute()
const router = useRouter()
const auth = useAuthStore()
const system = useSystemStore()
const ui = useUiStore()

const sidebarOpen = ref(false)
const userMenuOpen = ref(false)
const userMenuRef = ref(null)
const loggingOut = ref(false)
const aiSettingsOpen = ref(false)
const todayText = formatLongDate(new Date())

const navGroups = computed(() => {
  const work = [
    { name: 'workbench', label: '工作台', icon: LayoutDashboard },
    { name: 'studies', label: '检查列表', icon: ClipboardList },
  ]
  if (auth.canReview) work.push({ name: 'reviews', label: '审核中心', icon: FileCheck2 })
  work.push({ name: 'templates', label: '报告模板', icon: NotebookPen })

  const manage = [{ name: 'analytics', label: '质控分析', icon: ChartNoAxesColumn }]
  if (auth.isAdmin) {
    manage.push({ name: 'audit', label: '审计日志', icon: FileSearch })
    manage.push({ name: 'users', label: '用户管理', icon: Users })
  }

  return [
    { label: '阅片工作', items: work },
    { label: '质量与管理', items: manage },
    { label: '我的', items: [{ name: 'profile', label: '个人中心', icon: UserRound }] },
  ]
})

const crumbs = computed(() => {
  if (route.name === 'report') {
    return [{ label: '检查列表', to: { name: 'studies' } }, { label: '报告工作台' }]
  }
  if (route.name === 'forbidden') return [{ label: '无权限访问' }]
  if (route.name === 'not-found') return [{ label: '页面未找到' }]
  return [{ label: route.meta.title || '工作台' }]
})

const aiTitle = computed(() => {
  const s = system.aiStatus
  if (!s) return 'AI 引擎状态检测中 · 点击打开模型与推理设置'
  const parts = []
  if (s.provider) parts.push(s.provider)
  if (s.model) parts.push(s.model)
  if (s.note) parts.push(s.note)
  return (parts.join(' · ') || 'AI 引擎状态') + ' · 点击打开模型与推理设置'
})

function openAiSettings() {
  userMenuOpen.value = false
  sidebarOpen.value = false
  aiSettingsOpen.value = true
}

function isActive(name) {
  if (route.name === name) return true
  return name === 'studies' && route.name === 'report'
}

function handleDocumentClick(event) {
  if (userMenuRef.value && !userMenuRef.value.contains(event.target)) {
    userMenuOpen.value = false
  }
}

function handleKeydown(event) {
  if (event.key === 'Escape') {
    userMenuOpen.value = false
    sidebarOpen.value = false
  }
}

async function handleLogout() {
  userMenuOpen.value = false
  const ok = await confirmDialog({
    title: '退出登录？',
    message: '退出后需要重新输入账号密码才能进入工作台。',
    confirmText: '退出登录',
    cancelText: '取消',
    tone: 'primary',
  })
  if (!ok) return
  loggingOut.value = true
  try {
    await auth.logout()
    useStudyFilterStore().$reset()
    useReviewFilterStore().$reset()
    useTemplateFilterStore().$reset()
    useAuditFilterStore().$reset()
    useUserFilterStore().$reset()
    await router.replace({ name: 'login' })
    ui.success('已退出登录')
  } finally {
    loggingOut.value = false
  }
}

watch(() => route.fullPath, () => {
  sidebarOpen.value = false
  userMenuOpen.value = false
  aiSettingsOpen.value = false
})

onMounted(() => {
  document.addEventListener('click', handleDocumentClick)
  document.addEventListener('keydown', handleKeydown)
  system.load()
})

onBeforeUnmount(() => {
  document.removeEventListener('click', handleDocumentClick)
  document.removeEventListener('keydown', handleKeydown)
})
</script>

<template>
  <div class="app-shell">
    <aside class="sidebar" :class="{ open: sidebarOpen }" aria-label="主导航">
      <div class="brand">
        <div class="brand-seal" aria-hidden="true">阅</div>
        <div class="brand-text">
          <div class="brand-name">阅影</div>
          <div class="brand-sub">医学影像报告系统</div>
        </div>
        <button type="button" class="sidebar-close" aria-label="关闭导航菜单" @click="sidebarOpen = false">
          <X :size="18" />
        </button>
      </div>

      <nav class="nav">
        <div v-for="(group, gi) in navGroups" :key="group.label" class="nav-group" :class="{ separated: gi > 0 }">
          <div class="nav-label">{{ group.label }}</div>
          <RouterLink
            v-for="item in group.items"
            :key="item.name"
            :to="{ name: item.name }"
            class="nav-item"
            :class="{ active: isActive(item.name) }"
            :aria-current="isActive(item.name) ? 'page' : undefined"
          >
            <component :is="item.icon" :size="17" :stroke-width="1.7" class="nav-icon" />
            <span class="nav-text">{{ item.label }}</span>
          </RouterLink>
        </div>
      </nav>

      <div class="sidebar-note">教学演示系统 · 不用于临床诊断</div>

      <div ref="userMenuRef" class="sidebar-foot">
        <button
          type="button"
          class="user-block"
          :aria-expanded="userMenuOpen"
          aria-haspopup="menu"
          aria-label="打开账号菜单"
          @click="userMenuOpen = !userMenuOpen"
        >
          <span class="avatar" aria-hidden="true">{{ auth.surname }}</span>
          <span class="user-text">
            <span class="user-name">{{ auth.displayName }}</span>
            <span class="user-role">{{ roleLabel(auth.role) }}</span>
          </span>
          <ChevronDown :size="15" class="user-chev" :class="{ open: userMenuOpen }" />
        </button>

        <Transition name="menu">
          <div v-if="userMenuOpen" class="user-menu" role="menu">
            <div class="user-menu-head">
              <div class="user-menu-name">{{ auth.displayName }}</div>
              <div class="user-menu-sub">@{{ auth.user?.username }} · {{ roleLabel(auth.role) }}</div>
            </div>
            <button type="button" class="user-menu-item" role="menuitem" @click="openAiSettings">
              <SlidersHorizontal :size="15" /> 模型与推理设置
            </button>
            <RouterLink :to="{ name: 'profile' }" class="user-menu-item" role="menuitem" @click="userMenuOpen = false">
              <UserRound :size="15" /> 个人中心
            </RouterLink>
            <button type="button" class="user-menu-item danger" role="menuitem" :disabled="loggingOut" @click="handleLogout">
              <LogOut :size="15" /> {{ loggingOut ? '正在退出…' : '退出登录' }}
            </button>
          </div>
        </Transition>
      </div>
    </aside>

    <div v-if="sidebarOpen" class="sidebar-backdrop" aria-hidden="true" @click="sidebarOpen = false" />

    <div class="app-main">
      <header class="topbar">
        <div class="topbar-left">
          <button type="button" class="mobile-menu-btn" aria-label="打开导航菜单" @click="sidebarOpen = true">
            <Menu :size="20" />
          </button>
          <nav class="crumbs" aria-label="面包屑">
            <span class="crumb-root">阅影</span>
            <span class="crumb-sep" aria-hidden="true">/</span>
            <template v-for="(crumb, i) in crumbs" :key="i">
              <RouterLink v-if="crumb.to" :to="crumb.to" class="crumb-link">{{ crumb.label }}</RouterLink>
              <span v-else class="crumb-current" aria-current="page">{{ crumb.label }}</span>
              <span v-if="i < crumbs.length - 1" class="crumb-sep" aria-hidden="true">/</span>
            </template>
          </nav>
        </div>
        <div class="topbar-right">
          <button
            type="button"
            class="ai-chip ai-chip-btn"
            :class="'ai-' + system.aiStatusTone"
            :title="aiTitle"
            aria-haspopup="dialog"
            :aria-expanded="aiSettingsOpen"
            @click="openAiSettings"
          >
            <span class="ai-dot" aria-hidden="true" />
            <span class="ai-chip-text">{{ system.aiStatusText }}</span>
            <ChevronDown :size="13" class="ai-chip-chev" :class="{ open: aiSettingsOpen }" aria-hidden="true" />
          </button>
          <span class="topbar-divider" aria-hidden="true" />
          <span class="topbar-date">{{ todayText }}</span>
        </div>
      </header>

      <main id="main-content" class="app-content">
        <router-view />
      </main>

      <footer class="app-foot">
        <span>阅影 · {{ system.appMeta.appSubtitle }} · v{{ system.version }}</span>
        <span class="foot-note">教学演示系统 · 生成内容仅供学习参考，不用于临床诊断</span>
      </footer>
    </div>
    <AiSettingsModal :open="aiSettingsOpen" @close="aiSettingsOpen = false" />
  </div>
</template>

<style scoped>
.app-shell { --sidebar-w: 228px; min-height: 100vh; }

.sidebar {
  position: fixed; left: 0; top: 0; bottom: 0; width: var(--sidebar-w); z-index: 60;
  display: flex; flex-direction: column;
  background-color: var(--sidebar);
  background-image:
    linear-gradient(180deg, rgba(220, 231, 225, 0.045) 0%, transparent 22%),
    repeating-linear-gradient(90deg, transparent 0 39px, rgba(220, 231, 225, 0.018) 39px 40px);
  color: var(--sidebar-text);
  border-right: 1px solid rgba(220, 231, 225, 0.08);
}
.brand {
  display: flex; align-items: center; gap: 11px;
  padding: 22px 18px 18px; border-bottom: 1px solid rgba(220, 231, 225, 0.1);
  flex-shrink: 0;
}
.brand-seal {
  width: 36px; height: 36px; display: grid; place-items: center; flex-shrink: 0;
  border: 1px solid rgba(220, 231, 225, 0.42); border-radius: 3px;
  font-family: var(--serif); font-size: 20px; line-height: 1; color: #EEE8D3;
  background: rgba(220, 231, 225, 0.06);
}
.brand-text { min-width: 0; }
.brand-name { font-family: var(--serif); font-size: 23px; letter-spacing: 0.2em; line-height: 1.15; color: #F4F1E5; }
.brand-sub { margin-top: 3px; font-size: 10px; letter-spacing: 0.12em; color: rgba(220, 231, 225, 0.48); white-space: nowrap; }
.sidebar-close { display: none; margin-left: auto; width: 30px; height: 30px; align-items: center; justify-content: center; color: rgba(220,231,225,.7); border-radius: 3px; }
.sidebar-close:hover { background: rgba(220,231,225,.1); }

.nav { flex: 1; min-height: 0; overflow-y: auto; padding: 10px 12px 12px; scrollbar-color: rgba(220,231,225,.2) transparent; }
.nav-group.separated { border-top: 1px solid rgba(220, 231, 225, 0.08); margin-top: 12px; padding-top: 4px; }
.nav-label { padding: 10px 10px 5px; font-size: 10.5px; letter-spacing: 0.16em; color: rgba(220, 231, 225, 0.4); }
.nav-item {
  position: relative; display: flex; align-items: center; gap: 10px;
  height: 39px; padding: 0 11px; border-radius: 3px;
  color: rgba(220, 231, 225, 0.72); font-size: 13.5px; letter-spacing: 0.02em;
  transition: background-color 0.15s ease, color 0.15s ease;
}
.nav-item:hover { background: rgba(220, 231, 225, 0.065); color: #F3F1E9; text-decoration: none; }
.nav-item.active { background: rgba(220, 231, 225, 0.1); color: #F8F6EE; }
.nav-item.active::before { content: ""; position: absolute; left: 0; top: 11px; bottom: 11px; width: 2px; border-radius: 1px; background: var(--sand); }
.nav-item.active .nav-icon { color: #EBE4CC; }
.nav-icon { flex-shrink: 0; opacity: 0.92; }

.sidebar-note { padding: 8px 22px 12px; font-size: 10.5px; letter-spacing: 0.06em; color: rgba(220, 231, 225, 0.3); flex-shrink: 0; }

.sidebar-foot { position: relative; flex-shrink: 0; border-top: 1px solid rgba(220, 231, 225, 0.1); padding: 10px; }
.user-block {
  display: flex; align-items: center; gap: 9px; width: 100%; padding: 6px 8px; border-radius: 3px;
  text-align: left; color: var(--sidebar-text); background: transparent; border: 0;
  transition: background-color 0.15s ease;
}
.user-block:hover { background: rgba(220, 231, 225, 0.07); }
.avatar {
  width: 34px; height: 34px; flex-shrink: 0; display: grid; place-items: center;
  border-radius: 50%; background: #2B453C; border: 1px solid rgba(220, 231, 225, 0.24);
  font-family: var(--serif); font-size: 16px; color: #F2EEDC;
}
.user-text { min-width: 0; flex: 1; display: flex; flex-direction: column; line-height: 1.35; }
.user-name { font-size: 13px; color: #F2F0E6; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.user-role { font-size: 10.5px; color: rgba(220, 231, 225, 0.48); margin-top: 2px; }
.user-chev { color: rgba(220, 231, 225, 0.45); transition: transform 0.16s ease; flex-shrink: 0; }
.user-chev.open { transform: rotate(180deg); }

.user-menu {
  position: absolute; left: 10px; right: 10px; bottom: calc(100% + 4px); z-index: 70;
  background: var(--surface); color: var(--ink); border: 1px solid var(--line-strong);
  border-radius: 4px; box-shadow: var(--shadow-md); padding: 5px;
}
.user-menu-head { padding: 8px 10px 9px; border-bottom: 1px solid var(--line); margin-bottom: 4px; }
.user-menu-name { font-size: 13px; font-weight: 600; }
.user-menu-sub { font-size: 11px; color: var(--muted); margin-top: 2px; word-break: break-all; }
.user-menu-item {
  display: flex; align-items: center; gap: 8px; width: 100%; padding: 8px 10px;
  border: 0; border-radius: 2px; background: transparent; color: var(--ink-2);
  font-size: 12.5px; text-align: left; text-decoration: none;
}
.user-menu-item:hover { background: var(--paper-2); color: var(--ink); }
.user-menu-item.danger { color: var(--danger); }
.user-menu-item.danger:hover { background: var(--danger-soft); }
.menu-enter-active, .menu-leave-active { transition: opacity 0.14s ease, transform 0.14s ease; }
.menu-enter-from, .menu-leave-to { opacity: 0; transform: translateY(4px); }

.sidebar-backdrop { display: none; }

.app-main { margin-left: var(--sidebar-w); min-width: 0; min-height: 100vh; display: flex; flex-direction: column; }
.topbar {
  position: sticky; top: 0; z-index: 40; height: 58px; flex-shrink: 0;
  display: flex; align-items: center; justify-content: space-between; gap: 20px;
  padding: 0 28px; background: var(--paper); border-bottom: 1px solid var(--line);
}
.topbar-left { display: flex; align-items: center; gap: 10px; min-width: 0; }
.mobile-menu-btn { display: none; width: 34px; height: 34px; align-items: center; justify-content: center; border: 1px solid var(--line); border-radius: 3px; background: var(--surface); color: var(--ink); }
.crumbs { display: flex; align-items: center; gap: 8px; font-size: 12.5px; white-space: nowrap; overflow: hidden; }
.crumb-root { color: var(--muted); letter-spacing: 0.08em; }
.crumb-sep { color: var(--line-strong); }
.crumb-link { color: var(--ink-2); }
.crumb-link:hover { color: var(--pine); text-decoration: underline; }
.crumb-current { color: var(--ink); font-weight: 500; }

.topbar-right { display: flex; align-items: center; gap: 14px; min-width: 0; }
.ai-chip { display: inline-flex; align-items: center; gap: 6px; font-size: 11.5px; color: var(--ink-2); max-width: 300px; }
.ai-chip-btn {
  appearance: none; border: 0; background: transparent; font-family: inherit; line-height: 1.4;
  padding: 3px 5px; margin: -3px -5px; border-radius: 3px; cursor: pointer;
  transition: background-color 0.14s ease, color 0.14s ease;
}
.ai-chip-btn:hover { background: var(--paper-2); color: var(--ink); }
.ai-chip-btn:focus-visible { outline: 2px solid var(--pine); outline-offset: 2px; }
.ai-chip-chev { flex-shrink: 0; color: var(--muted); transition: transform 0.16s ease; }
.ai-chip-chev.open { transform: rotate(180deg); }
.ai-dot { width: 6px; height: 6px; border-radius: 50%; background: var(--muted); flex-shrink: 0; }
.ai-ok .ai-dot { background: var(--ok); box-shadow: 0 0 0 2px rgba(31, 107, 79, 0.12); }
.ai-amber .ai-dot { background: var(--amber); box-shadow: 0 0 0 2px rgba(154, 90, 34, 0.12); }
.ai-chip-text { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.topbar-divider { width: 1px; height: 14px; background: var(--line-strong); }
.topbar-date { font-size: 11.5px; color: var(--muted); white-space: nowrap; font-variant-numeric: tabular-nums; }

.app-content { flex: 1; padding: 22px 28px 34px; min-width: 0; max-width: 1640px; width: 100%; }
.app-foot {
  display: flex; justify-content: space-between; gap: 16px; flex-wrap: wrap;
  padding: 14px 28px 18px; font-size: 11px; color: var(--muted); border-top: 1px solid var(--line);
}
.foot-note { color: var(--muted); }

@media (max-width: 1240px) {
  .app-shell { --sidebar-w: 208px; }
  .brand { padding: 20px 14px 16px; }
  .brand-name { font-size: 21px; }
  .brand-sub { letter-spacing: 0.08em; }
  .nav { padding-left: 9px; padding-right: 9px; }
  .topbar, .app-content, .app-foot { padding-left: 22px; padding-right: 22px; }
}

@media (max-width: 900px) {
  .sidebar { width: 236px; transform: translateX(-105%); transition: transform 0.22s ease; z-index: 90; box-shadow: var(--shadow-lg); }
  .sidebar.open { transform: translateX(0); }
  .sidebar-close { display: inline-flex; }
  .sidebar-backdrop { display: block; position: fixed; inset: 0; z-index: 80; background: rgba(12, 22, 19, 0.52); }
  .app-main { margin-left: 0; }
  .mobile-menu-btn { display: inline-flex; }
  .topbar { padding: 0 16px; }
  .app-content { padding: 18px 16px 28px; }
  .app-foot { padding: 14px 16px 18px; }
  .topbar-date, .topbar-divider { display: none; }
  .ai-chip { max-width: 210px; }
}

@media (max-width: 560px) {
  .crumb-root, .crumb-root + .crumb-sep { display: none; }
  .ai-chip { max-width: 150px; }
  .topbar-right { gap: 8px; }
  .topbar { gap: 10px; }
}
</style>
