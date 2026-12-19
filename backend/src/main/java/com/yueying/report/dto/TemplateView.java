package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class TemplateView {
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
    private String creatorName;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
