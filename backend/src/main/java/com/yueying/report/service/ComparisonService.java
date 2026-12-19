package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.TextAnalysis;
import com.yueying.report.dto.ComparisonChange;
import com.yueying.report.dto.ComparisonView;
import com.yueying.report.dto.Requests;
import com.yueying.report.entity.AiInvocation;
import com.yueying.report.entity.ComparisonRecord;
import com.yueying.report.entity.Report;
import com.yueying.report.entity.Study;
import com.yueying.report.mapper.AiInvocationMapper;
import com.yueying.report.mapper.ComparisonMapper;
import com.yueying.report.mapper.ReportMapper;
import com.yueying.report.mapper.StudyMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

@Service
@RequiredArgsConstructor
public class ComparisonService {

    private static final List<String> VALID_TRENDS = List.of("NEW", "PROGRESS", "IMPROVE", "STABLE", "RESOLVED", "UNKNOWN");
    private static final DateTimeFormatter DATE_FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd");

    private final ComparisonMapper comparisonMapper;
    private final StudyMapper studyMapper;
    private final ReportMapper reportMapper;
    private final AiInvocationMapper invocationMapper;
    private final AiClient aiClient;
    private final AuditService auditService;
    private final ObjectMapper objectMapper;

    public List<ComparisonView> listByStudy(Long studyId) {
        List<ComparisonRecord> records = comparisonMapper.findByStudyId(studyId);
        List<ComparisonView> views = new ArrayList<>();
        for (ComparisonRecord record : records) {
            views.add(toView(record));
        }
        return views;
    }

    public ComparisonView create(Requests.ComparisonRequest req) {
        if (req == null || req.getStudyId() == null || req.getPriorStudyId() == null) {
            throw BusinessException.badRequest("当前检查与既往检查不能为空");
        }
        if (req.getStudyId().equals(req.getPriorStudyId())) {
            throw BusinessException.badRequest("不能与当前检查自身进行对比");
        }
        Study current = studyMapper.findById(req.getStudyId());
        if (current == null) {
            throw BusinessException.notFound("当前检查不存在");
        }
        Study prior = studyMapper.findById(req.getPriorStudyId());
        if (prior == null) {
            throw BusinessException.notFound("既往检查不存在");
        }
        if (!current.getPatientId().equals(prior.getPatientId())) {
            throw BusinessException.badRequest("只能选择同一患者的既往检查进行对比");
        }
        if (!current.getBodyPart().equals(prior.getBodyPart())) {
            throw BusinessException.badRequest("仅支持同检查部位的既往检查对比");
        }
        if (prior.getExamDate() == null || current.getExamDate() == null || !prior.getExamDate().isBefore(current.getExamDate())) {
            throw BusinessException.badRequest("既往检查的检查日期必须早于当前检查");
        }
        Report currentReport = reportMapper.findByStudyId(current.getId());
        Report priorReport = reportMapper.findByStudyId(prior.getId());
        String currentFindings = firstNonBlank(currentReport == null ? null : currentReport.getFindings(), current.getInputFindings());
        String currentImpression = currentReport == null ? "" : nvl(currentReport.getImpression());
        String priorFindings = firstNonBlank(priorReport == null ? null : priorReport.getFindings(), prior.getInputFindings());
        String priorImpression = priorReport == null ? "" : nvl(priorReport.getImpression());
        if (currentFindings.isBlank() && currentImpression.isBlank()) {
            throw BusinessException.badRequest("当前检查缺少可对比的影像文本，请先书写报告或补充申请所见");
        }
        if (priorFindings.isBlank() && priorImpression.isBlank()) {
            throw BusinessException.badRequest("既往检查缺少可对比的影像文本，无法进行对比");
        }

        String systemPrompt = systemPrompt();
        String userPrompt = buildUserPrompt(current, prior, currentFindings, currentImpression, priorFindings, priorImpression);
        String fallbackReason = null;
        if (aiClient.isConfigured()) {
            long started = System.nanoTime();
            try {
                AiClient.AiResponse response = aiClient.chat(systemPrompt, userPrompt);
                ParsedComparison parsed = parseResponse(response.content());
                recordInvocation(current.getId(), currentReport == null ? null : currentReport.getId(),
                        "COMPARISON", "DEEPSEEK", aiClient.model(), true, response.latencyMs(),
                        response.promptTokens(), response.completionTokens(), null);
                return save(current, currentReport, prior, parsed.summary(), parsed.changes(), "DEEPSEEK");
            } catch (Exception e) {
                long elapsed = Math.max(0, (System.nanoTime() - started) / 1_000_000);
                String reason = humanError(e);
                recordInvocation(current.getId(), currentReport == null ? null : currentReport.getId(),
                        "COMPARISON", "DEEPSEEK", aiClient.model(), false, elapsed, null, null, reason);
                fallbackReason = reason;
            }
        }
        ParsedComparison demo = demoCompare(current, prior, currentFindings, currentImpression, priorFindings, priorImpression);
        long started = System.nanoTime();
        recordInvocation(current.getId(), currentReport == null ? null : currentReport.getId(),
                "COMPARISON", "DEMO", "demo-compare-v1", true,
                Math.max(1, (System.nanoTime() - started) / 1_000_000), null, null, null);
        return save(current, currentReport, prior, demo.summary(), demo.changes(), "DEMO");
    }

    private ComparisonView save(Study current, Report currentReport, Study prior, String summary, List<ComparisonChange> changes, String engine) {
        ComparisonRecord record = new ComparisonRecord();
        record.setStudyId(current.getId());
        record.setReportId(currentReport == null ? null : currentReport.getId());
        record.setPriorStudyId(prior.getId());
        record.setPriorExamDate(prior.getExamDate());
        record.setSummary(summary.length() > 1000 ? summary.substring(0, 1000) : summary);
        try {
            record.setChangesJson(objectMapper.writeValueAsString(changes));
        } catch (Exception e) {
            record.setChangesJson("[]");
        }
        record.setEngine(engine);
        record.setCreatedBy(AuthContext.userId());
        comparisonMapper.insert(record);
        auditService.logCurrent("COMPARISON_RUN", "STUDY", current.getId(),
                "对比检查 " + current.getAccessionNo() + " 与 " + prior.getAccessionNo() + "（" + engine + "）");
        List<ComparisonRecord> records = comparisonMapper.findByStudyId(current.getId());
        if (!records.isEmpty()) {
            return toView(records.get(0));
        }
        record.setCreatedAt(LocalDateTime.now());
        return toView(record);
    }

    private ComparisonView toView(ComparisonRecord r) {
        ComparisonView v = new ComparisonView();
        v.setId(r.getId());
        v.setStudyId(r.getStudyId());
        v.setReportId(r.getReportId());
        v.setPriorStudyId(r.getPriorStudyId());
        v.setPriorExamDate(r.getPriorExamDate());
        v.setSummary(r.getSummary());
        v.setChanges(parseChanges(r.getChangesJson()));
        v.setCreatedAt(r.getCreatedAt());
        return v;
    }

    private List<ComparisonChange> parseChanges(String json) {
        List<ComparisonChange> list = new ArrayList<>();
        if (json == null || json.isBlank()) {
            return list;
        }
        try {
            JsonNode root = objectMapper.readTree(json);
            if (root.isArray()) {
                for (JsonNode n : root) {
                    String item = n.path("item").asText("").trim();
                    String prior = n.path("prior").asText("").trim();
                    String current = n.path("current").asText("").trim();
                    String trend = n.path("trend").asText("UNKNOWN").trim().toUpperCase(Locale.ROOT);
                    if (!VALID_TRENDS.contains(trend)) {
                        trend = "UNKNOWN";
                    }
                    String note = n.path("note").asText("").trim();
                    list.add(new ComparisonChange(item, prior, current, trend, note));
                }
            }
        } catch (Exception ignored) {
        }
        return list;
    }

    private ParsedComparison parseResponse(String content) {
        JsonNode root;
        try {
            root = objectMapper.readTree(extractJson(content));
        } catch (Exception e) {
            throw new IllegalArgumentException("模型返回内容无法解析为 JSON");
        }
        String summary = root.path("summary").asText("").trim();
        if (summary.isBlank()) {
            throw new IllegalArgumentException("模型返回的对比小结为空");
        }
        JsonNode arr = root.path("changes");
        if (!arr.isArray() || arr.isEmpty()) {
            throw new IllegalArgumentException("模型返回的对比条目为空");
        }
        List<ComparisonChange> changes = new ArrayList<>();
        for (JsonNode n : arr) {
            if (changes.size() >= 12) {
                break;
            }
            String item = n.path("item").asText("").trim();
            String prior = n.path("prior").asText("").trim();
            String current = n.path("current").asText("").trim();
            String trend = n.path("trend").asText("UNKNOWN").trim().toUpperCase(Locale.ROOT);
            if (!VALID_TRENDS.contains(trend)) {
                trend = "UNKNOWN";
            }
            String note = n.path("note").asText("").trim();
            if (item.isBlank()) {
                item = "影像征象";
            }
            changes.add(new ComparisonChange(item, prior, current, trend, note));
        }
        return new ParsedComparison(summary, changes);
    }

    private ParsedComparison demoCompare(Study current, Study prior, String currentFindings, String currentImpression,
                                         String priorFindings, String priorImpression) {
        Double curMm = TextAnalysis.extractFirstMeasurementMm(currentFindings);
        Double prevMm = TextAnalysis.extractFirstMeasurementMm(priorFindings);
        if (curMm == null) {
            curMm = TextAnalysis.extractFirstMeasurementMm(currentImpression);
        }
        if (prevMm == null) {
            prevMm = TextAnalysis.extractFirstMeasurementMm(priorImpression);
        }
        boolean curPos = TextAnalysis.hasPositiveFinding(currentFindings) || TextAnalysis.hasPositiveFinding(currentImpression);
        boolean prevPos = TextAnalysis.hasPositiveFinding(priorFindings) || TextAnalysis.hasPositiveFinding(priorImpression);
        String trend;
        String measureNote;
        if (curMm != null && prevMm != null) {
            double diff = curMm - prevMm;
            if (diff > 0.5) {
                trend = "PROGRESS";
                measureNote = "测量值由约 " + fmt(prevMm) + " mm 增至约 " + fmt(curMm) + " mm，范围增大。";
            } else if (diff < -0.5) {
                trend = "IMPROVE";
                measureNote = "测量值由约 " + fmt(prevMm) + " mm 缩小至约 " + fmt(curMm) + " mm。";
            } else {
                trend = "STABLE";
                measureNote = "测量值约 " + fmt(prevMm) + " mm 至 " + fmt(curMm) + " mm，大小相仿。";
            }
        } else if (prevPos && !curPos) {
            trend = "RESOLVED";
            measureNote = "既往描述的阳性征象在本次检查中未见明确显示。";
        } else if (!prevPos && curPos) {
            trend = "NEW";
            measureNote = "本次检查新见阳性征象，既往检查未见明确描述。";
        } else if (!prevPos && !curPos) {
            trend = "STABLE";
            measureNote = "两次检查均未见明确阳性征象。";
        } else {
            trend = "UNKNOWN";
            measureNote = "两次检查均见阳性描述，但缺乏可量化测量值，需结合原始影像判断。";
        }
        String priorDate = prior.getExamDate() == null ? "既往" : prior.getExamDate().format(DATE_FMT);
        String overall;
        if ("PROGRESS".equals(trend)) {
            overall = "与 " + priorDate + " 旧片相比，主要影像征象呈进展趋势，范围较前增大。";
        } else if ("IMPROVE".equals(trend)) {
            overall = "与 " + priorDate + " 旧片相比，主要影像征象较前缩小，呈好转趋势。";
        } else if ("STABLE".equals(trend)) {
            overall = "与 " + priorDate + " 旧片相比，主要影像征象大小及形态相仿，未见明确变化。";
        } else if ("NEW".equals(trend)) {
            overall = "与 " + priorDate + " 旧片相比，本次检查新见阳性征象。";
        } else if ("RESOLVED".equals(trend)) {
            overall = "与 " + priorDate + " 旧片相比，原阳性征象本次未见明确显示。";
        } else {
            overall = "与 " + priorDate + " 旧片相比，影像表现存在一定变化，但缺乏可量化依据。";
        }
        String suggestion;
        if ("PROGRESS".equals(trend)) {
            suggestion = "建议结合临床进一步评估。";
        } else if ("IMPROVE".equals(trend)) {
            suggestion = "建议结合临床继续随访观察。";
        } else if ("NEW".equals(trend)) {
            suggestion = "建议结合临床及病史进一步评估。";
        } else {
            suggestion = "建议结合临床及原始影像综合评估。";
        }
        String summary = overall + measureNote + suggestion;
        if (summary.length() > 1000) {
            summary = summary.substring(0, 1000);
        }
        List<ComparisonChange> changes = new ArrayList<>();
        changes.add(new ComparisonChange("主要影像征象", TextAnalysis.preview(priorFindings, 140),
                TextAnalysis.preview(currentFindings, 140), trend, measureNote));
        String diagTrend = trend;
        if (!priorImpression.isBlank() && priorImpression.trim().equals(currentImpression.trim())) {
            diagTrend = "STABLE";
        }
        changes.add(new ComparisonChange("诊断意见", TextAnalysis.preview(priorImpression, 140),
                TextAnalysis.preview(currentImpression, 140), diagTrend,
                "STABLE".equals(diagTrend) ? "两次检查诊断意见相仿。" : "依据影像所见变化趋势归纳，请结合临床。"));
        return new ParsedComparison(summary, changes);
    }

    private String buildUserPrompt(Study current, Study prior, String currentFindings, String currentImpression,
                                   String priorFindings, String priorImpression) {
        StringBuilder sb = new StringBuilder();
        sb.append("【当前检查】检查号：").append(current.getAccessionNo())
                .append("；日期：").append(current.getExamDate() == null ? "" : current.getExamDate())
                .append("；模态：").append(current.getModality())
                .append("；部位：").append(current.getBodyPart())
                .append("；项目：").append(current.getExamItem()).append('\n');
        sb.append("当前影像所见：").append(currentFindings.isBlank() ? "未提供" : currentFindings).append('\n');
        sb.append("当前诊断意见：").append(currentImpression.isBlank() ? "未提供" : currentImpression).append('\n');
        sb.append("【既往检查】检查号：").append(prior.getAccessionNo())
                .append("；日期：").append(prior.getExamDate() == null ? "" : prior.getExamDate())
                .append("；模态：").append(prior.getModality())
                .append("；部位：").append(prior.getBodyPart())
                .append("；项目：").append(prior.getExamItem()).append('\n');
        sb.append("既往影像所见：").append(priorFindings.isBlank() ? "未提供" : priorFindings).append('\n');
        sb.append("既往诊断意见：").append(priorImpression.isBlank() ? "未提供" : priorImpression).append('\n');
        sb.append("请对比两次检查的影像所见与诊断意见，给出对比小结和结构化变化条目。trend 只能取 NEW、PROGRESS、IMPROVE、STABLE、RESOLVED、UNKNOWN。");
        return sb.toString();
    }

    private String systemPrompt() {
        return """
                你是医学影像对比分析助手。请根据当前检查与既往检查的影像所见及诊断意见，输出中文结构化对比结果。
                要求：
                1. 只能依据给出的两次检查资料进行对比，不得虚构未提供的测量值或诊断。
                2. 如给出了可比较的测量值，应引用测量值判断变化；没有测量依据时不要臆断，可将 trend 设为 UNKNOWN。
                3. 仅输出一个 JSON 对象，不要输出其他文字。
                JSON 格式：{"summary":"对比小结","changes":[{"item":"条目名称","prior":"既往表现","current":"当前表现","trend":"PROGRESS","note":"变化说明"}]}
                trend 只能取：NEW、PROGRESS、IMPROVE、STABLE、RESOLVED、UNKNOWN。
                changes 至少包含主要影像征象与诊断意见两条。
                """;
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
        return msg.length() > 300 ? msg.substring(0, 300) : msg;
    }

    private String firstNonBlank(String a, String b) {
        if (a != null && !a.isBlank()) {
            return a.trim();
        }
        if (b != null && !b.isBlank()) {
            return b.trim();
        }
        return "";
    }

    private String nvl(String s) {
        return s == null ? "" : s;
    }

    private String fmt(Double v) {
        return String.format(Locale.ROOT, "%.1f", v);
    }

    private record ParsedComparison(String summary, List<ComparisonChange> changes) {
    }
}
