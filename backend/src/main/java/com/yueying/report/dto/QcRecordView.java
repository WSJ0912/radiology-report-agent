package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

@Data
public class QcRecordView {
    private Long id;
    private Long reportId;
    private Integer score;
    private String level;
    private String summary;
    private List<QcIssue> issues;
    private String engine;
    private String model;
    private LocalDateTime createdAt;
}
