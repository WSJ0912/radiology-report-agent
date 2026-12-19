package com.yueying.report.common;

import java.util.List;
import java.util.Set;

public final class Dictionaries {

    private Dictionaries() {
    }

    public static final List<String> MODALITIES = List.of("CT", "MR", "DR", "US");
    public static final List<String> BODY_PARTS = List.of("胸部", "头颅", "腹部", "腰椎", "盆腔", "甲状腺", "乳腺", "膝关节", "颈部血管");
    public static final Set<String> STUDY_STATUSES = Set.of("WAITING", "DRAFT", "SUBMITTED", "APPROVED", "REJECTED");
    public static final Set<String> REPORT_STATUSES = Set.of("DRAFT", "SUBMITTED", "APPROVED", "REJECTED");
    public static final Set<String> ROLES = Set.of("ADMIN", "REVIEWER", "DOCTOR");
    public static final Set<String> TRENDS = Set.of("NEW", "PROGRESS", "IMPROVE", "STABLE", "RESOLVED", "UNKNOWN");
    public static final Set<String> QC_LEVELS = Set.of("PASS", "WARN", "FAIL");
}
