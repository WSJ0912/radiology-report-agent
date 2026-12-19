package com.yueying.report.mapper;

import com.yueying.report.dto.Version;
import com.yueying.report.entity.Report;
import com.yueying.report.entity.ReportVersion;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface ReportMapper {
    Report findById(@Param("id") Long id);

    Report findByStudyId(@Param("studyId") Long studyId);

    int insert(Report report);

    int update(Report report);

    List<Version> listVersions(@Param("reportId") Long reportId);

    Version findVersion(@Param("reportId") Long reportId, @Param("versionNo") Integer versionNo);

    int insertVersion(ReportVersion version);
}
