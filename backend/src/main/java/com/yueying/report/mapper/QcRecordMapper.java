package com.yueying.report.mapper;

import com.yueying.report.entity.QcRecord;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface QcRecordMapper {
    int insert(QcRecord record);

    QcRecord findById(@Param("id") Long id);

    List<QcRecord> findByReportId(@Param("reportId") Long reportId);
}
