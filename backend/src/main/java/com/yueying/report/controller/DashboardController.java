package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.service.DashboardService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/dashboard")
@RequiredArgsConstructor
public class DashboardController {

    private final DashboardService dashboardService;

    @GetMapping("/overview")
    public ApiResult<Map<String, Object>> overview() {
        return ApiResult.ok(dashboardService.overview());
    }

    @GetMapping("/analytics")
    public ApiResult<Map<String, Object>> analytics(@RequestParam(defaultValue = "14") Integer days) {
        return ApiResult.ok(dashboardService.analytics(days));
    }
}
