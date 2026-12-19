# 阅影 · 前端开发服务器启动脚本
$ErrorActionPreference = "Stop"
$frontend = Join-Path (Split-Path -Parent $PSScriptRoot) "frontend"
Push-Location $frontend
try {
    if (-not (Test-Path "node_modules")) { & npm install }
    & npm run dev
} finally { Pop-Location }
