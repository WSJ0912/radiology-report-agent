package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDateTime;

@Data
public class StudySummary {
    private Long id;
    private String accessionNo;
    private Long patientId;
    private String patientNo;
    private String patientName;
    private String gender;
    private Integer age;
    private String modality;
    private String bodyPart;
    private String examItem;
    private String clinicalHistory;
    private String indication;
    private LocalDateTime examDate;
    private String room;
    private String device;
    private Boolean urgent;
    private String status;
    private Long assignedDoctorId;
    private String doctorName;
    private Long reportId;
    private String reportStatus;
    private Integer qcScore;
    private String qcLevel;
    private Boolean aiGenerated;
    private LocalDateTime submittedAt;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
    private String inputFindings;
}
