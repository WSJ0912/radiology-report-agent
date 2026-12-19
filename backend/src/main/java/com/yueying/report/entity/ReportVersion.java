package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class ReportVersion {
    private Long id;
    private Long reportId;
    private Integer versionNo;
    private String findings;
    private String impression;
    private String recommendation;
    private String changeSource;
    private String changeNote;
    private Long createdBy;
    private LocalDateTime createdAt;
}
