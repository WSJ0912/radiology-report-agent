package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class ReportTemplate {
    private Long id;
    private String name;
    private String modality;
    private String bodyPart;
    private String examItem;
    private String description;
    private String findingsTemplate;
    private String impressionTemplate;
    private String recommendationTemplate;
    private Boolean isActive;
    private Integer useCount;
    private Long createdBy;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
