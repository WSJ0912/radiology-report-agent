<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import {
  AlertTriangle, Eye, EyeOff, Loader2, Pencil, Plus, RefreshCw, RotateCcw, Search,
  UserCheck, UserPlus, Users, UserX, X,
} from 'lucide-vue-next'
import { api } from '@/api'
import { useAuthStore } from '@/stores/auth'
import { useUserFilterStore } from '@/stores/filters'
import { useUiStore } from '@/stores/ui'
import { confirmDialog } from '@/utils/confirm'
import PageHeader from '@/components/PageHeader.vue'
import EmptyState from '@/components/EmptyState.vue'
import Pagination from '@/components/Pagination.vue'
import SkeletonBlock from '@/components/SkeletonBlock.vue'
import Modal from '@/components/Modal.vue'
import { ROLE_OPTIONS, roleLabel } from '@/utils/constants'
import { formatDate, formatDateTime, initialsOf, text } from '@/utils/format'

const auth = useAuthStore()
const filters = useUserFilterStore()
const ui = useUiStore()

const data = ref(null)
const loading = ref(true)
const error = ref('')
const togglingId = ref(null)
const filterTop = ref(null)
let requestSeq = 0

const hasActiveFilter = computed(() =>
  Boolean(filters.keyword.trim() || filters.role || filters.status !== ''),
)

async function load(scrollToTop = false) {
  const seq = ++requestSeq
  loading.value = true
  error.value = ''
  try {
    const res = await api.users.list({
      keyword: filters.keyword.trim(),
      role: filters.role,
      status: filters.status,
      page: filters.page,
      size: filters.size,
    })
    if (seq !== requestSeq) return
    const payload = res || {}
    const items = Array.isArray(payload.items) ? payload.items : []
    const total = Number(payload.total || 0)
    const size = Number(payload.size || filters.size)
    const pages = Number(payload.pages || (total > 0 ? Math.ceil(total / size) : 0))
    const page = Number(payload.page || filters.page)
    data.value = { items, total, size, pages, page }
    if (payload.page) filters.page = page
    if (items.length === 0 && total > 0 && page > 1) {
      filters.page = Math.max(1, pages)
      await load(false)
      return
    }
  } catch (err) {
    if (seq !== requestSeq) return
    error.value = (err && err.message) || '用户列表加载失败，请稍后重试。'
  } finally {
    if (seq === requestSeq) loading.value = false
  }
  if (scrollToTop && seq === requestSeq) {
    await nextTick()
    if (filterTop.value && typeof filterTop.value.scrollIntoView === 'function') {
      filterTop.value.scrollIntoView({ block: 'start', behavior: 'smooth' })
    }
  }
}

function applyFilters() {
  filters.page = 1
  load()
}

function clearKeyword() {
  filters.keyword = ''
  applyFilters()
}

function resetFilters() {
  filters.reset()
  load()
}

function onPageChange(page) {
  if (page === filters.page) return
  filters.page = page
  load(true)
}

function onSizeChange(size) {
  const next = Number(size)
  if (!Number.isFinite(next) || next === filters.size) return
  filters.size = next
  filters.page = 1
  load(true)
}

function isSelf(row) {
  return Boolean(auth.user && row && row.id === auth.user.id)
}

function isActive(row) {
  return Number(row && row.status) === 1
}

function roleTagClass(role) {
  if (role === 'ADMIN') return 'tag-pine'
  if (role === 'REVIEWER') return 'tag-amber'
  return ''
}

function isToggling(row) {
  return togglingId.value !== null && row && togglingId.value === row.id
}

async function toggleStatus(row) {
  if (!row || togglingId.value !== null) return
  const active = isActive(row)
  const next = active ? 0 : 1
  if (active && isSelf(row)) {
    ui.warning('不能停用当前登录账号。')
    return
  }
  const name = row.realName || row.username || '该用户'
  const ok = await confirmDialog(
    active
      ? {
          title: '停用账号「' + name + '」？',
          message: '停用后该用户将无法登录系统，其历史署名与业务记录不受影响。',
          details: ['登录账号：' + row.username, '本次状态变更将记入审计日志。'],
          confirmText: '确认停用',
          cancelText: '取消',
          tone: 'danger',
        }
      : {
          title: '启用账号「' + name + '」？',
          message: '启用后，该用户可使用账号 ' + row.username + ' 登录系统。',
          confirmText: '确认启用',
          cancelText: '取消',
          tone: 'primary',
        },
  )
  if (!ok) return
  togglingId.value = row.id
  try {
    await api.users.update(row.id, { status: next })
    ui.success(next === 1 ? '已启用账号「' + name + '」' : '已停用账号「' + name + '」')
    await load()
  } catch (err) {
    ui.error((err && err.message) || '账号状态更新失败，请稍后重试。')
  } finally {
    togglingId.value = null
  }
}

/* ---------- 新增 / 编辑弹窗 ---------- */
const formOpen = ref(false)
const formMode = ref('create')
const editingId = ref(null)
const formBusy = ref(false)
const formError = ref('')
const showPassword = ref(false)
const formEl = ref(null)

const form = reactive({
  username: '', password: '', realName: '', role: 'DOCTOR',
  title: '', department: '', phone: '', status: 1,
})
const formErrors = reactive({
  username: '', password: '', realName: '', role: '', title: '', department: '', phone: '',
})

const isEditingSelf = computed(() =>
  formMode.value === 'edit' && editingId.value !== null && auth.user && editingId.value === auth.user.id,
)
const roleDescription = computed(() => {
  const found = ROLE_OPTIONS.find((item) => item.value === form.role)
  return found ? found.desc : ''
})
const formTitle = computed(() => (formMode.value === 'create' ? '新增用户' : '编辑用户'))
const formSubtitle = computed(() =>
  formMode.value === 'create'
    ? '为新成员创建系统账号并分配角色，用户名创建后不可修改。'
    : '修改账号的基础资料、角色与状态；用户名不可更改，密码留空则保持原样。',
)

function resetFormErrors() {
  Object.keys(formErrors).forEach((key) => { formErrors[key] = '' })
  formError.value = ''
}

function clearError(field) {
  if (field && Object.prototype.hasOwnProperty.call(formErrors, field)) formErrors[field] = ''
  formError.value = ''
}

function focusFirstField() {
  if (!formEl.value) return
  const target = formEl.value.querySelector('input:not(:disabled), select:not(:disabled)')
  if (target && typeof target.focus === 'function') target.focus()
}

function openCreate() {
  resetFormErrors()
  formMode.value = 'create'
  editingId.value = null
  showPassword.value = false
  Object.assign(form, { username: '', password: '', realName: '', role: 'DOCTOR', title: '', department: '', phone: '', status: 1 })
  formOpen.value = true
  nextTick(() => focusFirstField())
}

function openEdit(row) {
  if (!row) return
  resetFormErrors()
  formMode.value = 'edit'
  editingId.value = row.id
  showPassword.value = false
  Object.assign(form, {
    username: row.username || '',
    password: '',
    realName: row.realName || '',
    role: row.role || 'DOCTOR',
    title: row.title || '',
    department: row.department || '',
    phone: row.phone || '',
    status: isActive(row) ? 1 : 0,
  })
  formOpen.value = true
  nextTick(() => focusFirstField())
}

function closeForm() {
  if (formBusy.value) return
  formOpen.value = false
}

function validateForm() {
  resetFormErrors()
  const errs = formErrors
  const username = form.username.trim()
  const realName = form.realName.trim()
  if (formMode.value === 'create') {
    if (!username) errs.username = '请输入用户名。'
    else if (username.length > 50) errs.username = '用户名不能超过 50 个字符。'
    else if (/\s/.test(username)) errs.username = '用户名不能包含空格。'
  }
  if (formMode.value === 'create') {
    if (!form.password) errs.password = '请设置初始密码。'
    else if (form.password.length < 6) errs.password = '密码长度不能少于 6 位。'
  } else if (form.password && form.password.length < 6) {
    errs.password = '密码长度不能少于 6 位。'
  }
  if (!realName) errs.realName = '请输入真实姓名。'
  else if (realName.length > 50) errs.realName = '姓名不能超过 50 个字符。'
  if (!ROLE_OPTIONS.some((item) => item.value === form.role)) errs.role = '请选择用户角色。'
  if (form.title.trim().length > 50) errs.title = '职称不能超过 50 个字符。'
  if (form.department.trim().length > 50) errs.department = '科室不能超过 50 个字符。'
  if (form.phone.trim().length > 20) errs.phone = '联系电话不能超过 20 个字符。'
  return !Object.values(errs).some(Boolean)
}

async function submitForm() {
  if (formBusy.value) return
  formError.value = ''
  if (!validateForm()) {
    await nextTick()
    focusFirstField()
    return
  }
  formBusy.value = true
  try {
    if (formMode.value === 'create') {
      const created = await api.users.create({
        username: form.username.trim(),
        password: form.password,
        realName: form.realName.trim(),
        role: form.role,
        title: form.title.trim(),
        department: form.department.trim(),
        phone: form.phone.trim(),
      })
      ui.success('已新增用户「' + (created && created.realName ? created.realName : form.realName.trim()) + '」')
      formOpen.value = false
      filters.reset()
      await load()
    } else {
      const id = editingId.value
      const payload = {
        realName: form.realName.trim(),
        role: form.role,
        title: form.title.trim(),
        department: form.department.trim(),
        phone: form.phone.trim(),
        status: Number(form.status) === 0 ? 0 : 1,
      }
      if (form.password) payload.password = form.password
      await api.users.update(id, payload)
      ui.success('已保存用户资料')
      formOpen.value = false
      if (isEditingSelf.value) {
        try { await auth.fetchMe() } catch (_) { /* 顶部账号信息可稍后刷新 */ }
      }
      await load()
    }
  } catch (err) {
    formError.value = (err && err.message) || '保存失败，请稍后重试。'
    ui.error(formError.value)
  } finally {
    formBusy.value = false
  }
}

onMounted(() => load())
onBeforeUnmount(() => { requestSeq += 1 })
</script>

<template>
  <div class="page users-page">
    <PageHeader
      title="用户管理"
      description="维护系统账号、角色与启停状态。停用账号后将无法登录系统，既有署名与业务记录不受影响。"
    >
      <template #actions>
        <button type="button" class="btn btn-ghost" :disabled="loading" @click="load()">
          <RefreshCw :size="15" :class="{ spin: loading }" />
          刷新
        </button>
        <button type="button" class="btn btn-primary" @click="openCreate">
          <UserPlus :size="16" />
          新增用户
        </button>
      </template>
    </PageHeader>

    <form ref="filterTop" class="user-filters" role="search" aria-label="筛选用户" @submit.prevent="applyFilters">
      <div class="user-search">
        <Search :size="16" class="user-search-icon" aria-hidden="true" />
        <input
          v-model="filters.keyword"
          type="search"
          class="input"
          placeholder="搜索姓名或用户名"
          aria-label="搜索用户关键词"
          maxlength="60"
          autocomplete="off"
        />
        <button v-if="filters.keyword" type="button" class="user-search-clear" aria-label="清空关键词" @click="clearKeyword">
          <X :size="15" />
        </button>
      </div>

      <select v-model="filters.role" class="select user-role-select" aria-label="按角色筛选" @change="applyFilters">
        <option value="">全部角色</option>
        <option v-for="item in ROLE_OPTIONS" :key="item.value" :value="item.value">{{ item.label }}</option>
      </select>

      <select v-model="filters.status" class="select user-status-select" aria-label="按账号状态筛选" @change="applyFilters">
        <option value="">全部状态</option>
        <option value="1">启用</option>
        <option value="0">停用</option>
      </select>

      <button type="submit" class="btn btn-primary">
        <Search :size="15" />
        筛选
      </button>
      <button v-if="hasActiveFilter" type="button" class="btn btn-ghost" @click="resetFilters">
        <RotateCcw :size="14" />
        清空
      </button>
    </form>

    <div v-if="loading && !data" aria-hidden="true">
      <div class="panel users-table-panel">
        <div class="users-skeleton">
          <div v-for="n in 6" :key="n" class="users-skeleton-row">
            <div class="users-skeleton-person">
              <SkeletonBlock width="34px" height="34px" radius="50%" />
              <div class="users-skeleton-lines">
                <SkeletonBlock width="76px" height="12px" />
                <SkeletonBlock width="56px" height="9px" />
              </div>
            </div>
            <SkeletonBlock width="62px" height="20px" radius="2px" />
            <SkeletonBlock width="100px" height="12px" />
            <SkeletonBlock width="92px" height="12px" />
            <SkeletonBlock width="48px" height="16px" />
            <SkeletonBlock width="112px" height="12px" />
          </div>
        </div>
      </div>
      <p class="sr-only" role="status">正在加载用户列表…</p>
    </div>

    <div v-else-if="error" class="panel users-error" role="alert">
      <div class="users-error-icon"><AlertTriangle :size="23" /></div>
      <h2>用户列表加载失败</h2>
      <p>{{ error }}</p>
      <button type="button" class="btn btn-primary" @click="load()">
        <RefreshCw :size="15" />
        重新加载
      </button>
    </div>

    <div v-else-if="!data || data.items.length === 0" class="panel">
      <EmptyState
        :icon="hasActiveFilter ? Search : Users"
        :title="hasActiveFilter ? '没有符合条件的用户' : '还没有用户账号'"
        :description="hasActiveFilter ? '试试更换关键词，或调整角色、状态筛选条件。' : '新增第一个用户后，即可分配角色并开始协作。'"
      >
        <button v-if="hasActiveFilter" type="button" class="btn btn-soft" @click="resetFilters">
          <RotateCcw :size="14" />
          清空筛选条件
        </button>
        <button v-else type="button" class="btn btn-primary" @click="openCreate">
          <UserPlus :size="15" />
          新增用户
        </button>
      </EmptyState>
    </div>

    <template v-else>
      <section class="panel users-table-panel" aria-label="用户列表" :aria-busy="loading">
        <div class="users-table-top">
          <div class="users-table-title">
            <Users :size="17" aria-hidden="true" />
            账号名录
            <span class="count-tag">{{ data.total }}</span>
          </div>
          <div class="users-table-caption">
            <span v-if="loading">正在刷新…</span>
            <span v-else>共 {{ data.total }} 个账号</span>
            <span v-if="hasActiveFilter" class="users-filter-mark">· 已应用筛选</span>
          </div>
        </div>

        <div class="table-wrap">
          <table class="data-table users-table">
            <thead>
              <tr>
                <th scope="col">用户</th>
                <th scope="col">角色</th>
                <th scope="col">职称 / 科室</th>
                <th scope="col">联系电话</th>
                <th scope="col">状态</th>
                <th scope="col">最近登录</th>
                <th scope="col" class="cell-actions">操作</th>
              </tr>
            </thead>
            <tbody>
              <tr v-for="row in data.items" :key="row.id">
                <td>
                  <div class="user-cell">
                    <span class="user-avatar" aria-hidden="true">{{ initialsOf(row.realName || row.username) }}</span>
                    <div class="user-cell-text">
                      <div class="user-name-line">
                        <span class="user-name">{{ row.realName || row.username }}</span>
                        <span v-if="isSelf(row)" class="self-tag">当前账号</span>
                      </div>
                      <div class="user-handle">@{{ row.username }}</div>
                    </div>
                  </div>
                </td>
                <td>
                  <span class="tag" :class="roleTagClass(row.role)">{{ roleLabel(row.role) }}</span>
                </td>
                <td>
                  <div class="cell-main">{{ text(row.title) }}</div>
                  <div class="cell-sub">{{ text(row.department) }}</div>
                </td>
                <td>
                  <span class="user-phone">{{ text(row.phone) }}</span>
                </td>
                <td>
                  <span class="status-pill" :class="isActive(row) ? 'tone-ok' : 'tone-neutral'">
                    <span class="status-pill-dot" aria-hidden="true"></span>
                    {{ isActive(row) ? '启用' : '停用' }}
                  </span>
                </td>
                <td>
                  <div v-if="row.lastLoginAt" class="user-last-login">{{ formatDateTime(row.lastLoginAt) }}</div>
                  <div v-else class="user-never">从未登录</div>
                  <div class="cell-sub">创建于 {{ formatDate(row.createdAt) }}</div>
                </td>
                <td class="cell-actions">
                  <div class="user-actions">
                    <button
                      type="button"
                      class="btn btn-quiet btn-sm user-edit-btn"
                      :disabled="togglingId !== null"
                      @click="openEdit(row)"
                    >
                      <Pencil :size="13" aria-hidden="true" />
                      编辑
                    </button>
                    <button
                      v-if="isActive(row)"
                      type="button"
                      class="btn btn-quiet btn-sm user-toggle-danger"
                      :disabled="togglingId !== null || isSelf(row)"
                      :title="isSelf(row) ? '不能停用当前登录账号' : '停用该账号'"
                      :aria-busy="isToggling(row)"
                      @click="toggleStatus(row)"
                    >
                      <Loader2 v-if="isToggling(row)" :size="13" class="spin" aria-hidden="true" />
                      <UserX v-else :size="13" aria-hidden="true" />
                      停用
                    </button>
                    <button
                      v-else
                      type="button"
                      class="btn btn-quiet btn-sm user-toggle-enable"
                      :disabled="togglingId !== null"
                      :aria-busy="isToggling(row)"
                      @click="toggleStatus(row)"
                    >
                      <Loader2 v-if="isToggling(row)" :size="13" class="spin" aria-hidden="true" />
                      <UserCheck v-else :size="13" aria-hidden="true" />
                      启用
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <Pagination
        :page="data.page"
        :size="data.size"
        :total="data.total"
        :pages="data.pages"
        :sizes="[10, 20]"
        @update:page="onPageChange"
        @update:size="onSizeChange"
      />
    </template>

    <Modal
      :open="formOpen"
      :title="formTitle"
      :subtitle="formSubtitle"
      width="640px"
      :busy="formBusy"
      @close="closeForm"
    >
      <form id="user-form" ref="formEl" class="user-form" novalidate @submit.prevent="submitForm">
        <div v-if="formError" class="alert alert-danger" role="alert">
          <AlertTriangle :size="16" />
          <span>{{ formError }}</span>
        </div>

        <div class="form-grid">
          <div class="field">
            <label class="field-label" for="user-username">用户名 <span class="req" aria-hidden="true">*</span></label>
            <input
              id="user-username"
              v-model="form.username"
              name="username"
              type="text"
              class="input"
              :class="{ 'is-invalid': formErrors.username }"
              :disabled="formMode === 'edit'"
              maxlength="50"
              autocomplete="off"
              placeholder="用于登录，例如 zhangshu"
              :aria-invalid="formErrors.username ? 'true' : 'false'"
              :aria-describedby="formErrors.username ? 'user-username-error' : undefined"
              @input="clearError('username')"
            />
            <p v-if="formErrors.username" id="user-username-error" class="field-error" role="alert">{{ formErrors.username }}</p>
            <p v-else-if="formMode === 'edit'" class="field-hint">用户名创建后不可修改。</p>
            <p v-else class="field-hint">请使用字母、数字或下划线，登录时输入。</p>
          </div>

          <div class="field">
            <label class="field-label" for="user-realname">真实姓名 <span class="req" aria-hidden="true">*</span></label>
            <input
              id="user-realname"
              v-model="form.realName"
              name="realName"
              type="text"
              class="input"
              :class="{ 'is-invalid': formErrors.realName }"
              maxlength="50"
              autocomplete="off"
              placeholder="用于报告署名与审核记录"
              :aria-invalid="formErrors.realName ? 'true' : 'false'"
              :aria-describedby="formErrors.realName ? 'user-realname-error' : undefined"
              @input="clearError('realName')"
            />
            <p v-if="formErrors.realName" id="user-realname-error" class="field-error" role="alert">{{ formErrors.realName }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="user-role">角色 <span class="req" aria-hidden="true">*</span></label>
            <select
              id="user-role"
              v-model="form.role"
              class="select"
              :class="{ 'is-invalid': formErrors.role }"
              :disabled="isEditingSelf"
              :aria-invalid="formErrors.role ? 'true' : 'false'"
              :aria-describedby="formErrors.role ? 'user-role-error' : 'user-role-hint'"
              @change="clearError('role')"
            >
              <option v-for="item in ROLE_OPTIONS" :key="item.value" :value="item.value">{{ item.label }}</option>
            </select>
            <p v-if="formErrors.role" id="user-role-error" class="field-error" role="alert">{{ formErrors.role }}</p>
            <p v-else-if="isEditingSelf" class="field-hint">不能修改当前登录账号的角色。</p>
            <p v-else id="user-role-hint" class="field-hint">{{ roleDescription }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="user-title">职称</label>
            <input
              id="user-title"
              v-model="form.title"
              name="title"
              type="text"
              class="input"
              :class="{ 'is-invalid': formErrors.title }"
              maxlength="50"
              autocomplete="off"
              placeholder="例如 主任医师"
              :aria-invalid="formErrors.title ? 'true' : 'false'"
              :aria-describedby="formErrors.title ? 'user-title-error' : undefined"
              @input="clearError('title')"
            />
            <p v-if="formErrors.title" id="user-title-error" class="field-error" role="alert">{{ formErrors.title }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="user-department">科室</label>
            <input
              id="user-department"
              v-model="form.department"
              name="department"
              type="text"
              class="input"
              :class="{ 'is-invalid': formErrors.department }"
              maxlength="50"
              autocomplete="off"
              placeholder="例如 医学影像科"
              :aria-invalid="formErrors.department ? 'true' : 'false'"
              :aria-describedby="formErrors.department ? 'user-department-error' : undefined"
              @input="clearError('department')"
            />
            <p v-if="formErrors.department" id="user-department-error" class="field-error" role="alert">{{ formErrors.department }}</p>
          </div>

          <div class="field">
            <label class="field-label" for="user-phone">联系电话</label>
            <input
              id="user-phone"
              v-model="form.phone"
              name="phone"
              type="tel"
              class="input"
              :class="{ 'is-invalid': formErrors.phone }"
              maxlength="20"
              autocomplete="off"
              placeholder="选填，便于工作联系"
              :aria-invalid="formErrors.phone ? 'true' : 'false'"
              :aria-describedby="formErrors.phone ? 'user-phone-error' : undefined"
              @input="clearError('phone')"
            />
            <p v-if="formErrors.phone" id="user-phone-error" class="field-error" role="alert">{{ formErrors.phone }}</p>
          </div>

          <div class="field" :class="{ 'field-wide': formMode === 'create' }">
            <label class="field-label" for="user-password">
              {{ formMode === 'create' ? '初始密码' : '重置密码' }}
              <span v-if="formMode === 'create'" class="req" aria-hidden="true">*</span>
              <span v-else class="field-optional">选填</span>
            </label>
            <div class="password-wrap">
              <input
                id="user-password"
                v-model="form.password"
                name="password"
                :type="showPassword ? 'text' : 'password'"
                class="input password-input"
                :class="{ 'is-invalid': formErrors.password }"
                autocomplete="new-password"
                :placeholder="formMode === 'create' ? '至少 6 位' : '留空表示不修改现有密码'"
                :aria-invalid="formErrors.password ? 'true' : 'false'"
                :aria-describedby="formErrors.password ? 'user-password-error' : 'user-password-hint'"
                @input="clearError('password')"
              />
              <button
                type="button"
                class="password-toggle"
                :aria-label="showPassword ? '隐藏密码' : '显示密码'"
                :aria-pressed="showPassword"
                tabindex="-1"
                @click="showPassword = !showPassword"
              >
                <EyeOff v-if="showPassword" :size="16" aria-hidden="true" />
                <Eye v-else :size="16" aria-hidden="true" />
              </button>
            </div>
            <p v-if="formErrors.password" id="user-password-error" class="field-error" role="alert">{{ formErrors.password }}</p>
            <p v-else id="user-password-hint" class="field-hint">
              {{ formMode === 'create' ? '至少 6 位，创建后请提醒用户及时修改密码。' : '留空则不修改密码；如需重置，至少 6 位。' }}
            </p>
          </div>

          <div v-if="formMode === 'edit'" class="field">
            <label class="field-label" for="user-status">账号状态</label>
            <select
              id="user-status"
              v-model.number="form.status"
              class="select"
              :disabled="isEditingSelf"
            >
              <option :value="1">启用</option>
              <option :value="0">停用</option>
            </select>
            <p v-if="isEditingSelf" class="field-hint">不能停用当前登录账号。</p>
            <p v-else class="field-hint">停用后该用户将无法登录，历史记录仍保留。</p>
          </div>
        </div>
      </form>

      <template #footer>
        <button type="button" class="btn btn-ghost" :disabled="formBusy" @click="closeForm">取消</button>
        <button type="submit" form="user-form" class="btn btn-primary" :disabled="formBusy">
          <Loader2 v-if="formBusy" :size="15" class="spin" aria-hidden="true" />
          {{ formBusy ? '保存中…' : formMode === 'create' ? '创建账号' : '保存修改' }}
        </button>
      </template>
    </Modal>
  </div>
</template>

<style scoped>
.users-page { max-width: 1480px; }

.user-filters {
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  background: var(--surface); border: 1px solid var(--line); border-radius: var(--radius);
  padding: 12px 14px; box-shadow: var(--shadow-sm); margin-bottom: 14px;
  scroll-margin-top: 72px;
}
.user-search { position: relative; flex: 1 1 280px; min-width: 210px; }
.user-search-icon { position: absolute; left: 12px; top: 50%; transform: translateY(-50%); color: var(--muted); pointer-events: none; }
.user-search .input { width: 100%; height: 38px; padding-left: 36px; padding-right: 36px; }
.user-search-clear {
  position: absolute; right: 5px; top: 50%; transform: translateY(-50%); width: 28px; height: 28px;
  display: grid; place-items: center; border: 0; border-radius: 2px; background: transparent; color: var(--muted);
}
.user-search-clear:hover { color: var(--ink); background: var(--paper-2); }
.user-role-select { width: 148px; height: 38px; }
.user-status-select { width: 120px; height: 38px; }
.user-filters .btn { height: 38px; }

.users-table-panel { overflow: hidden; }
.users-table-top {
  display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap;
  padding: 13px 18px 12px; border-bottom: 1px solid var(--line);
}
.users-table-title { display: flex; align-items: center; gap: 7px; font-family: var(--serif); font-size: 16.5px; font-weight: 600; color: var(--ink); }
.users-table-title svg { color: var(--pine); }
.users-table-caption { font-size: 11.5px; color: var(--muted); }
.users-filter-mark { color: var(--amber); }

.users-table { min-width: 1000px; }
.users-table th:first-child { padding-left: 18px; }
.users-table td:first-child { padding-left: 18px; }
.users-table th:last-child, .users-table td:last-child { padding-right: 18px; }
.user-cell { display: flex; align-items: center; gap: 10px; min-width: 150px; }
.user-avatar {
  width: 34px; height: 34px; flex: 0 0 34px; border-radius: 50%; display: grid; place-items: center;
  background: var(--pine-soft); color: var(--pine-deep); font-family: var(--serif); font-size: 14px; font-weight: 600;
}
.user-cell-text { min-width: 0; }
.user-name-line { display: flex; align-items: center; gap: 5px; flex-wrap: wrap; }
.user-name { font-size: 13.5px; font-weight: 600; color: var(--ink); line-height: 1.4; }
.user-handle { margin-top: 1px; font-family: var(--mono); font-size: 11px; color: var(--muted); }
.self-tag { padding: 0 5px; border: 1px solid var(--line); border-radius: 2px; font-size: 10px; line-height: 1.55; color: var(--muted); background: var(--surface-2); }
.user-phone { font-variant-numeric: tabular-nums; color: var(--ink-2); white-space: nowrap; }
.user-last-login { font-size: 12.5px; color: var(--ink-2); white-space: nowrap; font-variant-numeric: tabular-nums; }
.user-never { font-size: 12.5px; color: var(--muted); }
.user-actions { display: flex; align-items: center; justify-content: flex-end; gap: 3px; flex-wrap: nowrap; }
.user-actions .btn { gap: 4px; padding-left: 8px; padding-right: 8px; }
.user-toggle-danger { color: var(--danger); }
.user-toggle-danger:hover:not(:disabled) { background: var(--danger-soft); border-color: #E4BDB5; color: var(--danger); }
.user-toggle-enable { color: var(--pine); }
.user-toggle-enable:hover:not(:disabled) { background: var(--pine-soft); border-color: #BFD4CB; color: var(--pine-deep); }

.users-skeleton { padding: 8px 18px 10px; }
.users-skeleton-row {
  display: grid; grid-template-columns: 1.5fr 95px 1.1fr 115px 75px 135px;
  align-items: center; gap: 18px; padding: 15px 0; border-bottom: 1px solid var(--line);
}
.users-skeleton-row:last-child { border-bottom: 0; }
.users-skeleton-person { display: flex; align-items: center; gap: 10px; }
.users-skeleton-lines { display: flex; flex-direction: column; gap: 5px; }

.users-error { display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; padding: 48px 24px; }
.users-error-icon { width: 46px; height: 46px; border-radius: 50%; display: grid; place-items: center; background: var(--danger-soft); color: var(--danger); margin-bottom: 4px; }
.users-error h2 { font-family: var(--serif); font-size: 20px; font-weight: 600; color: var(--ink); }
.users-error p { max-width: 500px; font-size: 12.5px; line-height: 1.7; color: var(--ink-2); }
.users-error .btn { margin-top: 10px; }

/* ---------- 新建 / 编辑弹窗 ---------- */
.user-form { display: flex; flex-direction: column; gap: 14px; }
.form-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 14px 16px; }
.field-wide { grid-column: 1 / -1; }
.req { color: var(--danger); margin-left: 1px; }
.field-optional { margin-left: 6px; font-size: 11px; font-weight: 400; color: var(--muted); }
.input.is-invalid, .select.is-invalid { border-color: var(--danger); }
.input.is-invalid:focus, .select.is-invalid:focus { outline-color: var(--danger); }
.input:disabled, .select:disabled { background: var(--paper-2); color: var(--muted); cursor: not-allowed; }
.password-wrap { position: relative; }
.password-input { padding-right: 40px; }
.password-toggle {
  position: absolute; right: 5px; top: 50%; transform: translateY(-50%);
  width: 30px; height: 30px; display: grid; place-items: center;
  border: 0; border-radius: 2px; background: transparent; color: var(--muted);
}
.password-toggle:hover { color: var(--ink); background: var(--paper-2); }
.user-form .field-hint { line-height: 1.6; }

@media (max-width: 760px) {
  .user-role-select, .user-status-select { flex: 1 1 130px; width: auto; }
  .user-filters .btn { flex: 0 0 auto; }
  .form-grid { grid-template-columns: 1fr; }
  .field-wide { grid-column: auto; }
  .users-skeleton-row { grid-template-columns: 1.4fr 70px 1fr; }
  .users-skeleton-row > :nth-child(n + 4) { display: none; }
}
</style>
