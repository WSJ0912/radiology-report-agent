package com.yueying.report.mapper;

import com.yueying.report.entity.AiSetting;

public interface AiSettingMapper {
    AiSetting find();

    int upsert(AiSetting setting);
}
