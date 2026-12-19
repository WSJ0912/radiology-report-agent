package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class QcRecord {
    private Long id;
    private Long reportId;
    private Integer score;
    private String level;
    private String summary;
    private String issuesJson;
    private String engine;
    private String model;
    private LocalDateTime createdAt;
}
