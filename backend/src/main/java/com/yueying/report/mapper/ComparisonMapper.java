package com.yueying.report.mapper;

import com.yueying.report.entity.ComparisonRecord;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface ComparisonMapper {
    int insert(ComparisonRecord record);

    List<ComparisonRecord> findByStudyId(@Param("studyId") Long studyId);

    ComparisonRecord findLatestByStudyId(@Param("studyId") Long studyId);
}
