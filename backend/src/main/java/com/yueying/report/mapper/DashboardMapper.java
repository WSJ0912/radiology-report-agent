package com.yueying.report.mapper;

import org.apache.ibatis.annotations.Param;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

public interface DashboardMapper {
    Map<String, Object> overviewCards(@Param("today") LocalDate today);

    long countMyAssigned(@Param("userId") Long userId);

    List<Map<String, Object>> studyCreatedByDay(@Param("from") LocalDate from);

    List<Map<String, Object>> approvedByDay(@Param("from") LocalDate from);

    List<Map<String, Object>> modalityCounts();

    Map<String, Object> qcOverall();

    Map<String, Object> aiOverall();

    Map<String, Object> analyticsSummary(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodStudiesByDay(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodReportsByDay(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodApprovedByDay(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodModalityCounts(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodQcDistribution(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodDoctorWorkload(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    List<Map<String, Object>> periodAiUsage(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);
}
