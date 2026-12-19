# 阅影 · 前端设计说明（给 frontend 队友）

## 产品与用户
《阅影 · 医学影像报告智能生成系统》是放射科医师与审核医师的日常工作台，不是宣传官网。角色：书写医师 DOCTOR、审核医师 REVIEWER、管理员 ADMIN。流程：接诊检查 → AI 辅助生成草稿 → 医师修订 → 质控 → 提交审核 → 审核通过/退回 → 归档。中文界面，语气克制、专业；不要营销话术。

## 视觉方向（轨道 B 去 AI 味）
- 概念：暖纸色病历档案 + 深墨绿诊室。像一套排版讲究的临床资料册，不是 SaaS 官网。
- 色板（src/styles/main.css 定义 CSS 变量）：--paper #F2F0E9；--paper-2 #E8E4D8；--surface #FBFAF6；--ink #1D2A26；--ink-2 #52615B；--muted #7C8882；--line #D6D1C2；--line-strong #BCB5A3；--pine #0C5C50；--pine-deep #08463D；--pine-soft #DCE7E1；--sidebar #15231F；--sidebar-2 #1D302B；--sidebar-text #DCE7E1；--amber #9A5A22；--amber-soft #F2E6D5；--danger #A33A2B；--danger-soft #F5E1DB；--ok #1F6B4F；--ok-soft #DDEBE3。
- 字体：标题/数字衬线（Georgia, "Noto Serif SC", "Songti SC", STSong, SimSun, serif），正文 "Microsoft YaHei", "PingFang SC", "Segoe UI", sans-serif。中文大标题 26-32px，数据数字衬线 28-36px。不要从网络加载字体。
- 禁止：紫蓝渐变/霓虹/毛玻璃/渐变文字/hover scale；英文大写装饰眉标与装饰胶囊；居中三栏四栏图标卡片；巨大 Hero；Emoji；"一站式/赋能"等 AI 腔；无意义装饰；假统计和摆设按钮。
- 统一 lucide-vue-next 矢量图标（16-18px，stroke-width 1.7），不用 emoji。导航建议：LayoutDashboard、ClipboardList、FileCheck2、FileText、ChartNoAxesColumn、ShieldCheck、Users、UserRound、LogOut；搜索 Search；新建 Plus；返回 ArrowLeft；AI 可用 Sparkles；质控 ShieldCheck；时间 Clock3；提醒 AlertTriangle；成功 Check。
- 圆角 2-6px；1px 边框 + 细分隔线，不大阴影/发光；hover 只做背景或描边轻变化；焦点 2px pine outline。表格行高 52-58px，字号 13-14px，数字 tabular-nums，重要编号等宽。
- 布局：左侧固定深绿侧栏 228px（品牌「阅影」+ 小字「医学影像报告系统」；导航分组；底部用户/角色/退出）。右侧内容区 padding 28-32px，背景 --paper。顶部 56-60px topbar：左页面层级；右 AI 引擎状态 + 当前日期。
- 状态用「小圆点 + 中文标签」或低饱和色块，不要高饱和胶囊。
- 每页必须有加载态（骨架）、空态（说明+行动）、错误态（提示+重试）。按钮有 loading/disabled。表单有标签/校验/错误提示。操作结果用自定义 Toast。Modal 自写（不引 UI 库），Esc/遮罩关闭，带 aria。
- 目标 1440×900 截图效果最佳，1280 宽不破版；窄于 1120 侧栏可收成 72px 图标栏或允许横向滚动。

## 路由与角色
/login 登录；/workbench 工作台（默认首页）；/studies 检查列表；/reports/:studyId 报告工作台（核心）；/reviews 审核中心（REVIEWER/ADMIN）；/templates 报告模板；/analytics 质控分析（登录即可）；/audit 审计日志（ADMIN）；/users 用户管理（ADMIN）；/profile 个人中心；404。
未登录访问任意页 → /login；已登录访问 /login → /workbench。无权限菜单隐藏；直接访问提示无权限。pinia 保存 token（localStorage）和 user；axios 请求拦截器加 Authorization；401 清空并跳 /login；错误 toast 用服务端 message。

## 页面要点

### /login
- 左约 46% 深墨绿底，衬线大字「阅影」+「医学影像报告智能生成系统」+ 一句定位「放射科医师的影像报告书写与质控工作台」，底部小字「课程设计 · 轨道 B · 2026」。可加极淡同心圆/影像切片线条（克制，不发光）。
- 右侧暖纸：标题「登录工作台」，说明「使用科室分配的账号进入」；用户名、密码（显示/隐藏）、内联错误、登录按钮 loading。
- 「演示账号（点击填入）」四行：林知远 · 主治医师 / linzy；沈明澜 · 主任医师 / shenml；周予安 · 住院医师 / zhouya；系统管理员 / admin。密码：admin=Admin@2026，shenml=Review@2026，linzy/zhouya=Doctor@2026。点击填入。
- 小字「本系统为教学演示，不用于临床诊断」；GitHub 链接 https://github.com/WSJ0912/radiology-report-agent 。

### 全局 AppLayout
- 导航：工作台 / 检查列表 / 审核中心 / 报告模板 / 质控分析 / 审计日志 / 用户管理 / 个人中心；按 role 过滤。
- 侧栏品牌用「阅影」+ 小印记，不要 logo 图。底部用户块：姓氏头像圆、姓名、职称；菜单含个人中心、退出。
- Topbar 左为层级文字；右为 AI 引擎状态（/api/system/ai-status：configured ? "AI 引擎已连接 · deepseek-flash" : "演示引擎 · 未配置模型"；绿/黄小点）+ 日期（如 2026年12月19日 星期六）。

### 工作台 /workbench
- 页头衬线标题「工作台」。顶端统计带（一条带边框横向指标条，无图标圆底）：待我处理 / 待审核 / 今日新增检查 / 质控平均分（按角色显示）；数字大标签小，分隔线。
- 两栏（左 1fr 右 320px）：
  - 左：「待我处理」列表（医生=myTasks；审核=pendingReviews 前 5 条）每行患者姓名、性别年龄、检查项目、模态+部位、检查时间、状态、行动按钮（开始书写 → /reports/:studyId；去审核 → /reports/:studyId）。空态。下面是「最近检查」紧凑表格并链接检查列表。
  - 右：近 7 日检查量（ECharts 小柱图，overview.trend）；质控情况（平均分大数字 + passRate）；AI 使用概况（configured、调用次数、平均耗时）。
- 有加载骨架和重试。

### 检查列表 /studies
- 页头「检查列表」+ 说明 + 右「新建检查」。
- 筛选条：搜索（患者姓名/检查号/项目）、状态下拉、模态分段（全部 CT MR DR US）、部位下拉、仅看我负责 checkbox、仅加急 checkbox、重置。改变立即 page=1 查询。
- 表格列：患者（姓名+性别/年龄）、检查（accessionNo 等宽小字 + examItem + modality·bodyPart）、检查时间（加急标）、书写医师、状态（色点）、质控（分+等级，无记录 —）、操作（写报告/查看）。点行进 /reports/:studyId。
- 分页：共 N 条、上一页/下一页/页码，size 10/20。
- 新建检查 Modal 字段：patientName、gender、birthDate、phone、allergyHistory、patientNo(可选)、modality、bodyPart、examItem、examDate（datetime-local → yyyy-MM-dd HH:mm:ss）、room、device、urgent、assignedDoctorId（/api/users/options?role=DOCTOR）、clinicalHistory、inputFindings、indication。姓名为空等必填校验；提交 loading；成功关闭刷新 + toast；失败显示服务端信息。
- 空态 / 筛选无结果区分。

### 报告工作台 /reports/:studyId（最重要）
三栏（1440 宽）：左 260px 患者与检查信息；中 1fr 报告编辑器；右 320px AI 助手 + 质控 + 对比。
- 顶部：返回链接、患者姓名+性别年龄、状态、检查号。标题「报告书写」或「审核报告」。
- 左：患者信息（姓名、性别、年龄、患者编号、过敏史），检查信息（accessionNo、modality/bodyPart、examItem、examDate、设备/机房、临床病史、检查所见、申请说明）。inputFindings 存在时显示供参考。
- 中：表单「影像所见」（大 textarea 240px）、「诊断意见」（130）、「建议」（80）；字符计数；可显示 版本 vN、更新时间、AI 置信度。工具条：保存、提交审核、AI 生成草稿、质控检查。
  - DRAFT/REJECTED：可编辑、保存、提交。SUBMITTED：只读，提示待审核。APPROVED：只读，显示审核人、时间、意见。
  - 保存至少要有 影像所见 或 诊断意见；成功后 toast「已保存为 vN」，currentVersion 更新。未保存时切换离开可提示。
  - 提交：先 POST /qc；FAIL 则展示质控面板并不提交；PASS/WARN 时弹确认（WARN 提示 N 条提醒），再 POST /submit；成功后刷新并 toast「已提交审核」；捕获 422。
  - AI 生成草稿：确认覆盖；POST /api/ai/generate；loading 文案「正在读取检查资料并生成报告…」；成功后填三个字段并标 dirty；展示 evidence、confidence、engine、latency。fallback=true 时提示已回退演示引擎。AI 内容不自动保存，提示「请核对后保存」。无 report 时先保存自动 POST。
  - 历史版本折叠区或抽屉：版本号、时间、来源（AI/人工/恢复）、创建人；展开文本；可恢复（POST restore）；仅 DRAFT/REJECTED 可恢复。
- 右栏纵向堆叠：
  1. AI 辅助：生成按钮/说明，置信度、engine、证据列表（evidence），提示「AI 草稿仅供医师参考，需人工核对」。
  2. 质控体检：分数大数字/环 + level + summary + issues（HIGH 红/MEDIUM 琥珀/LOW 灰）；重新质控；空态。
  3. 既往对照：列出 priors（examDate、项目、impression 预览）；选一项后「生成对比」→ POST /api/comparisons → 显示 summary 与 changes（item/prior/current/trend）。无既往则说明。
- 审核区（REVIEWER/ADMIN 且 report.status=SUBMITTED）：右栏顶部或表单下显著位置：审核意见 textarea + 「通过」+「退回修改」；REJECT 要求 ≥2 字；调用 review；成功刷新 toast。
- 数据 GET /api/studies/{id}（含 report/qcRecords/versions/priors/comparison）；report=null 时为空，保存走 POST /api/reports。路由切换重新加载。主数据 loading 骨架；404 友好。
- 窄屏右栏掉到表单下方。

### 审核中心 /reviews
页头「审核中心」。切换：待我审核（pending）/ 已审核记录（reviewed）；关键词 + 分页。列表：患者、检查项目/模态、书写医师、提交时间、质控分+等级、AI 标识、状态、按钮「审阅」→ /reports/:studyId。空态「当前没有待审核报告」。数量从 total 展示。

### 模板 /templates
页头「报告模板」+ 说明 + 新建按钮。列表/两列密集卡片：名称、模态·部位、描述、使用次数、启用状态、编辑/删除、正文折叠预览。新建/编辑 Modal：name、modality、bodyPart、examItem、description、3 个 textarea 模板、isActive。必填校验。删除确认（不影响历史报告）。筛选 keyword / modality。刷新 toast。

### 质控与效率分析 /analytics
标题「质控与效率分析」；时间切换 7/14/30 天。摘要带：检查总量、报告总量、AI 辅助率、平均质控分、通过率、AI 平均耗时。ECharts 图：检查量与通过量趋势；模态分布；质控等级分布；医师工作量（表格或横条）；AI 调用趋势。中文 tooltip/legend；高度 260-300；resize 处理；loading 和空态。排版 2 列网格，不彩虹色，用 pine/amber/sand/ink。

### 审计日志 /audit
标题「审计日志」+ 说明。筛选：关键词、action 下拉（LOGIN、STUDY_CREATE、STUDY_ASSIGN、REPORT_SAVE、REPORT_SUBMIT、REPORT_APPROVE、REPORT_REJECT、QC_RUN、AI_GENERATE、COMPARISON_RUN、TEMPLATE_CREATE、TEMPLATE_UPDATE、TEMPLATE_DELETE、USER_CREATE、USER_UPDATE、PASSWORD_CHANGE，可加中文映射），分页 20。表格：时间、操作人（姓名+账号）、动作中文、对象 targetType #targetId、详情、IP。空/错误/loading。仅 ADMIN。

### 用户管理 /users
标题「用户管理」；筛选 keyword/role/status + 新建。表格：姓名+账号、角色、职称/科室、手机、状态、最近登录、操作（编辑）。新建/编辑 Modal：username（编辑只读）、realName、role、title、department、phone、password（新建必填 ≥6；编辑可留空）、status。后端会拒绝停用自己/降级自己，前端捕获。分页。仅 ADMIN。

### 个人中心 /profile
头像（姓氏）、姓名、角色、账号、科室/职称；可编辑 title/phone（PUT /api/auth/profile）；修改密码（旧/新/确认，≥6，PUT /api/auth/password）；成功 toast；GitHub 链接与版本；退出按钮。

## 技术约束
- 只用 Vue 3 + Vite + vue-router + Pinia + axios + echarts + lucide-vue-next；不要 Element Plus 等 UI 库。CSS 自写。
- npm 用 D:\node.exe 与 D:\npm.cmd（绝对路径，pwsh PATH 残缺）。在 frontend 目录 npm install；npm run build 必须成功。
- 不修改 frontend 之外文件；不 git add/commit/push；不启动后端；不动 docs/backend/sql。
- 严格按 docs/api-contract.md；不得把 mock 假数据写进最终代码。
- package.json 有 dev/build/preview；Vite 代理 /api → http://localhost:8080；端口 5173。
- 组件化（AppLayout、Modal、Toast、StatusTag、EmptyState、Skeleton 等）；不要 console.log、lorem。
- 完成后报告：已实现页面、npm run build 结果、契约假设/问题、待 lead 验证事项。
