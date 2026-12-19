# 阅影 · 医学影像报告智能生成系统 — 前后端 API 契约（v1）

本契约是前端实现的唯一接口依据。后端按此实现，字段名、路径、枚举值均须一致。

## 通用约定

- 基地址：/api（开发环境 Vite 代理到 http://localhost:8080）。
- 请求/响应均为 application/json; charset=utf-8。日期时间格式 yyyy-MM-dd HH:mm:ss；日期 yyyy-MM-dd。
- 成功响应：HTTP 200，{ "code": 0, "message": "ok", "data": ... }。
- 失败响应：HTTP 400/401/403/404/422/500，{ "code": <数字>, "message": "可直接展示的中文错误信息", "data": null }。
- 登录后请求头：Authorization: Bearer <token>。401 时前端应清除 token 并跳转 /login。
- 分页对象 PageResult: { items: [], total: 数字, page: 数字, size: 数字, pages: 数字 }。page 从 1 开始。

## 枚举与状态

- Study.status: WAITING 待书写 / DRAFT 书写中 / SUBMITTED 待审核 / APPROVED 已通过 / REJECTED 已退回
- Report.status: DRAFT 草稿 / SUBMITTED 待审核 / APPROVED 已通过 / REJECTED 已退回
- role: ADMIN 系统管理员 / REVIEWER 审核医师 / DOCTOR 书写医师
- QcLevel: PASS 通过（>=85）/ WARN 需关注（70-84）/ FAIL 不通过（<70）
- modality: CT / MR / DR / US
- bodyParts: 胸部 / 头颅 / 腹部 / 腰椎 / 盆腔 / 甲状腺 / 乳腺 / 膝关节 / 颈部血管
- comparison trend: NEW 新增 / PROGRESS 进展 / IMPROVE 好转 / STABLE 相仿 / RESOLVED 消失 / UNKNOWN 未知
- QC issue severity: HIGH / MEDIUM / LOW

## 数据对象

UserView: { id, username, realName, role, title, department, phone, status (1启用/0停用), lastLoginAt, createdAt }
PatientView: { id, patientNo, name, gender, birthDate, age, phone, allergyHistory }
StudySummary: { id, accessionNo, patientId, patientNo, patientName, gender, age, modality, bodyPart, examItem, clinicalHistory, indication, examDate, room, device, urgent (boolean), status, assignedDoctorId, doctorName, reportId, reportStatus, qcScore, qcLevel, aiGenerated (boolean), submittedAt, createdAt, updatedAt }
ReportView: { id, studyId, doctorId, doctorName, reviewerId, reviewerName, status, findings, impression, recommendation, aiGenerated (boolean), aiConfidence (number|null), aiEvidence (string[]|null), aiTemplateId, qcScore, qcLevel, qcSummary, reviewComment, submittedAt, reviewedAt, currentVersion, createdAt, updatedAt }
QcRecordView: { id, reportId, score, level, summary, issues: [{ code, severity, message }], engine, model, createdAt }
Version: { id, reportId, versionNo, findings, impression, recommendation, changeSource, changeNote, createdBy, createdByName, createdAt }
PriorStudy: { id, accessionNo, examDate, modality, bodyPart, examItem, reportId, findings, impression }
ComparisonView: { id, studyId, reportId, priorStudyId, priorExamDate, summary, changes: [{ item, prior, current, trend, note }], createdAt }
Template: { id, name, modality, bodyPart, examItem, description, findingsTemplate, impressionTemplate, recommendationTemplate, isActive (boolean), useCount, createdBy, creatorName, createdAt, updatedAt }
ReviewItem: { reportId, studyId, accessionNo, patientName, patientNo, gender, age, modality, bodyPart, examItem, examDate, urgent, reportStatus, doctorName, reviewerName, submittedAt, reviewedAt, qcScore, qcLevel, aiGenerated, impressionPreview }
AuditLog: { id, userId, username, realName, action, targetType, targetId, detail, ip, createdAt }
AiGenerateResult: { findings, impression, recommendation, confidence (0-100 number), evidence (string[]), engine ('DEEPSEEK'|'DEMO'), model, latencyMs, invocationId, fallback (boolean), fallbackReason (string|null) }

## 认证 Auth

- POST /api/auth/login  body { username, password } → data { token, user: UserView }。错误 401 "用户名或密码错误"；停用 403。
- GET /api/auth/me → data UserView
- POST /api/auth/logout → data null（前端无论成功失败都清除本地登录态）
- PUT /api/auth/password  body { oldPassword, newPassword } → data null。旧密码错误 400；新密码至少 6 位。
- PUT /api/auth/profile  body { title?, phone? } → data UserView

## 用户管理 User（ADMIN 专属）

- GET /api/users?keyword=&role=&status=&page=1&size=10 → PageResult<UserView>。keyword 匹配 username/realName/title。
- GET /api/users/options?role=DOCTOR → data UserView[]（最多 100，status=1；role 可省略）
- POST /api/users  body { username, password, realName, role, title?, department?, phone? } → UserView。用户名唯一，重复 409。
- PUT /api/users/{id}  body { realName, role, title?, department?, phone?, status?, password? } → UserView。password 非空时重置密码；不能停用自己或把自己降级（400 中文提示）。

## 检查 Study

- GET /api/studies?keyword=&status=&modality=&bodyPart=&assignedToMe=&urgent=&page=1&size=10
  keyword 匹配患者姓名、patientNo、accessionNo、examItem。assignedToMe=true 时仅当前用户负责（assigned_doctor_id=me）。urgent=true 仅加急。返回 PageResult<StudySummary>，按 examDate 倒序。
- GET /api/studies/{id} → data { study: StudySummary, patient: PatientView, report: ReportView|null, qcRecords: QcRecordView[]（新→旧）, versions: Version[]（新→旧）, priors: PriorStudy[], comparison: ComparisonView|null }
- POST /api/studies  body { patientId?: number|null, patientName?: string, gender?: '男'|'女', birthDate?: 'YYYY-MM-DD', phone?, allergyHistory?, patientNo?, accessionNo?, modality, bodyPart, examItem, clinicalHistory?, inputFindings?, indication?, examDate: 'YYYY-MM-DD HH:mm:ss', room?, device?, urgent?: boolean, assignedDoctorId?: number|null }
  规则：patientId 存在则复用患者；否则新建患者（patientNo 为空自动生成）。accessionNo 为空自动生成；assignedDoctorId 为空则默认当前用户。返回 StudySummary。必填：modality, bodyPart, examItem, examDate；新建患者时 patientName、gender 必填。
- PUT /api/studies/{id}  body { modality?, bodyPart?, examItem?, clinicalHistory?, inputFindings?, indication?, examDate?, room?, device?, urgent?, assignedDoctorId? } → StudySummary
- POST /api/studies/{id}/assign  body { doctorId: number } → StudySummary（记录审计）。
- GET /api/studies/{id}/priors → PriorStudy[]，同患者、同 bodyPart 且 examDate 早于当前检查，按 examDate 倒序（同部位才具有可比性）。
- GET /api/system/meta → { appName, appSubtitle, version, githubUrl, modalities: string[], bodyParts: string[] }

## 报告与审核 Report / Review

- GET /api/reports/by-study/{studyId} → data ReportView | null（无报告时 data 为 null）
- POST /api/reports  body { studyId, findings, impression, recommendation, aiGenerated?, aiConfidence?, aiEvidence?: string[], aiTemplateId? } → ReportView（新建 DRAFT + 版本 v1；study 状态改为 DRAFT，assigned_doctor_id 为空时设为当前用户）
- PUT /api/reports/{id}  body { findings, impression, recommendation, aiGenerated?, aiConfidence?, aiEvidence?: string[], aiTemplateId? } → ReportView（生成新版本 currentVersion+1；仅 DRAFT/REJECTED 可改；REJECTED 保存后回到 DRAFT；SUBMITTED/APPROVED → 409 中文提示）
- POST /api/reports/{id}/submit → data { report: ReportView, qc: QcRecordView }。先跑质控；FAIL 时 HTTP 422，message 含分数与首要问题。成功则 report=SUBMITTED、study=SUBMITTED，提交人记为 doctorId（若当前为 ADMIN 可代提交）。
- POST /api/reports/{id}/review  body { decision: 'APPROVE'|'REJECT', comment } → ReportView。仅 REVIEWER/ADMIN；report 须 SUBMITTED；REJECT 时 comment 必须至少 2 字；通过=APPROVED；退回=REJECTED；同步 study 状态。保存 reviewerId、reviewedAt、reviewComment；写审计。
- GET /api/reviews?scope=pending|reviewed&keyword=&page=1&size=10 → PageResult<ReviewItem>
  pending: report.status=SUBMITTED，按 submittedAt 升序（先提交先审）；reviewed: 已审核（APPROVED/REJECTED），按 reviewedAt 倒序，REVIEWER 看自己审核过的，ADMIN 看全部。keyword 匹配患者姓名/检查号。
- GET /api/reports/{id}/versions → Version[]（新→旧）
- POST /api/reports/{id}/versions/{versionNo}/restore → ReportView（将历史版本内容复制为新版本；仅 DRAFT/REJECTED 允许；currentVersion+1）
- POST /api/reports/{id}/qc  body 可省略 → QcRecordView（执行规则质控并入库，回填 report.qcScore/qcLevel/qcSummary；同时更新 study 的 qcScore? 不必）
- GET /api/reports/{id}/qcs → QcRecordView[]（新→旧）

## AI 生成 / 对比

- POST /api/ai/generate  body { studyId, reportId?, templateId? } → AiGenerateResult。
  后端用当前检查的临床资料（患者年龄性别、检查项目、部位、病史、检查所见）调用大模型；未配置 API Key 或调用失败时回退本地演示引擎；失败也记 ai_invocation。返回内容不自动入库，前端确认后通过 POST/PUT /api/reports 保存。
- GET /api/system/ai-status → { configured: boolean, provider: string, model: string, baseUrl: string, engine: 'MODEL'|'DEMO', note: string, reasoningEffort: 'off'|'low'|'high'|'max', thinkingEnabled: boolean }
- GET /api/system/ai-config → data { configured, provider, baseUrl, model, reasoningEffort, thinkingEnabled, apiKeyMasked: string|null, keySource: 'DB'|'ENV'|'NONE', keyPresent: boolean, savedKey: boolean, availableModels: [{value,label,hint}], effortOptions: [{value,label,hint}], updatedAt, updatedByName }。任何登录用户可读（全局共享设置）。
- PUT /api/system/ai-config → body { model?, reasoningEffort?: 'off'|'low'|'high'|'max', apiKey?, baseUrl?, clearApiKey?: boolean }。字段留空=不修改；apiKey 非空则写入 ai_setting（只回显 apiKeyMasked）；clearApiKey=true 清除数据库 Key（若环境变量 AI_API_KEY 存在则回退使用环境变量，keySource=ENV）。校验：模型名 1–80 字符且仅字母数字及 . _ : / -；baseUrl 必须 http(s) 且 host 非空（自动去尾斜杠及 /chat/completions）；API Key 8–255 字符无空白。保存成功返回与 GET 相同的 data，并写审计 AI_CONFIG_UPDATE。
- POST /api/system/ai-config/test → body 同上，可传未保存的草稿值（省略字段用当前已保存配置；apiKey 空=沿用当前，clearApiKey=true 则测试无 Key 状态）；不落库、不写 ai_invocation。data { success: boolean, message: string, model, reasoningEffort, latencyMs: number, reply?: string }。成功/失败均 HTTP 200，success 字段区分；参数不合法返回 400。
- POST /api/comparisons  body { studyId, priorStudyId } → ComparisonView（对当前报告/检查与既往检查的 findings、impression 做结构化对比；结果入库 comparison_record，并记 ai_invocation）。
- GET /api/comparisons?studyId={studyId} → ComparisonView[]（新→旧）

## 模板 Template

- GET /api/templates?keyword=&modality= → Template[]（按 useCount 倒序、id 倒序）
- POST /api/templates  body { name, modality, bodyPart, examItem?, description?, findingsTemplate, impressionTemplate, recommendationTemplate, isActive? } → Template
- PUT /api/templates/{id} 同上 → Template
- DELETE /api/templates/{id} → data null（已使用不影响历史报告）
- POST /api/templates/{id}/use → Template（useCount+1）

## 工作台与分析 Dashboard

GET /api/dashboard/overview → data {
  date: 'yyyy-MM-dd',
  cards: { totalStudies, waiting, draft, submitted, approved, rejected, pendingReview, myAssigned, todayStudies, approvedToday },
  myTasks: StudySummary[]（当前用户为 assigned_doctor 且状态 WAITING/DRAFT/REJECTED，限 6 条，examDate 倒序）,
  pendingReviews: ReviewItem[]（REVIEWER/ADMIN 专属，限 5 条；DOCTOR 为 []）,
  recentStudies: StudySummary[]（限 6 条）,
  trend: [{ date:'yyyy-MM-dd', label:'MM-dd', created, approved }]（近 7 天，含今天，升序）,
  modalityDistribution: [{ modality, count }],
  qc: { avgScore, passRate, totalRecords },
  ai: { configured, model, totalInvocations, successRate, avgLatencyMs }
}
GET /api/dashboard/analytics?days=14 → data {
  days, from, to,
  summary: { totalStudies, totalReports, aiReports, aiRate, avgQcScore, passRate, approvedReports, avgAiLatencyMs, aiSuccessRate, totalInvocations },
  trend: [{ date, label, studies, reports, approved }],
  modalityDistribution: [{ modality, count }],
  qcDistribution: [{ level, count }],
  doctorWorkload: [{ doctorId, doctorName, reports, approved, avgQcScore }],
  aiUsage: [{ date, label, invocations, success }]
}
（days 取 7/14/30，默认 14；各项数值没有数据时返回 0，不返回 null 数组。）

## 审计 Audit（ADMIN 专属）

GET /api/audit-logs?keyword=&action=&page=1&size=20 → PageResult<AuditLog>。
keyword 匹配 username/realName/detail/targetType；action 精确匹配；按 createdAt 倒序。
常用 action 枚举：LOGIN、STUDY_CREATE、STUDY_ASSIGN、REPORT_SAVE、REPORT_SUBMIT、REPORT_APPROVE、REPORT_REJECT、QC_RUN、AI_GENERATE、COMPARISON_RUN、AI_CONFIG_UPDATE、TEMPLATE_CREATE、TEMPLATE_UPDATE、TEMPLATE_DELETE、USER_CREATE、USER_UPDATE、PASSWORD_CHANGE。

## 演示账号（登录页可点击填入）

- admin / Admin@2026 — 系统管理员（信息科）
- shenml / Review@2026 — 沈明澜 · 主任医师（审核医师）
- linzy / Doctor@2026 — 林知远 · 主治医师（书写医师）
- zhouya / Doctor@2026 — 周予安 · 住院医师（书写医师）
