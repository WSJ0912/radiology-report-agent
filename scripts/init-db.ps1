# 阅影 · 数据库初始化脚本（Windows PowerShell）
# 用法：在仓库根目录执行  pwsh -File scripts/init-db.ps1
# 说明：第 1 步以 root 执行（需要输入 root 密码）；第 2、3 步使用应用账号 medreport_app。
param(
    [string]$Mysql = "mysql",
    [string]$RootUser = "root"
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$sqlDir = (Join-Path $root "sql").Replace("\", "/")
Write-Host "[1/3] 创建数据库 med_report 与应用账号 ..."
& $Mysql -u $RootUser -p --default-character-set=utf8mb4 -e "source $sqlDir/00_database.sql"
if ($LASTEXITCODE -ne 0) { throw "00_database.sql 执行失败" }
Write-Host "[2/3] 重建业务表结构 ..."
& $Mysql -u medreport_app "--password=MedReport@2026" --default-character-set=utf8mb4 med_report -e "source $sqlDir/01_schema.sql"
if ($LASTEXITCODE -ne 0) { throw "01_schema.sql 执行失败" }
Write-Host "[3/3] 写入演示数据 ..."
& $Mysql -u medreport_app "--password=MedReport@2026" --default-character-set=utf8mb4 med_report -e "source $sqlDir/02_seed.sql"
if ($LASTEXITCODE -ne 0) { throw "02_seed.sql 执行失败" }
Write-Host "数据库初始化完成。"
