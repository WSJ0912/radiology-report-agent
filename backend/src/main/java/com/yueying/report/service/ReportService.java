package com.yueying.report.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.dto.QcRecordView;
import com.yueying.report.dto.ReportView;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.Version;
import com.yueying.report.entity.Report;
import com.yueying.report.entity.ReportVersion;
import com.yueying.report.entity.Study;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.ReportMapper;
import com.yueying.report.mapper.StudyMapper;
import com.yueying.report.mapper.SysUserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class ReportService {

    private final ReportMapper reportMapper;
    private final StudyMapper studyMapper;
    private final SysUserMapper userMapper;
    private final QcService qcService;
    private final AuditService auditService;
    private final ObjectMapper objectMapper;

    public ReportView findByStudy(Long studyId) {
        return toView(reportMapper.findByStudyId(studyId));
    }

    @Transactional
    public ReportView create(Requests.ReportRequest req) {
        if (req == null || req.getStudyId() == null) {
            throw BusinessException.badRequest("检查 ID 不能为空");
        }
        Study study = studyMapper.findById(req.getStudyId());
        if (study == null) {
            throw BusinessException.notFound("检查不存在");
        }
        if (reportMapper.findByStudyId(study.getId()) != null) {
            throw BusinessException.conflict("该检查已存在报告，请直接编辑");
        }
        SysUser current = AuthContext.require();
        boolean ai = Boolean.TRUE.equals(req.getAiGenerated());
        Report report = new Report();
        report.setStudyId(study.getId());
        report.setDoctorId(study.getAssignedDoctorId() != null ? study.getAssignedDoctorId() : current.getId());
        report.setStatus("DRAFT");
        report.setFindings(nvl(req.getFindings()));
        report.setImpression(nvl(req.getImpression()));
        report.setRecommendation(nvl(req.getRecommendation()));
        report.setAiGenerated(ai);
        report.setAiConfidence(req.getAiConfidence());
        report.setAiEvidence(toJson(req.getAiEvidence()));
        report.setAiTemplateId(req.getAiTemplateId());
        report.setCurrentVersion(1);
        reportMapper.insert(report);

        ReportVersion v = new ReportVersion();
        v.setReportId(report.getId());
        v.setVersionNo(1);
        v.setFindings(report.getFindings());
        v.setImpression(report.getImpression());
        v.setRecommendation(report.getRecommendation());
        v.setChangeSource(ai ? "AI" : "INITIAL");
        v.setChangeNote(ai ? "AI 辅助生成初稿" : "新建报告");
        v.setCreatedBy(current.getId());
        reportMapper.insertVersion(v);

        study.setStatus("DRAFT");
        if (study.getAssignedDoctorId() == null) {
            study.setAssignedDoctorId(current.getId());
        }
        studyMapper.update(study);
        auditService.logCurrent("REPORT_SAVE", "REPORT", report.getId(), "新建报告（检查号 " + study.getAccessionNo() + "）");
        return toView(reportMapper.findById(report.getId()));
    }

    @Transactional
    public ReportView update(Long id, Requests.ReportRequest req) {
        Report report = requireReport(id);
        if (!"DRAFT".equals(report.getStatus()) && !"REJECTED".equals(report.getStatus())) {
            throw BusinessException.conflict("当前报告状态不可修改，仅草稿或已退回的报告可编辑");
        }
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        if (req.getFindings() != null) {
            report.setFindings(req.getFindings());
        }
        if (req.getImpression() != null) {
            report.setImpression(req.getImpression());
        }
        if (req.getRecommendation() != null) {
            report.setRecommendation(req.getRecommendation());
        }
        boolean aiRequested = Boolean.TRUE.equals(req.getAiGenerated());
        if (aiRequested) {
            report.setAiGenerated(true);
        }
        if (req.getAiConfidence() != null) {
            report.setAiConfidence(req.getAiConfidence());
        }
        if (req.getAiEvidence() != null) {
            report.setAiEvidence(toJson(req.getAiEvidence()));
        }
        if (req.getAiTemplateId() != null) {
            report.setAiTemplateId(req.getAiTemplateId());
        }
        int newVersion = (report.getCurrentVersion() == null ? 0 : report.getCurrentVersion()) + 1;
        report.setCurrentVersion(newVersion);
        if ("REJECTED".equals(report.getStatus())) {
            report.setStatus("DRAFT");
        }
        reportMapper.update(report);

        ReportVersion v = new ReportVersion();
        v.setReportId(report.getId());
        v.setVersionNo(newVersion);
        v.setFindings(report.getFindings());
        v.setImpression(report.getImpression());
        v.setRecommendation(report.getRecommendation());
        v.setChangeSource(aiRequested ? "AI" : "MANUAL");
        v.setChangeNote(aiRequested ? "AI 辅助修订" : "手动修订报告内容");
        v.setCreatedBy(AuthContext.userId());
        reportMapper.insertVersion(v);

        Study study = studyMapper.findById(report.getStudyId());
        if (study != null && !"DRAFT".equals(study.getStatus())) {
            study.setStatus("DRAFT");
            studyMapper.update(study);
        }
        auditService.logCurrent("REPORT_SAVE", "REPORT", report.getId(), "保存报告（v" + newVersion + "）");
        return toView(reportMapper.findById(report.getId()));
    }

    @Transactional(noRollbackFor = BusinessException.class)
    public Map<String, Object> submit(Long id) {
        Report report = requireReport(id);
        if (!"DRAFT".equals(report.getStatus()) && !"REJECTED".equals(report.getStatus())) {
            throw BusinessException.conflict("当前报告状态不可提交审核，请确认报告为草稿或已退回状态");
        }
        QcRecordView qc = qcService.runQc(report);
        if ("FAIL".equals(qc.getLevel())) {
            String top = qc.getIssues() == null || qc.getIssues().isEmpty()
                    ? "请补充报告内容" : qc.getIssues().get(0).message();
            if (top.endsWith("。")) {
                top = top.substring(0, top.length() - 1);
            }
            throw BusinessException.unprocessable("质控未通过（" + qc.getScore() + " 分）：" + top + "。请修改后重新提交。");
        }
        SysUser current = AuthContext.require();
        report.setStatus("SUBMITTED");
        report.setDoctorId(current.getId());
        report.setSubmittedAt(LocalDateTime.now());
        report.setReviewerId(null);
        report.setReviewedAt(null);
        report.setReviewComment(null);
        reportMapper.update(report);

        Study study = studyMapper.findById(report.getStudyId());
        if (study != null) {
            study.setStatus("SUBMITTED");
            if (study.getAssignedDoctorId() == null) {
                study.setAssignedDoctorId(current.getId());
            }
            studyMapper.update(study);
        }
        auditService.logCurrent("REPORT_SUBMIT", "REPORT", report.getId(), "提交报告审核，质控 " + qc.getScore() + " 分");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("report", toView(reportMapper.findById(report.getId())));
        data.put("qc", qc);
        return data;
    }

    @Transactional
    public ReportView review(Long id, Requests.ReviewRequest req) {
        SysUser current = AuthContext.require();
        if (!"REVIEWER".equals(current.getRole()) && !"ADMIN".equals(current.getRole())) {
            throw BusinessException.forbidden("无权限执行审核操作");
        }
        Report report = requireReport(id);
        if (!"SUBMITTED".equals(report.getStatus())) {
            throw BusinessException.conflict("该报告当前不在待审核状态");
        }
        String decision = req == null || req.getDecision() == null ? "" : req.getDecision().trim().toUpperCase();
        if (!"APPROVE".equals(decision) && !"REJECT".equals(decision)) {
            throw BusinessException.badRequest("审核结论无效，应为 APPROVE 或 REJECT");
        }
        String comment = req.getComment() == null ? "" : req.getComment().trim();
        if ("REJECT".equals(decision) && comment.length() < 2) {
            throw BusinessException.badRequest("退回报告时请填写至少 2 个字的审核意见");
        }
        if (comment.length() > 1000) {
            throw BusinessException.badRequest("审核意见不能超过 1000 个字符");
        }
        LocalDateTime now = LocalDateTime.now();
        report.setStatus("APPROVE".equals(decision) ? "APPROVED" : "REJECTED");
        report.setReviewerId(current.getId());
        report.setReviewedAt(now);
        report.setReviewComment(comment.isEmpty() ? null : comment);
        reportMapper.update(report);

        Study study = studyMapper.findById(report.getStudyId());
        if (study != null) {
            study.setStatus(report.getStatus());
            studyMapper.update(study);
        }
        if ("APPROVE".equals(decision)) {
            auditService.logCurrent("REPORT_APPROVE", "REPORT", report.getId(), "审核通过报告" + (comment.isEmpty() ? "" : "：" + comment));
        } else {
            auditService.logCurrent("REPORT_REJECT", "REPORT", report.getId(), "退回报告：" + comment);
        }
        return toView(reportMapper.findById(report.getId()));
    }

    public List<Version> versions(Long reportId) {
        requireReport(reportId);
        return reportMapper.listVersions(reportId);
    }

    @Transactional
    public ReportView restore(Long reportId, Integer versionNo) {
        Report report = requireReport(reportId);
        if (!"DRAFT".equals(report.getStatus()) && !"REJECTED".equals(report.getStatus())) {
            throw BusinessException.conflict("当前报告状态不可恢复历史版本，仅草稿或已退回的报告可操作");
        }
        Version version = reportMapper.findVersion(reportId, versionNo);
        if (version == null) {
            throw BusinessException.notFound("历史版本不存在");
        }
        int newVersion = (report.getCurrentVersion() == null ? 0 : report.getCurrentVersion()) + 1;
        report.setFindings(version.getFindings());
        report.setImpression(version.getImpression());
        report.setRecommendation(version.getRecommendation());
        report.setCurrentVersion(newVersion);
        if ("REJECTED".equals(report.getStatus())) {
            report.setStatus("DRAFT");
        }
        reportMapper.update(report);

        ReportVersion v = new ReportVersion();
        v.setReportId(reportId);
        v.setVersionNo(newVersion);
        v.setFindings(version.getFindings());
        v.setImpression(version.getImpression());
        v.setRecommendation(version.getRecommendation());
        v.setChangeSource("RESTORE");
        v.setChangeNote("恢复至 v" + versionNo);
        v.setCreatedBy(AuthContext.userId());
        reportMapper.insertVersion(v);

        Study study = studyMapper.findById(report.getStudyId());
        if (study != null && !"DRAFT".equals(study.getStatus())) {
            study.setStatus("DRAFT");
            studyMapper.update(study);
        }
        auditService.logCurrent("REPORT_SAVE", "REPORT", reportId, "恢复历史版本 v" + versionNo + "，生成 v" + newVersion);
        return toView(reportMapper.findById(reportId));
    }

    @Transactional
    public QcRecordView runQc(Long id) {
        Report report = requireReport(id);
        return qcService.runQc(report);
    }

    public List<QcRecordView> qcs(Long reportId) {
        return qcService.listByReport(reportId);
    }

    public ReportView toView(Report r) {
        if (r == null) {
            return null;
        }
        ReportView v = new ReportView();
        v.setId(r.getId());
        v.setStudyId(r.getStudyId());
        v.setDoctorId(r.getDoctorId());
        v.setDoctorName(userName(r.getDoctorId()));
        v.setReviewerId(r.getReviewerId());
        v.setReviewerName(userName(r.getReviewerId()));
        v.setStatus(r.getStatus());
        v.setFindings(r.getFindings());
        v.setImpression(r.getImpression());
        v.setRecommendation(r.getRecommendation());
        v.setAiGenerated(r.getAiGenerated());
        v.setAiConfidence(r.getAiConfidence());
        v.setAiEvidence(parseStringList(r.getAiEvidence()));
        v.setAiTemplateId(r.getAiTemplateId());
        v.setQcScore(r.getQcScore());
        v.setQcLevel(r.getQcLevel());
        v.setQcSummary(r.getQcSummary());
        v.setReviewComment(r.getReviewComment());
        v.setSubmittedAt(r.getSubmittedAt());
        v.setReviewedAt(r.getReviewedAt());
        v.setCurrentVersion(r.getCurrentVersion());
        v.setCreatedAt(r.getCreatedAt());
        v.setUpdatedAt(r.getUpdatedAt());
        return v;
    }

    private Report requireReport(Long id) {
        Report report = reportMapper.findById(id);
        if (report == null) {
            throw BusinessException.notFound("报告不存在");
        }
        return report;
    }

    private String userName(Long id) {
        if (id == null) {
            return null;
        }
        SysUser u = userMapper.findById(id);
        return u == null ? null : u.getRealName();
    }

    private List<String> parseStringList(String json) {
        if (json == null || json.isBlank()) {
            return null;
        }
        try {
            JsonNode arr = objectMapper.readTree(json);
            List<String> list = new ArrayList<>();
            if (arr != null && arr.isArray()) {
                for (JsonNode n : arr) {
                    list.add(n.asText());
                }
            }
            return list;
        } catch (Exception e) {
            return null;
        }
    }

    private String toJson(List<String> list) {
        if (list == null) {
            return null;
        }
        try {
            return objectMapper.writeValueAsString(list);
        } catch (Exception e) {
            return "[]";
        }
    }

    private String nvl(String s) {
        return s == null ? "" : s;
    }
}
