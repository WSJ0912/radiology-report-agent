package com.yueying.report.mapper;

import com.yueying.report.dto.PriorStudy;
import com.yueying.report.dto.StudySummary;
import com.yueying.report.entity.Study;
import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;
import java.util.List;

public interface StudyMapper {
    List<StudySummary> search(@Param("keyword") String keyword, @Param("status") String status,
                              @Param("modality") String modality, @Param("bodyPart") String bodyPart,
                              @Param("assignedToMe") Boolean assignedToMe, @Param("currentUserId") Long currentUserId,
                              @Param("urgent") Boolean urgent, @Param("offset") int offset, @Param("size") int size);

    long countSearch(@Param("keyword") String keyword, @Param("status") String status,
                     @Param("modality") String modality, @Param("bodyPart") String bodyPart,
                     @Param("assignedToMe") Boolean assignedToMe, @Param("currentUserId") Long currentUserId,
                     @Param("urgent") Boolean urgent);

    StudySummary findSummaryById(@Param("id") Long id);

    Study findById(@Param("id") Long id);

    Study findByAccessionNo(@Param("accessionNo") String accessionNo);

    int insert(Study study);

    int update(Study study);

    int updateStatus(@Param("id") Long id, @Param("status") String status);

    List<PriorStudy> findPriors(@Param("studyId") Long studyId, @Param("patientId") Long patientId,
                                 @Param("bodyPart") String bodyPart, @Param("examDate") LocalDateTime examDate);

    List<StudySummary> findMyTasks(@Param("userId") Long userId, @Param("limit") int limit);

    List<StudySummary> findRecent(@Param("limit") int limit);
}
