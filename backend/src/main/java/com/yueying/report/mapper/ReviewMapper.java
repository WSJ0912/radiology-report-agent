package com.yueying.report.mapper;

import com.yueying.report.dto.ReviewItem;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface ReviewMapper {
    List<ReviewItem> search(@Param("scope") String scope, @Param("keyword") String keyword,
                            @Param("reviewerId") Long reviewerId, @Param("doctorId") Long doctorId,
                            @Param("offset") int offset, @Param("size") int size);

    long countSearch(@Param("scope") String scope, @Param("keyword") String keyword,
                     @Param("reviewerId") Long reviewerId, @Param("doctorId") Long doctorId);
}
