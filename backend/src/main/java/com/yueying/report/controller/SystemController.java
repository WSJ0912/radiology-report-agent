package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.service.SystemService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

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
}
