package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

@Data
public class ReportView {
    private Long id;
    private Long studyId;
    private Long doctorId;
    private String doctorName;
    private Long reviewerId;
    private String reviewerName;
    private String status;
    private String findings;
    private String impression;
    private String recommendation;
    private Boolean aiGenerated;
    private Double aiConfidence;
    private List<String> aiEvidence;
    private Long aiTemplateId;
    private Integer qcScore;
    private String qcLevel;
    private String qcSummary;
    private String reviewComment;
    private LocalDateTime submittedAt;
    private LocalDateTime reviewedAt;
    private Integer currentVersion;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
