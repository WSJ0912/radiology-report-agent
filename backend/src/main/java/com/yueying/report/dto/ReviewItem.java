package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class ReviewItem {
    private Long reportId;
    private Long studyId;
    private String accessionNo;
    private String patientName;
    private String patientNo;
    private String gender;
    private Integer age;
    private String modality;
    private String bodyPart;
    private String examItem;
    private LocalDateTime examDate;
    private Boolean urgent;
    private String reportStatus;
    private String doctorName;
    private String reviewerName;
    private LocalDateTime submittedAt;
    private LocalDateTime reviewedAt;
    private Integer qcScore;
    private String qcLevel;
    private Boolean aiGenerated;
    private String impressionPreview;
}
