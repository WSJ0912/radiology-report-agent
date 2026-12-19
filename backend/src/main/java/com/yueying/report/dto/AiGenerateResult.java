package com.yueying.report.dto;

import lombok.Data;

import java.util.List;

@Data
public class AiGenerateResult {
    private String findings;
    private String impression;
    private String recommendation;
    private Double confidence;
    private List<String> evidence;
    private String engine;
    private String model;
    private Long latencyMs;
    private Long invocationId;
    private Boolean fallback;
    private String fallbackReason;
}
