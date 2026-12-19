package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

@Data
public class ComparisonView {
    private Long id;
    private Long studyId;
    private Long reportId;
    private Long priorStudyId;
    private LocalDateTime priorExamDate;
    private String summary;
    private List<ComparisonChange> changes;
    private LocalDateTime createdAt;
}
