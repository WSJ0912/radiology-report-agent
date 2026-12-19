package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class ComparisonRecord {
    private Long id;
    private Long studyId;
    private Long reportId;
    private Long priorStudyId;
    private LocalDateTime priorExamDate;
    private String summary;
    private String changesJson;
    private String engine;
    private Long createdBy;
    private LocalDateTime createdAt;
}
