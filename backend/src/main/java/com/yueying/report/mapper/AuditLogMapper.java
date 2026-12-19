package com.yueying.report.mapper;

import com.yueying.report.entity.AuditLog;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface AuditLogMapper {
    int insert(AuditLog log);

    List<AuditLog> search(@Param("keyword") String keyword, @Param("action") String action,
                          @Param("offset") int offset, @Param("size") int size);

    long countSearch(@Param("keyword") String keyword, @Param("action") String action);
}
