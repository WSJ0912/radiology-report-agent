package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class AiInvocation {
    private Long id;
    private Long studyId;
    private Long reportId;
    private String invocationType;
    private String engine;
    private String model;
    private Boolean success;
    private Integer latencyMs;
    private Integer promptTokens;
    private Integer completionTokens;
    private String errorMessage;
    private Long createdBy;
    private LocalDateTime createdAt;
}
