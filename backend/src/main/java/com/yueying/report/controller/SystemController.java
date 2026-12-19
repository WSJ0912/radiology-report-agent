package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.dto.Requests;
import com.yueying.report.service.SystemService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/system")
@RequiredArgsConstructor
public class SystemController {

    private final SystemService systemService;

    @GetMapping("/meta")
    public ApiResult<Map<String, Object>> meta() {
        return ApiResult.ok(systemService.meta());
    }

    @GetMapping("/ai-status")
    public ApiResult<Map<String, Object>> aiStatus() {
        return ApiResult.ok(systemService.aiStatus());
    }

    @GetMapping("/ai-config")
    public ApiResult<Map<String, Object>> aiConfig() {
        return ApiResult.ok(systemService.aiConfig());
    }

    @PutMapping("/ai-config")
    public ApiResult<Map<String, Object>> updateAiConfig(@RequestBody(required = false) Requests.AiConfigRequest request) {
        return ApiResult.ok(systemService.updateAiConfig(request));
    }

    @PostMapping("/ai-config/test")
    public ApiResult<Map<String, Object>> testAiConfig(@RequestBody(required = false) Requests.AiConfigRequest request) {
        return ApiResult.ok(systemService.testAiConfig(request));
    }
}
