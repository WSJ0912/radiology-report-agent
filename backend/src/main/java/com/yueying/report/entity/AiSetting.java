package com.yueying.report.entity;

import lombok.Data;

import java.time.LocalDateTime;

/**
 * AI 运行时设置（单例 id=1）。API Key 仅在服务端内部使用，不直接返回前端。
 */
@Data
public class AiSetting {
    private Integer id;
    private String baseUrl;
    private String model;
    private String reasoningEffort;
    private String apiKey;
    private Long updatedBy;
    private String updatedByName;
    private LocalDateTime updatedAt;
}
