package com.yueying.report.entity;

import lombok.Data;
import java.time.LocalDateTime;
import java.time.LocalDate;

@Data
public class Patient {
    private Long id;
    private String patientNo;
    private String name;
    private String gender;
    private LocalDate birthDate;
    private String phone;
    private String allergyHistory;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
