package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.TextAnalysis;
import com.yueying.report.dto.AiGenerateResult;
import com.yueying.report.dto.Requests;
import com.yueying.report.entity.AiInvocation;
import com.yueying.report.entity.Patient;
import com.yueying.report.entity.Report;
import com.yueying.report.entity.ReportTemplate;
import com.yueying.report.entity.Study;
import com.yueying.report.mapper.AiInvocationMapper;
import com.yueying.report.mapper.PatientMapper;
import com.yueying.report.mapper.ReportMapper;
import com.yueying.report.mapper.StudyMapper;
import com.yueying.report.mapper.TemplateMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.time.Period;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AiService {

    private final AiClient aiClient;
    private final StudyMapper studyMapper;
    private final PatientMapper patientMapper;
    private final ReportMapper reportMapper;
    private final TemplateMapper templateMapper;
    private final AiInvocationMapper invocationMapper;
    private final AuditService auditService;
    private final ObjectMapper objectMapper;

    public AiGenerateResult generate(Requests.AiGenerateRequest req) {
        if (req == null || req.getStudyId() == null) {
            throw BusinessException.badRequest("检查 ID 不能为空");
        }
        Study study = studyMapper.findById(req.getStudyId());
        if (study == null) {
            throw BusinessException.notFound("检查不存在");
        }
        Patient patient = patientMapper.findById(study.getPatientId());
        Report report = null;
        if (req.getReportId() != null) {
            report = reportMapper.findById(req.getReportId());
            if (report == null) {
                throw BusinessException.notFound("报告不存在");
            }
            if (!study.getId().equals(report.getStudyId())) {
                throw BusinessException.badRequest("报告与当前检查不匹配");
            }
        }
        ReportTemplate template = null;
        if (req.getTemplateId() != null) {
            template = templateMapper.findById(req.getTemplateId());
            if (template == null) {
                throw BusinessException.notFound("模板不存在");
            }
        }

        String systemPrompt = systemPrompt();
        String userPrompt = buildUserPrompt(study, patient, report, template);
        String fallbackReason = null;

        if (aiClient.isConfigured()) {
            long started = System.nanoTime();
            try {
                AiClient.AiResponse response = aiClient.chat(systemPrompt, userPrompt);
                Parsed parsed = parseReport(response.content());
                AiInvocation inv = recordInvocation(study.getId(), req.getReportId(), "REPORT_GENERATE",
                        "DEEPSEEK", aiClient.model(), true, response.latencyMs(),
                        response.promptTokens(), response.completionTokens(), null);
                auditService.logCurrent("AI_GENERATE", "STUDY", study.getId(),
                        "AI 生成报告草稿（" + aiClient.model() + "，" + response.latencyMs() + "ms）");
                AiGenerateResult result = toResult(parsed, "DEEPSEEK", aiClient.model(), response.latencyMs(), inv.getId());
                result.setFallback(false);
                result.setFallbackReason(null);
                return result;
            } catch (Exception e) {
                long elapsed = Math.max(0, (System.nanoTime() - started) / 1_000_000);
                String reason = humanError(e);
                recordInvocation(study.getId(), req.getReportId(), "REPORT_GENERATE", "DEEPSEEK",
                        aiClient.model(), false, elapsed, null, null, reason);
                fallbackReason = "模型调用失败，已回退本地演示引擎：" + reason;
            }
        } else {
            fallbackReason = "未配置 AI_API_KEY，使用本地演示引擎";
        }
        return generateDemo(study, patient, report, template, fallbackReason);
    }

    private AiGenerateResult generateDemo(Study study, Patient patient, Report report, ReportTemplate template, String fallbackReason) {
        long started = System.nanoTime();
        String input = study.getInputFindings() == null ? "" : study.getInputFindings().trim();
        String tplFindings = template == null ? null : fillTemplate(template.getFindingsTemplate(), study, patient, input);
        String tplImpression = template == null ? null : fillTemplate(template.getImpressionTemplate(), study, patient, input);
        String tplRecommendation = template == null ? null : fillTemplate(template.getRecommendationTemplate(), study, patient, input);

        String findings;
        String impression;
        String recommendation;
        boolean useTemplate = input.isBlank() && tplFindings != null && !tplFindings.isBlank();
        if (!input.isBlank()) {
            findings = input;
        } else if (useTemplate) {
            findings = tplFindings;
        } else {
            findings = "本次检查申请未提供影像所见描述，需结合原始影像补充。";
        }
        if (useTemplate) {
            impression = isBlank(tplImpression) ? deriveImpression(findings) : tplImpression;
            recommendation = isBlank(tplRecommendation) ? deriveRecommendation(findings) : tplRecommendation;
        } else {
            impression = deriveImpression(findings);
            recommendation = deriveRecommendation(findings);
        }
        double confidence = 70.0;
        if (!input.isBlank()) {
            confidence = input.length() >= 40 ? 86.0 : 82.0;
            if (template != null) {
                confidence = Math.min(90.0, confidence + 2.0);
            }
        }
        List<String> evidence = new ArrayList<>();
        if (patient != null) {
            evidence.add("患者信息：" + patient.getName() + "，" + patient.getGender()
                    + (patient.getBirthDate() == null ? "" : "，" + age(patient) + "岁"));
        }
        evidence.add("检查项目：" + study.getModality() + " · " + study.getBodyPart() + " · " + study.getExamItem());
        if (!isBlank(study.getClinicalHistory())) {
            evidence.add("临床病史：" + TextAnalysis.preview(study.getClinicalHistory(), 70));
        }
        if (!input.isBlank()) {
            evidence.add("申请所见：" + TextAnalysis.preview(input, 70));
        }
        if (template != null) {
            evidence.add("参考模板：" + template.getName());
        }
        if (report != null && !isBlank(report.getFindings())) {
            evidence.add("当前草稿已有内容，生成结果供对照修改");
        }
        if (evidence.size() > 5) {
            evidence = new ArrayList<>(evidence.subList(0, 5));
        }
        long latencyMs = Math.max(1, (System.nanoTime() - started) / 1_000_000);
        AiInvocation inv = recordInvocation(study.getId(), report == null ? null : report.getId(),
                "REPORT_GENERATE", "DEMO", "demo-rule-v1", true, latencyMs, null, null, null);
        auditService.logCurrent("AI_GENERATE", "STUDY", study.getId(), "本地演示引擎生成报告草稿（" + latencyMs + "ms）");
        AiGenerateResult result = new AiGenerateResult();
        result.setFindings(findings);
        result.setImpression(impression);
        result.setRecommendation(recommendation);
        result.setConfidence(confidence);
        result.setEvidence(evidence);
        result.setEngine("DEMO");
        result.setModel("demo-rule-v1");
        result.setLatencyMs(latencyMs);
        result.setInvocationId(inv == null ? null : inv.getId());
        result.setFallback(true);
        result.setFallbackReason(fallbackReason);
        return result;
    }


    private AiGenerateResult toResult(Parsed parsed, String engine, String model, long latencyMs, Long invocationId) {
        AiGenerateResult result = new AiGenerateResult();
        result.setFindings(parsed.findings());
        result.setImpression(parsed.impression());
        result.setRecommendation(parsed.recommendation());
        result.setConfidence(parsed.confidence());
        result.setEvidence(parsed.evidence());
        result.setEngine(engine);
        result.setModel(model);
        result.setLatencyMs(latencyMs);
        result.setInvocationId(invocationId);
        return result;
    }

    private Parsed parseReport(String content) {
        JsonNode root;
        try {
            root = objectMapper.readTree(extractJson(content));
        } catch (Exception e) {
            throw new IllegalArgumentException("模型返回内容无法解析为 JSON");
        }
        String findings = root.path("findings").asText("").trim();
        String impression = root.path("impression").asText("").trim();
        String recommendation = root.path("recommendation").asText("").trim();
        if (findings.isBlank() || impression.isBlank()) {
            throw new IllegalArgumentException("模型返回的报告草稿缺少必要字段");
        }
        double confidence = 80.0;
        JsonNode c = root.path("confidence");
        if (c.isNumber()) {
            confidence = c.asDouble();
        } else if (c.isTextual()) {
            try {
                confidence = Double.parseDouble(c.asText());
            } catch (Exception ignored) {
            }
        }
        confidence = Math.max(0, Math.min(100, confidence));
        confidence = Math.round(confidence * 10.0) / 10.0;
        List<String> evidence = new ArrayList<>();
        JsonNode ev = root.path("evidence");
        if (ev.isArray()) {
            for (JsonNode n : ev) {
                String s = n.asText("").trim();
                if (!s.isBlank()) {
                    evidence.add(s.length() > 180 ? s.substring(0, 180) : s);
                }
                if (evidence.size() >= 6) {
                    break;
                }
            }
        }
        return new Parsed(findings, impression, recommendation, confidence, evidence);
    }

    private String extractJson(String content) {
        if (content == null) {
            return "";
        }
        String s = content.trim();
        if (s.startsWith("```")) {
            int firstLine = s.indexOf('\n');
            if (firstLine >= 0) {
                s = s.substring(firstLine + 1);
            }
            int fence = s.lastIndexOf("```");
            if (fence >= 0) {
                s = s.substring(0, fence);
            }
            s = s.trim();
        }
        int start = s.indexOf('{');
        int end = s.lastIndexOf('}');
        if (start < 0 || end < start) {
            return s;
        }
        return s.substring(start, end + 1);
    }

    private String systemPrompt() {
        return """
                你是医院放射科的医学影像报告辅助书写助手。请根据提供的患者信息、检查资料和申请所见，起草一份中文医学影像诊断报告。
                要求：
                1. 只能依据已提供的资料书写，不得虚构未提供的测量值、病灶、既往史或检查结果。
                2. 使用规范、客观的医学报告语言，不要使用 Markdown 格式，不要添加标题编号。
                3. findings 写“影像所见”正文，impression 写“诊断意见”，recommendation 写“建议”。
                4. 资料不足时请在 impression 中注明“请结合临床”或“建议进一步检查”，不得编造诊断。
                5. 只能输出一个 JSON 对象，不要输出 JSON 之外的任何文字。
                JSON 格式：{"findings":"...","impression":"...","recommendation":"...","confidence":85,"evidence":["依据1","依据2"]}
                confidence 为 0-100 的数字，表示草稿可靠程度；evidence 为 2-5 条简要依据，需引用所给资料。
                """;
    }

    private String buildUserPrompt(Study study, Patient patient, Report report, ReportTemplate template) {
        StringBuilder sb = new StringBuilder();
        sb.append("【患者信息】");
        if (patient != null) {
            sb.append(patient.getName()).append("，").append(patient.getGender());
            if (patient.getBirthDate() != null) {
                sb.append("，").append(age(patient)).append("岁");
            }
            if (!isBlank(patient.getAllergyHistory())) {
                sb.append("；过敏史：").append(patient.getAllergyHistory());
            }
        } else {
            sb.append("未提供");
        }
        sb.append('\n');
        sb.append("【检查信息】检查号：").append(study.getAccessionNo())
                .append("；检查日期：").append(study.getExamDate() == null ? "" : study.getExamDate())
                .append("；模态：").append(study.getModality())
                .append("；部位：").append(study.getBodyPart())
                .append("；项目：").append(study.getExamItem()).append('\n');
        sb.append("【临床病史】").append(isBlank(study.getClinicalHistory()) ? "未提供" : study.getClinicalHistory()).append('\n');
        sb.append("【检查目的】").append(isBlank(study.getIndication()) ? "未提供" : study.getIndication()).append('\n');
        sb.append("【申请所见/输入影像所见】").append(isBlank(study.getInputFindings()) ? "未提供" : study.getInputFindings()).append('\n');
        if (report != null && (!isBlank(report.getFindings()) || !isBlank(report.getImpression()))) {
            sb.append("【当前报告草稿】\n影像所见：").append(isBlank(report.getFindings()) ? "无" : report.getFindings()).append('\n')
                    .append("诊断意见：").append(isBlank(report.getImpression()) ? "无" : report.getImpression()).append('\n');
        }
        if (template != null) {
            sb.append("【报告模板参考】").append(template.getName()).append('\n');
            if (!isBlank(template.getFindingsTemplate())) {
                sb.append("影像所见模板：").append(template.getFindingsTemplate()).append('\n');
            }
            if (!isBlank(template.getImpressionTemplate())) {
                sb.append("诊断意见模板：").append(template.getImpressionTemplate()).append('\n');
            }
            if (!isBlank(template.getRecommendationTemplate())) {
                sb.append("建议模板：").append(template.getRecommendationTemplate()).append('\n');
            }
        }
        sb.append("请基于以上资料生成结构化 JSON 报告草稿。");
        return sb.toString();
    }

    private String deriveImpression(String findings) {
        if (isBlank(findings)) {
            return "请结合临床及原始影像进一步评估。";
        }
        String t = findings;
        if (t.contains("磨玻璃")) {
            return "考虑肺磨玻璃结节，建议结合临床并随访复查。";
        }
        if (t.contains("结节")) {
            return "考虑结节，建议结合临床随访观察。";
        }
        if (t.contains("囊肿")) {
            return "考虑囊肿。";
        }
        if (t.contains("腔隙")) {
            return "考虑腔隙性脑梗死。";
        }
        if (t.contains("梗死")) {
            return "考虑脑梗死。";
        }
        if (t.contains("积液")) {
            return "考虑积液。";
        }
        if (t.contains("突出")) {
            return "考虑椎间盘突出。";
        }
        if (t.contains("斑块")) {
            return "考虑动脉粥样硬化斑块形成。";
        }
        if (t.contains("骨折")) {
            return "考虑骨折。";
        }
        if (t.contains("结石")) {
            return "考虑结石。";
        }
        if (t.contains("肌瘤")) {
            return "考虑子宫肌瘤。";
        }
        if (t.contains("炎症")) {
            return "考虑炎性病变。";
        }
        if (t.contains("纤维灶")) {
            return "考虑纤维灶。";
        }
        if (t.contains("钙化")) {
            return "考虑钙化灶。";
        }
        if (t.contains("增粗")) {
            return "考虑支气管炎性改变。";
        }
        if (!TextAnalysis.hasPositiveFinding(t)) {
            return "未见明显异常。";
        }
        return "请结合临床及影像表现综合评估。";
    }

    private String deriveRecommendation(String findings) {
        if (!isBlank(findings) && TextAnalysis.hasPositiveFinding(findings)) {
            return "建议结合临床症状及体征综合评估，必要时进一步检查或随访复查。";
        }
        return "建议结合临床，不适随诊。";
    }

    private String fillTemplate(String tpl, Study study, Patient patient, String input) {
        if (tpl == null) {
            return null;
        }
        String s = tpl;
        if (patient != null) {
            s = s.replace("{患者姓名}", patient.getName() == null ? "" : patient.getName());
            s = s.replace("{姓名}", patient.getName() == null ? "" : patient.getName());
            s = s.replace("{性别}", patient.getGender() == null ? "" : patient.getGender());
            s = s.replace("{年龄}", patient.getBirthDate() == null ? "" : String.valueOf(age(patient)));
        }
        s = s.replace("{检查项目}", study.getExamItem() == null ? "" : study.getExamItem());
        s = s.replace("{检查部位}", study.getBodyPart() == null ? "" : study.getBodyPart());
        s = s.replace("{模态}", study.getModality() == null ? "" : study.getModality());
        s = s.replace("{检查号}", study.getAccessionNo() == null ? "" : study.getAccessionNo());
        s = s.replace("{临床病史}", study.getClinicalHistory() == null ? "" : study.getClinicalHistory());
        s = s.replace("{申请所见}", input == null ? "" : input);
        s = s.replace("{影像所见}", input == null ? "" : input);
        s = s.replace("{所见}", input == null ? "" : input);
        return s.trim();
    }

    private int age(Patient p) {
        if (p == null || p.getBirthDate() == null) {
            return 0;
        }
        return Math.max(0, Period.between(p.getBirthDate(), LocalDate.now()).getYears());
    }

    private AiInvocation recordInvocation(Long studyId, Long reportId, String type, String engine, String model,
                                          boolean success, long latencyMs, Integer promptTokens, Integer completionTokens,
                                          String errorMessage) {
        AiInvocation inv = new AiInvocation();
        inv.setStudyId(studyId);
        inv.setReportId(reportId);
        inv.setInvocationType(type);
        inv.setEngine(engine);
        inv.setModel(model);
        inv.setSuccess(success);
        inv.setLatencyMs((int) Math.min(Integer.MAX_VALUE, Math.max(0, latencyMs)));
        inv.setPromptTokens(promptTokens);
        inv.setCompletionTokens(completionTokens);
        if (errorMessage != null && errorMessage.length() > 500) {
            errorMessage = errorMessage.substring(0, 500);
        }
        inv.setErrorMessage(errorMessage);
        inv.setCreatedBy(AuthContext.userId());
        invocationMapper.insert(inv);
        return inv;
    }

    private String humanError(Exception e) {
        String msg = e.getMessage();
        if (msg == null || msg.isBlank()) {
            msg = e.getClass().getSimpleName();
        }
        if (msg.length() > 300) {
            msg = msg.substring(0, 300);
        }
        return msg;
    }

    private boolean isBlank(String s) {
        return s == null || s.isBlank();
    }

    private record Parsed(String findings, String impression, String recommendation, Double confidence, List<String> evidence) {
    }

    /**
     * AI 状态摘要，供 system/ai-status 与工作台使用。
     */
    public Map<String, Object> status() {
        boolean configured = aiClient.isConfigured();
        String note = configured
                ? "已配置大模型接口（" + aiClient.provider() + "），生成时优先调用 " + aiClient.model() + "；调用失败将自动回退本地演示引擎。"
                : "未配置 AI_API_KEY，当前使用本地演示引擎生成草稿；配置环境变量 AI_API_KEY 后启用大模型。";
        java.util.LinkedHashMap<String, Object> m = new java.util.LinkedHashMap<>();
        m.put("configured", configured);
        m.put("provider", aiClient.provider());
        m.put("model", aiClient.model());
        m.put("baseUrl", aiClient.baseUrl());
        m.put("engine", configured ? "MODEL" : "DEMO");
        m.put("reasoningEffort", aiClient.reasoningEffort());
        m.put("thinkingEnabled", !"off".equals(aiClient.reasoningEffort()));
        m.put("note", note);
        return m;
    }
}
