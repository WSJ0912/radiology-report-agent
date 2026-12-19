package com.yueying.report.mapper;

import com.yueying.report.dto.TemplateView;
import com.yueying.report.entity.ReportTemplate;
import org.apache.ibatis.annotations.Param;

import java.util.List;

public interface TemplateMapper {
    List<TemplateView> list(@Param("keyword") String keyword, @Param("modality") String modality);

    TemplateView findView(@Param("id") Long id);

    ReportTemplate findById(@Param("id") Long id);

    int insert(ReportTemplate template);

    int update(ReportTemplate template);

    int delete(@Param("id") Long id);

    int incrementUse(@Param("id") Long id);
}
