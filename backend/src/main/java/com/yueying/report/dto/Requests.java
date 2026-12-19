package com.yueying.report.dto;

import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

public final class Requests {

    private Requests() {
    }

    @Data
    public static class LoginRequest {
        private String username;
        private String password;
    }

    @Data
    public static class PasswordRequest {
        private String oldPassword;
        private String newPassword;
    }

    @Data
    public static class ProfileRequest {
        private String title;
        private String phone;
    }

    @Data
    public static class UserRequest {
        private String username;
        private String password;
        private String realName;
        private String role;
        private String title;
        private String department;
        private String phone;
        private Integer status;
    }

    @Data
    public static class StudyRequest {
        private Long patientId;
        private String patientName;
        private String gender;
        private LocalDate birthDate;
        private String phone;
        private String allergyHistory;
        private String patientNo;
        private String accessionNo;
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
        private Long assignedDoctorId;
    }

    @Data
    public static class AssignRequest {
        private Long doctorId;
    }

    @Data
    public static class ReportRequest {
        private Long studyId;
        private String findings;
        private String impression;
        private String recommendation;
        private Boolean aiGenerated;
        private Double aiConfidence;
        private List<String> aiEvidence;
        private Long aiTemplateId;
    }

    @Data
    public static class ReviewRequest {
        private String decision;
        private String comment;
    }

    @Data
    public static class AiGenerateRequest {
        private Long studyId;
        private Long reportId;
        private Long templateId;
    }

    @Data
    public static class ComparisonRequest {
        private Long studyId;
        private Long priorStudyId;
    }

    @Data
    public static class TemplateRequest {
        private String name;
        private String modality;
        private String bodyPart;
        private String examItem;
        private String description;
        private String findingsTemplate;
        private String impressionTemplate;
        private String recommendationTemplate;
        private Boolean isActive;
    }

    /** AI 运行时设置：字段留空表示不修改；clearApiKey=true 时清除数据库中保存的 Key。 */
    @Data
    public static class AiConfigRequest {
        private String model;
        private String reasoningEffort;
        private String apiKey;
        private String baseUrl;
        private Boolean clearApiKey;
    }
}
