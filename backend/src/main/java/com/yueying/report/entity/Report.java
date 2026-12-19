package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class Report {
    private Long id;
    private Long studyId;
    private Long doctorId;
    private Long reviewerId;
    private String status;
    private String findings;
    private String impression;
    private String recommendation;
    private Boolean aiGenerated;
    private Double aiConfidence;
    private String aiEvidence;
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
