package com.yueying.report.service;

import com.yueying.report.common.Dictionaries;
import com.yueying.report.config.AppProperties;
import com.yueying.report.dto.Requests;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class SystemService {

    private final AppProperties properties;
    private final AiService aiService;
    private final AiConfigService aiConfigService;

    public Map<String, Object> meta() {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("appName", properties.getName());
        data.put("appSubtitle", properties.getSubtitle());
        data.put("version", properties.getVersion());
        data.put("githubUrl", properties.getGithubUrl());
        data.put("modalities", new ArrayList<>(Dictionaries.MODALITIES));
        data.put("bodyParts", new ArrayList<>(Dictionaries.BODY_PARTS));
        return data;
    }

    public Map<String, Object> aiStatus() {
        return aiService.status();
    }

    public Map<String, Object> aiConfig() {
        return aiConfigService.config();
    }

    public Map<String, Object> updateAiConfig(Requests.AiConfigRequest request) {
        return aiConfigService.update(request);
    }

    public Map<String, Object> testAiConfig(Requests.AiConfigRequest request) {
        return aiConfigService.test(request);
    }
}
