<script setup>
import { nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import * as echarts from 'echarts/core'
import { BarChart, LineChart, PieChart } from 'echarts/charts'
import {
  GridComponent,
  TooltipComponent,
  LegendComponent,
  TitleComponent,
  GraphicComponent,
  AxisPointerComponent,
} from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([
  BarChart, LineChart, PieChart,
  GridComponent, TooltipComponent, LegendComponent, TitleComponent, GraphicComponent, AxisPointerComponent,
  CanvasRenderer,
])

const props = defineProps({
  option: { type: Object, default: () => ({}) },
  height: { type: [String, Number], default: 260 },
  ariaLabel: { type: String, default: '统计图表' },
})

const el = ref(null)
let chart = null
let observer = null

function render() {
  if (!el.value) return
  if (!chart) chart = echarts.init(el.value, null, { renderer: 'canvas' })
  chart.setOption(props.option || {}, true)
}

onMounted(async () => {
  await nextTick()
  render()
  observer = new ResizeObserver(() => {
    if (chart) chart.resize()
  })
  if (el.value) observer.observe(el.value)
})

watch(() => props.option, () => render(), { deep: true })

onBeforeUnmount(() => {
  if (observer) {
    observer.disconnect()
    observer = null
  }
  if (chart) {
    chart.dispose()
    chart = null
  }
})
</script>

<template>
  <div
    ref="el"
    class="echart"
    :style="{ height: typeof height === 'number' ? height + 'px' : height }"
    role="img"
    :aria-label="ariaLabel"
  />
</template>

<style scoped>
.echart { width: 100%; min-width: 0; }
</style>
