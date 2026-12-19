package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.common.TextAnalysis;
import com.yueying.report.dto.QcIssue;
import com.yueying.report.dto.QcRecordView;
import com.yueying.report.entity.QcRecord;
import com.yueying.report.entity.Report;
import com.yueying.report.mapper.QcRecordMapper;
import com.yueying.report.mapper.ReportMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.regex.Pattern;

/**
 * 规则质控引擎 v1：从完整性、可测量性、左右侧一致性等维度给报告打分。
 */
@Service
@RequiredArgsConstructor
public class QcService {

    public static final String ENGINE = "RULE_V1";
    public static final String MODEL = "rule-v1";

    private static final Pattern PLACEHOLDER = Pattern.compile("待补充|待完善|待定|待确认|TBD|TODO", Pattern.CASE_INSENSITIVE);

    private final QcRecordMapper qcRecordMapper;
    private final ReportMapper reportMapper;
    private final AuditService auditService;
    private final ObjectMapper objectMapper;

    @Transactional
    public QcRecordView runQc(Report report) {
        String findings = nvl(report.getFindings()).trim();
        String impression = nvl(report.getImpression()).trim();
        String recommendation = nvl(report.getRecommendation()).trim();

        List<QcIssue> issues = new ArrayList<>();
        int[] score = {100};

        if (findings.isEmpty()) {
            add(issues, score, "FINDINGS_EMPTY", "HIGH", "影像所见为空，请补充检查描述。", 45);
        } else if (findings.length() < 20) {
            add(issues, score, "FINDINGS_SHORT", "MEDIUM", "影像所见描述过于简短（不足 20 字），请补充具体征象。", 10);
        }
        if (impression.isEmpty()) {
            add(issues, score, "IMPRESSION_EMPTY", "HIGH", "诊断意见为空，请补充诊断结论。", 45);
        } else if (impression.length() < 8) {
            add(issues, score, "IMPRESSION_SHORT", "MEDIUM", "诊断意见过于简短，请明确诊断结论。", 6);
        }

        boolean positive = TextAnalysis.hasPositiveFinding(findings);
        if (positive && !TextAnalysis.hasMeasurement(findings)) {
            add(issues, score, "MEASUREMENT_MISSING", "MEDIUM", "存在阳性发现但未记录具体测量值，请补充大小、范围等测量信息。", 8);
        }
        if (positive && recommendation.isEmpty()) {
            add(issues, score, "RECOMMENDATION_MISSING", "LOW", "存在阳性发现，建议补充随访或进一步检查建议。", 5);
        }

        String findingSide = sideOf(findings);
        String impressionSide = sideOf(impression);
        if (findingSide != null && impressionSide != null && !findingSide.equals(impressionSide)) {
            add(issues, score, "LATERALITY_CONFLICT", "HIGH", "影像所见与诊断意见的左右侧不一致，请核对。", 20);
        }

        boolean normalFindings = findings.contains("未见明显异常") || findings.contains("未见异常")
                || findings.contains("未见明显病变") || findings.contains("无明显异常") || findings.contains("未见明显阳性");
        if (normalFindings && !TextAnalysis.hasPositiveFinding(findings) && TextAnalysis.hasPositiveFinding(impression)) {
            add(issues, score, "DIAGNOSIS_CONFLICT", "HIGH", "影像所见未见明显异常，但诊断意见提示阳性结论，请核对。", 25);
        }

        if (PLACEHOLDER.matcher(findings + "\n" + impression + "\n" + recommendation).find()) {
            add(issues, score, "PLACEHOLDER", "MEDIUM", "报告仍含占位性表述（如“待补充”），请完善后再提交。", 12);
        }

        int finalScore = Math.max(0, Math.min(100, score[0]));
        issues.sort(Comparator.comparingInt(i -> severityRank(i.severity())));
        String level = finalScore >= 85 ? "PASS" : finalScore >= 70 ? "WARN" : "FAIL";
        String summary = buildSummary(finalScore, level, issues);
        String issuesJson = toJson(issues);

        QcRecord record = new QcRecord();
        record.setReportId(report.getId());
        record.setScore(finalScore);
        record.setLevel(level);
        record.setSummary(summary);
        record.setIssuesJson(issuesJson);
        record.setEngine(ENGINE);
        record.setModel(MODEL);
        qcRecordMapper.insert(record);

        report.setQcScore(finalScore);
        report.setQcLevel(level);
        report.setQcSummary(summary);
        reportMapper.update(report);

        auditService.logCurrent("QC_RUN", "REPORT", report.getId(), "质控得分 " + finalScore + "（" + level + "）");
        QcRecord saved = qcRecordMapper.findById(record.getId());
        return toView(saved == null ? record : saved);
    }

    public List<QcRecordView> listByReport(Long reportId) {
        List<QcRecordView> list = new ArrayList<>();
        for (QcRecord r : qcRecordMapper.findByReportId(reportId)) {
            list.add(toView(r));
        }
        return list;
    }

    public QcRecordView toView(QcRecord r) {
        QcRecordView v = new QcRecordView();
        v.setId(r.getId());
        v.setReportId(r.getReportId());
        v.setScore(r.getScore());
        v.setLevel(r.getLevel());
        v.setSummary(r.getSummary());
        v.setIssues(parseIssues(r.getIssuesJson()));
        v.setEngine(r.getEngine());
        v.setModel(r.getModel());
        v.setCreatedAt(r.getCreatedAt());
        return v;
    }

    private List<QcIssue> parseIssues(String json) {
        List<QcIssue> list = new ArrayList<>();
        if (json == null || json.isBlank()) {
            return list;
        }
        try {
            JsonNode arr = objectMapper.readTree(json);
            if (arr != null && arr.isArray()) {
                for (JsonNode n : arr) {
                    list.add(new QcIssue(n.path("code").asText(""), n.path("severity").asText("LOW"), n.path("message").asText("")));
                }
            }
        } catch (Exception ignored) {
        }
        return list;
    }

    private String toJson(List<QcIssue> issues) {
        try {
            return objectMapper.writeValueAsString(issues);
        } catch (Exception e) {
            return "[]";
        }
    }

    private String buildSummary(int score, String level, List<QcIssue> issues) {
        String s;
        if ("PASS".equals(level)) {
            s = "质控通过（" + score + " 分）：共检查 8 项规则，未发现明显问题。";
        } else if ("WARN".equals(level)) {
            String top = issues.isEmpty() ? "请核对报告内容" : issues.get(0).message();
            s = "质控提示（" + score + " 分）：存在 " + issues.size() + " 项需关注问题。首要问题：" + top;
        } else {
            String top = issues.isEmpty() ? "请补充报告内容" : issues.get(0).message();
            s = "质控未通过（" + score + " 分）：" + top + " 共 " + issues.size() + " 项问题，请修改后重新提交。";
        }
        return s.length() <= 500 ? s : s.substring(0, 500);
    }

    private void add(List<QcIssue> issues, int[] score, String code, String severity, String message, int deduct) {
        issues.add(new QcIssue(code, severity, message));
        score[0] -= deduct;
    }

    private int severityRank(String severity) {
        if ("HIGH".equals(severity)) {
            return 0;
        }
        if ("MEDIUM".equals(severity)) {
            return 1;
        }
        return 2;
    }

    private String sideOf(String text) {
        boolean left = text.contains("左");
        boolean right = text.contains("右");
        if (left && !right) {
            return "L";
        }
        if (right && !left) {
            return "R";
        }
        return null;
    }

    private String nvl(String s) {
        return s == null ? "" : s;
    }
}
