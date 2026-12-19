# 阅影 · 医学影像报告智能生成系统

课程：智能系统开发 · 期末大作业（轨道 B）  
姓名：王烁杰　学号：241411040151  
GitHub 仓库：<https://github.com/WSJ0912/radiology-report-agent>

阅影是一套面向放射科医师的医学影像报告工作台，围绕「检查登记 → AI 辅助起草 → 
规则质控 → 提交审核 → 审核签发 → 归档分析」的真实业务流程设计。后端采用 Spring Boot + 
Spring MVC + MyBatis + MySQL，前端采用 Vue 3 + Vite，支持接入 OpenAI 兼容的大模型接口（默认 DeepSeek），
未配置密钥时自动使用本地演示引擎。

## 功能

- **检查管理**：按患者、检查号、模态、部位、状态等筛选检查；支持新建检查与患者、分诊分派、急诊标识、既往检查查看。
- **报告工作台**：左侧患者与检查信息，中间三栏式报告编辑（影像所见 / 诊断意见 / 建议），右侧 AI 证据、质控结果、既往对比与审核区。
- **AI 辅助生成**：调用大模型生成结构化的影像所见、诊断意见与建议，并返回置信度与证据条目；不自动写入报告，由医师修改确认。
- **模型与推理设置**：顶栏「模型与推理设置」可随时切换模型（deepseek-flash / deepseek-v4-pro / 自定义）、思考强度（off / low / high / max）、接口地址并导入 API Key；支持先用草稿值测试连接，保存后立即生效，Key 仅以掩码回显。
- **规则质控**：9 项规则从完整性、测量值、左右侧一致性、诊断矛盾、占位词等方面评分，85 分及以上 PASS，70–84 WARN，低于 70 FAIL 并拦截提交。
- **审核流转**：草稿、待审核、已通过、已退回全流程；退回必须填写审核意见；被退回的报告可修改后重新提交。
- **历史影像对比**：同患者、同部位的历史检查对照，逐项给出 NEW / PROGRESS / IMPROVE / STABLE / RESOLVED 趋势。
- **报告版本**：每次保存形成历史版本，可查看历史版本内容并恢复；恢复操作也生成新版本。
- **模板、用户、审计**：报告模板复用；管理员维护用户与角色；关键操作写入审计日志。
- **质控与效率分析**：ECharts 展示近 7 / 14 / 30 天检查与报告趋势、模态分布、质控分布、医师工作量与 AI 使用情况。

## 技术栈

| 层 | 技术 |
| --- | --- |
| 后端 | Spring Boot 3.5.16、Spring MVC、MyBatis 3.0.5、Java 17（本机 JDK 24 可编译运行） |
| 数据库 | MySQL 8.0，11 张业务表，建表脚本 + 演示种子数据 |
| 鉴权 | JJWT 0.12.6 自签 JWT + 拦截器 + @RequireRole 角色校验，BCrypt 密码摘要 |
| 前端 | Vue 3.5、Vue Router 4、Pinia 2、Axios、ECharts 5、lucide-vue-next、Vite 5 |
| 大模型 | DeepSeek（deepseek-flash / deepseek-v4-pro），OpenAI 兼容 /chat/completions，支持 thinking + reasoning_effort；失败或无密钥时回退本地规则引擎 |

## 目录结构

```text
radiology-report-agent/
├─ backend/                       Spring Boot 后端
│  ├─ pom.xml
│  ├─ .env.example                环境变量示例（不提交真实密钥）
│  ├─ .run/                        IDEA 可直接使用的运行配置
│  └─ src/main/
│     ├─ java/com/yueying/report/
│     │  ├─ controller/            11 个 REST Controller
│     │  ├─ service/               业务与智能能力（报告、质控、AI、对比、分析等）
│     │  ├─ mapper/                MyBatis Mapper 接口
│     │  ├─ entity/ dto/           数据实体与接口 DTO
│     │  ├─ common/ config/        统一响应、异常、鉴权、拦截器、字典
│     │  └─ YueyingReportApplication.java
│     └─ resources/
│        ├─ application.yml
│        └─ mapper/*.xml           MyBatis XML
├─ frontend/                      Vue 3 + Vite 前端
│  └─ src/ views/ components/ stores/ router/ api/ styles/
├─ sql/
│  ├─ 00_database.sql             创建数据库与应用账号（root 执行）
│  ├─ 01_schema.sql               11 张业务表结构
│  ├─ 02_seed.sql                 演示数据（可重复执行）
│  └─ init.sql                    一键初始化（00 + 01 + 02）
├─ docs/                          API 契约、设计说明、代码说明文档
├─ screenshots/                   真实运行截图
├─ scripts/                       Windows 初始化与启动脚本
└─ README.md
```

## 快速开始

### 1. 环境要求

- JDK 17 或以上（开发环境为 JDK 24）
- Maven 3.9+（或直接使用 IDEA 自带 Maven）
- MySQL 8.0+，本机默认端口 3306
- Node.js 20+ 与 npm（前端开发）

### 2. 初始化数据库（二选一）

**方式 A：一键导入（需 root）**

请在命令提示符（cmd）中执行（PowerShell 不支持 `<` 重定向）：

```bat
mysql -u root -p --default-character-set=utf8mb4 < sql\init.sql
```

也可以在 PowerShell 中直接执行（不要额外套一层引号）：

```powershell
cmd /c "mysql -u root -p --default-character-set=utf8mb4 < sql\init.sql"
```

**方式 B：按脚本分步执行**

```powershell
# 1) 创建 med_report 数据库与 medreport_app 账号（需输入 root 密码）
mysql -u root -p --default-character-set=utf8mb4 -e "source sql/00_database.sql"
# 2) 建表
mysql -u medreport_app -pMedReport@2026 --default-character-set=utf8mb4 med_report -e "source sql/01_schema.sql"
# 3) 写入演示数据
mysql -u medreport_app -pMedReport@2026 --default-character-set=utf8mb4 med_report -e "source sql/02_seed.sql"
```

也可以直接用脚本：`pwsh -File scripts/init-db.ps1`。
脚本默认从 PATH 中查找 `mysql`；如果 MySQL 未加入 PATH，可传入完整路径，例如
`pwsh -File scripts/init-db.ps1 -Mysql "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"`。
初始化会重建全部业务表并写入演示数据；`02_seed.sql` 可反复执行以恢复初始状态。

### 3. 在 IDEA 中运行后端（推荐）

1. 打开 IDEA，选择 **File → Open**，选中 `backend/pom.xml`，按提示选择 **Open as Project**。
2. 等待右下角 Maven 导入和索引完成；Project SDK 选择 JDK 17 或以上。
3. 在右侧 **Run Configurations** 中选择 `YueyingReportApplication`（仓库已带 `.run` 运行配置），
   或直接打开 `src/main/java/com/yueying/report/YueyingReportApplication.java` 点击绿色运行按钮。
4. 在 Run Configuration 的 **Environment variables** 中填写 `AI_API_KEY=你的密钥`（可选）。
   不填时会自动使用本地演示引擎，不影响页面和流程演示。
5. 看到 `Started YueyingReportApplication` 后访问 <http://localhost:8080/api/system/meta> 验证。

命令行等价写法：`cd backend; mvn spring-boot:run`，或 `mvn -DskipTests package` 后运行 `target/yueying-report-agent.jar`。

### 4. 启动前端

```powershell
cd frontend
npm install
npm run dev
```

浏览器打开 <http://localhost:5173>。Vite 会把 `/api` 代理到 `http://localhost:8080`。
也可以用 IDEA 打开 `frontend` 目录，在 npm 工具窗口执行 `npm run dev`。

### 5. 演示账号

| 角色 | 账号 | 密码 | 说明 |
| --- | --- | --- | --- |
| 系统管理员 | admin | Admin@2026 | 用户管理、审计日志、全部数据 |
| 审核医师 | shenml | Review@2026 | 沈明澜 · 主任医师，审核报告 |
| 报告医师 | linzy | Doctor@2026 | 林知远 · 主治医师，书写报告 |
| 报告医师 | zhouya | Doctor@2026 | 周予安 · 住院医师，书写报告 |

### 6. 大模型与推理设置

登录后点击顶栏右侧的 AI 状态文字，打开「模型与推理设置」面板即可随时切换。面板包含：

- **模型**：`deepseek-flash`（默认，日常书写响应更快）、`deepseek-v4-pro`（更强推理），也可手动填写自定义模型名。
- **思考强度**：`off`（关闭思考）、`low`、`high`（默认）、`max`。开启时请求体带 `thinking: {type: "enabled"}` 与 `reasoning_effort`；`off` 时带 `thinking: {type: "disabled"}` 与 `temperature: 0.2`。
- **API Key**：password 输入框，保存后只显示掩码（`sk-••••••••f8d7`），不回传原文；留空表示不修改，可勾选「清除已保存的密钥」。
- **接口地址**：默认 `https://api.deepseek.com`，兼容 OpenAI Chat Completions 协议的服务均可填写。
- **测试连接**：按当前表单草稿（未保存也可）发一条最短请求，返回成功/失败、耗时与提示；不落库、不写入 `ai_invocation`。

设置保存在 MySQL 的 `ai_setting` 单例表，保存后立即生效（无需重启），并写入审计 `AI_CONFIG_UPDATE`。
**优先级**：`ai_setting.api_key` 优先，其次才是环境变量 `AI_API_KEY`；清除数据库 Key 后若环境变量仍存在会继续使用环境变量。教学演示环境将 Key 明文保存在本地数据库，生产环境应改为 KMS/密钥管理服务。

环境变量仍可用于首次启动前配置（在 IDEA Run Configuration 或 shell 中设置，不写入仓库）：

| 变量 | 默认值 | 说明 |
| --- | --- | --- |
| `AI_API_KEY` | 空 | 大模型 API Key；为空时使用本地演示引擎 |
| `AI_BASE_URL` | `https://api.deepseek.com` | OpenAI 兼容接口地址（数据库未设时生效） |
| `AI_MODEL` | `deepseek-flash` | 模型名（数据库未设时生效） |
| `DB_HOST` / `DB_PORT` / `DB_NAME` | `127.0.0.1` / `3306` / `med_report` | 数据库 |
| `DB_USERNAME` / `DB_PASSWORD` | `medreport_app` / `MedReport@2026` | 数据库账号 |
| `SERVER_PORT` | `8080` | 后端端口 |
| `JWT_SECRET` | 内置开发默认值 | 生产环境请替换 |

大模型调用失败（超时、返回非 JSON、缺少字段等）时，接口会记录失败调用并回退到本地演示引擎，
返回体中的 `engine`、`fallback`、`fallbackReason` 会如实说明本次生成来源。

## 核心流程

1. 医师登录后，在工作台看到待处理任务与统计；进入「检查列表」可筛选、新建或分派检查。
2. 进入某条检查的「报告工作台」：可读取检查资料，点击「AI 生成」得到结构化草稿，引用模板，继续编辑。
3. 点击「保存」生成报告版本；点击「提交审核」时系统先做规则质控，FAIL 会说明问题并拒绝提交。
4. 审核医师在「审核中心」打开待审核报告，通过或退回；退回需写审核意见。
5. 通过后的报告只读；可查看历史版本、质控记录、既往对比。
6. 管理员在「用户管理」「审计日志」维护账号和查看关键操作，在「质控与效率分析」查看汇总指标。

## 截图与文档

- 真实运行截图位于 `screenshots/`，逐图说明见代码说明文档的「相关功能截图」章节。
- 完整代码说明文档：`docs/阅影-医学影像报告智能生成系统-代码说明文档.docx`（同名 PDF 可在线阅读）。
- 接口契约：`docs/api-contract.md`；界面设计说明：`docs/design-brief.md`。

## 提交记录

仓库按功能阶段分多次 commit，可通过 `git log --oneline` 或 GitHub 的 Commits 页面查看。
