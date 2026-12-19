package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;

@Data
public class Study {
    private Long id;
    private String accessionNo;
    private Long patientId;
    private String modality;
    private String bodyPart;
    private String examItem;
    private String clinicalHistory;
    private String inputFindings;
    private String indication;
    private LocalDateTime examDate;
    private String room;
    private String device;
    private Boolean urgent;
    private String status;
    private Long assignedDoctorId;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
