package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.MapValues;
import com.yueying.report.dto.ReviewItem;
import com.yueying.report.dto.StudySummary;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.DashboardMapper;
import com.yueying.report.mapper.ReviewMapper;
import com.yueying.report.mapper.StudyMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class DashboardService {

    private final DashboardMapper dashboardMapper;
    private final StudyMapper studyMapper;
    private final ReviewMapper reviewMapper;
    private final AiService aiService;

    public Map<String, Object> overview() {
        SysUser user = AuthContext.require();
        LocalDate today = LocalDate.now();
        LocalDate from = today.minusDays(6);
        Map<String, Object> raw = dashboardMapper.overviewCards(today);
        Map<String, Object> cards = new LinkedHashMap<>();
        for (String key : new String[]{"totalStudies", "waiting", "draft", "submitted", "approved", "rejected", "pendingReview", "todayStudies", "approvedToday"}) {
            cards.put(key, MapValues.longVal(raw, key));
        }
        cards.put("myAssigned", dashboardMapper.countMyAssigned(user.getId()));

        List<StudySummary> myTasks = studyMapper.findMyTasks(user.getId(), 6);
        List<ReviewItem> pendingReviews;
        if ("REVIEWER".equals(user.getRole()) || "ADMIN".equals(user.getRole())) {
            pendingReviews = reviewMapper.search("pending", null, null, null, 0, 5);
        } else {
            pendingReviews = List.of();
        }
        List<StudySummary> recentStudies = studyMapper.findRecent(6);

        Map<String, Long> createdMap = toCountMap(dashboardMapper.studyCreatedByDay(from));
        Map<String, Long> approvedMap = toCountMap(dashboardMapper.approvedByDay(from));
        List<Map<String, Object>> trend = new ArrayList<>();
        for (LocalDate d = from; !d.isAfter(today); d = d.plusDays(1)) {
            String key = d.toString();
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("date", key);
            item.put("label", String.format("%02d-%02d", d.getMonthValue(), d.getDayOfMonth()));
            item.put("created", createdMap.getOrDefault(key, 0L));
            item.put("approved", approvedMap.getOrDefault(key, 0L));
            trend.add(item);
        }

        List<Map<String, Object>> modalityDistribution = new ArrayList<>();
        for (Map<String, Object> row : dashboardMapper.modalityCounts()) {
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("modality", MapValues.str(row, "modality"));
            item.put("count", MapValues.longVal(row, "cnt"));
            modalityDistribution.add(item);
        }

        Map<String, Object> qcRaw = dashboardMapper.qcOverall();
        long qcTotal = MapValues.longVal(qcRaw, "totalRecords");
        long passCount = MapValues.longVal(qcRaw, "passCount");
        Map<String, Object> qc = new LinkedHashMap<>();
        qc.put("avgScore", round1(MapValues.doubleVal(qcRaw, "avgScore")));
        qc.put("passRate", percent(passCount, qcTotal));
        qc.put("totalRecords", qcTotal);

        Map<String, Object> aiRaw = dashboardMapper.aiOverall();
        long totalInvocations = MapValues.longVal(aiRaw, "totalInvocations");
        long successCount = MapValues.longVal(aiRaw, "successCount");
        Map<String, Object> aiStatus = aiService.status();
        Map<String, Object> ai = new LinkedHashMap<>();
        ai.put("configured", aiStatus.get("configured"));
        ai.put("model", aiStatus.get("model"));
        ai.put("totalInvocations", totalInvocations);
        ai.put("successRate", percent(successCount, totalInvocations));
        ai.put("avgLatencyMs", MapValues.longVal(aiRaw, "avgLatencyMs"));

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("date", today.toString());
        data.put("cards", cards);
        data.put("myTasks", myTasks);
        data.put("pendingReviews", pendingReviews);
        data.put("recentStudies", recentStudies);
        data.put("trend", trend);
        data.put("modalityDistribution", modalityDistribution);
        data.put("qc", qc);
        data.put("ai", ai);
        return data;
    }

    public Map<String, Object> analytics(Integer daysParam) {
        int days = daysParam == null ? 14 : daysParam;
        if (days != 7 && days != 14 && days != 30) {
            throw BusinessException.badRequest("days 参数仅支持 7、14 或 30");
        }
        LocalDate today = LocalDate.now();
        LocalDate fromDate = today.minusDays(days - 1);
        LocalDateTime from = fromDate.atStartOfDay();
        LocalDateTime to = today.plusDays(1).atStartOfDay();

        Map<String, Object> raw = dashboardMapper.analyticsSummary(from, to);
        long totalStudies = MapValues.longVal(raw, "totalStudies");
        long totalReports = MapValues.longVal(raw, "totalReports");
        long aiReports = MapValues.longVal(raw, "aiReports");
        long approvedReports = MapValues.longVal(raw, "approvedReports");
        long qcTotal = MapValues.longVal(raw, "qcTotal");
        long qcPass = MapValues.longVal(raw, "passCount");
        long totalInvocations = MapValues.longVal(raw, "totalInvocations");
        long aiSuccess = MapValues.longVal(raw, "aiSuccessCount");

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("totalStudies", totalStudies);
        summary.put("totalReports", totalReports);
        summary.put("aiReports", aiReports);
        summary.put("aiRate", percent(aiReports, totalReports));
        summary.put("avgQcScore", round1(MapValues.doubleVal(raw, "avgQcScore")));
        summary.put("passRate", percent(qcPass, qcTotal));
        summary.put("approvedReports", approvedReports);
        summary.put("avgAiLatencyMs", MapValues.longVal(raw, "avgAiLatencyMs"));
        summary.put("aiSuccessRate", percent(aiSuccess, totalInvocations));
        summary.put("totalInvocations", totalInvocations);

        Map<String, Long> studiesByDay = toCountMap(dashboardMapper.periodStudiesByDay(from, to));
        Map<String, Long> reportsByDay = toCountMap(dashboardMapper.periodReportsByDay(from, to));
        Map<String, Long> approvedByDay = toCountMap(dashboardMapper.periodApprovedByDay(from, to));
        List<Map<String, Object>> trend = new ArrayList<>();
        for (LocalDate d = fromDate; !d.isAfter(today); d = d.plusDays(1)) {
            String key = d.toString();
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("date", key);
            item.put("label", String.format("%02d-%02d", d.getMonthValue(), d.getDayOfMonth()));
            item.put("studies", studiesByDay.getOrDefault(key, 0L));
            item.put("reports", reportsByDay.getOrDefault(key, 0L));
            item.put("approved", approvedByDay.getOrDefault(key, 0L));
            trend.add(item);
        }

        List<Map<String, Object>> modalityDistribution = new ArrayList<>();
        for (Map<String, Object> row : dashboardMapper.periodModalityCounts(from, to)) {
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("modality", MapValues.str(row, "modality"));
            item.put("count", MapValues.longVal(row, "cnt"));
            modalityDistribution.add(item);
        }

        Map<String, Long> qcCounts = new LinkedHashMap<>();
        qcCounts.put("PASS", 0L);
        qcCounts.put("WARN", 0L);
        qcCounts.put("FAIL", 0L);
        for (Map<String, Object> row : dashboardMapper.periodQcDistribution(from, to)) {
            String level = MapValues.str(row, "level");
            if (level != null && qcCounts.containsKey(level)) {
                qcCounts.put(level, MapValues.longVal(row, "cnt"));
            }
        }
        List<Map<String, Object>> qcDistribution = new ArrayList<>();
        for (Map.Entry<String, Long> e : qcCounts.entrySet()) {
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("level", e.getKey());
            item.put("count", e.getValue());
            qcDistribution.add(item);
        }

        List<Map<String, Object>> doctorWorkload = new ArrayList<>();
        for (Map<String, Object> row : dashboardMapper.periodDoctorWorkload(from, to)) {
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("doctorId", MapValues.longVal(row, "doctorId"));
            String dn = MapValues.str(row, "doctorName");
            item.put("doctorName", dn == null ? "未分配" : dn);
            item.put("reports", MapValues.longVal(row, "reports"));
            item.put("approved", MapValues.longVal(row, "approved"));
            item.put("avgQcScore", round1(MapValues.doubleVal(row, "avgQcScore")));
            doctorWorkload.add(item);
        }

        Map<String, long[]> aiUsageMap = new LinkedHashMap<>();
        for (Map<String, Object> row : dashboardMapper.periodAiUsage(from, to)) {
            String day = MapValues.str(row, "day");
            if (day != null) {
                aiUsageMap.put(day, new long[]{MapValues.longVal(row, "invocations"), MapValues.longVal(row, "success")});
            }
        }
        List<Map<String, Object>> aiUsage = new ArrayList<>();
        for (LocalDate d = fromDate; !d.isAfter(today); d = d.plusDays(1)) {
            String key = d.toString();
            long[] v = aiUsageMap.getOrDefault(key, new long[]{0L, 0L});
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("date", key);
            item.put("label", String.format("%02d-%02d", d.getMonthValue(), d.getDayOfMonth()));
            item.put("invocations", v[0]);
            item.put("success", v[1]);
            aiUsage.add(item);
        }

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("days", days);
        data.put("from", fromDate.toString());
        data.put("to", today.toString());
        data.put("summary", summary);
        data.put("trend", trend);
        data.put("modalityDistribution", modalityDistribution);
        data.put("qcDistribution", qcDistribution);
        data.put("doctorWorkload", doctorWorkload);
        data.put("aiUsage", aiUsage);
        return data;
    }

    private Map<String, Long> toCountMap(List<Map<String, Object>> rows) {
        Map<String, Long> result = new LinkedHashMap<>();
        if (rows == null) {
            return result;
        }
        for (Map<String, Object> row : rows) {
            String day = MapValues.str(row, "day");
            if (day != null) {
                result.put(day, MapValues.longVal(row, "cnt"));
            }
        }
        return result;
    }

    private double percent(long part, long total) {
        if (total <= 0) {
            return 0D;
        }
        return round1(part * 100.0D / total);
    }

    private double round1(double v) {
        return Math.round(v * 10.0D) / 10.0D;
    }
}
