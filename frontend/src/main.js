import { createApp } from 'vue'
import { createPinia } from 'pinia'
import App from './App.vue'
import router from './router'
import './styles/main.css'
import { setUnauthorizedHandler } from '@/api/http'
import { useAuthStore } from '@/stores/auth'
import { useUiStore } from '@/stores/ui'

const app = createApp(App)
const pinia = createPinia()

app.use(pinia)
app.use(router)

let lastUnauthorizedAt = 0

setUnauthorizedHandler(() => {
  const auth = useAuthStore(pinia)
  const current = router.currentRoute.value
  const hadSession = auth.isAuthed
  auth.clearSession()

  if (current.name === 'login') return

  const now = Date.now()
  if (now - lastUnauthorizedAt < 1200) return
  lastUnauthorizedAt = now

  const redirect = current.fullPath && current.fullPath !== '/' ? current.fullPath : undefined
  router.replace({ name: 'login', query: redirect ? { redirect } : {} }).catch(() => {})
  if (hadSession) {
    window.setTimeout(() => useUiStore(pinia).error('登录状态已失效，请重新登录'), 0)
  }
})

app.mount('#app')
