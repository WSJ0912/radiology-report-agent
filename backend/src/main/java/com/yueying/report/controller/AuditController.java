package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.RequireRole;
import com.yueying.report.entity.AuditLog;
import com.yueying.report.service.AuditService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/audit-logs")
@RequiredArgsConstructor
public class AuditController {

    private final AuditService auditService;

    @GetMapping
    @RequireRole("ADMIN")
    public ApiResult<PageResult<AuditLog>> list(@RequestParam(required = false) String keyword,
                                                @RequestParam(required = false) String action,
                                                @RequestParam(required = false) Integer page,
                                                @RequestParam(required = false) Integer size) {
        return ApiResult.ok(auditService.list(keyword, action, page, size));
    }
}
