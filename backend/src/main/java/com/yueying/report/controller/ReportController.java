package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.RequireRole;
import com.yueying.report.dto.QcRecordView;
import com.yueying.report.dto.ReportView;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.Version;
import com.yueying.report.service.ReportService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/reports")
@RequiredArgsConstructor
public class ReportController {

    private final ReportService reportService;

    @GetMapping("/by-study/{studyId}")
    public ApiResult<ReportView> byStudy(@PathVariable Long studyId) {
        return ApiResult.ok(reportService.findByStudy(studyId));
    }

    @PostMapping
    public ApiResult<ReportView> create(@RequestBody Requests.ReportRequest req) {
        return ApiResult.ok(reportService.create(req));
    }

    @PutMapping("/{id}")
    public ApiResult<ReportView> update(@PathVariable Long id, @RequestBody Requests.ReportRequest req) {
        return ApiResult.ok(reportService.update(id, req));
    }

    @PostMapping("/{id}/submit")
    public ApiResult<Map<String, Object>> submit(@PathVariable Long id) {
        return ApiResult.ok(reportService.submit(id));
    }

    @PostMapping("/{id}/review")
    @RequireRole({"REVIEWER", "ADMIN"})
    public ApiResult<ReportView> review(@PathVariable Long id, @RequestBody Requests.ReviewRequest req) {
        return ApiResult.ok(reportService.review(id, req));
    }

    @GetMapping("/{id}/versions")
    public ApiResult<List<Version>> versions(@PathVariable Long id) {
        return ApiResult.ok(reportService.versions(id));
    }

    @PostMapping("/{id}/versions/{versionNo}/restore")
    public ApiResult<ReportView> restore(@PathVariable Long id, @PathVariable Integer versionNo) {
        return ApiResult.ok(reportService.restore(id, versionNo));
    }

    @PostMapping("/{id}/qc")
    public ApiResult<QcRecordView> qc(@PathVariable Long id) {
        return ApiResult.ok(reportService.runQc(id));
    }

    @GetMapping("/{id}/qcs")
    public ApiResult<List<QcRecordView>> qcs(@PathVariable Long id) {
        return ApiResult.ok(reportService.qcs(id));
    }
}
