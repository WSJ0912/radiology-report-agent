export const CHART_COLORS = {
  pine: '#0C5C50',
  pineDeep: '#08463D',
  pineSoft: '#DCE7E1',
  amber: '#9A5A22',
  amberSoft: '#F2E6D5',
  ok: '#1F6B4F',
  danger: '#A33A2B',
  muted: '#7C8882',
  ink: '#1D2A26',
  ink2: '#52615B',
  line: '#D6D1C2',
  grid: '#E6E2D8',
  surface: '#FBFAF6',
  sand: '#C4B89C',
  blueGrey: '#5B7784',
}

export const CHART_FONT = '"Microsoft YaHei", "PingFang SC", "Segoe UI", sans-serif'

export function chartTooltip(extra = {}) {
  return {
    trigger: 'axis',
    backgroundColor: '#1D2A26',
    borderWidth: 0,
    borderColor: 'transparent',
    padding: [9, 12],
    textStyle: { color: '#F4F1E7', fontSize: 12, fontFamily: CHART_FONT },
    extraCssText: 'box-shadow: 0 8px 22px rgba(21,35,31,.22); border-radius: 3px;',
    axisPointer: { type: 'line', lineStyle: { color: '#B8B2A0', type: 'dashed', width: 1 } },
    ...extra,
  }
}

export function chartGrid(extra = {}) {
  return { left: 8, right: 14, top: 30, bottom: 6, containLabel: true, ...extra }
}

export function categoryAxis(data, extra = {}) {
  return {
    type: 'category',
    data,
    boundaryGap: true,
    axisTick: { show: false },
    axisLine: { lineStyle: { color: CHART_COLORS.line } },
    axisLabel: { color: CHART_COLORS.muted, fontSize: 11, fontFamily: CHART_FONT, margin: 10 },
    ...extra,
    axisLabel: { color: CHART_COLORS.muted, fontSize: 11, fontFamily: CHART_FONT, margin: 10, ...(extra.axisLabel || {}) },
  }
}

export function valueAxis(extra = {}) {
  return {
    type: 'value',
    minInterval: 1,
    axisTick: { show: false },
    axisLine: { show: false },
    axisLabel: { color: CHART_COLORS.muted, fontSize: 11, fontFamily: CHART_FONT },
    splitLine: { lineStyle: { color: CHART_COLORS.grid, type: 'dashed' } },
    ...extra,
    axisLabel: { color: CHART_COLORS.muted, fontSize: 11, fontFamily: CHART_FONT, ...(extra.axisLabel || {}) },
  }
}
