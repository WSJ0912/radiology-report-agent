# 阅影 · 后端启动脚本（也可在 IDEA 中直接运行 YueyingReportApplication）
$ErrorActionPreference = "Stop"
$backend = Join-Path (Split-Path -Parent $PSScriptRoot) "backend"
if (-not $env:AI_API_KEY) { Write-Host "提示：未设置 AI_API_KEY，将使用本地规则演示引擎；设置后可调用 DeepSeek。" }
Push-Location $backend
try { & mvn spring-boot:run } finally { Pop-Location }
