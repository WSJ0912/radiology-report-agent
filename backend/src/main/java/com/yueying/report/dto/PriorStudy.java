package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class PriorStudy {
    private Long id;
    private String accessionNo;
    private LocalDateTime examDate;
    private String modality;
    private String bodyPart;
    private String examItem;
    private Long reportId;
    private String findings;
    private String impression;
}
