package com.yueying.report.mapper;

import com.yueying.report.entity.AiInvocation;
import org.apache.ibatis.annotations.Param;

public interface AiInvocationMapper {
    int insert(AiInvocation invocation);

    AiInvocation findById(@Param("id") Long id);
}
