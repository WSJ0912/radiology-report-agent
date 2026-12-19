package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.BusinessException;
import com.yueying.report.dto.ComparisonView;
import com.yueying.report.dto.Requests;
import com.yueying.report.service.ComparisonService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/comparisons")
@RequiredArgsConstructor
public class ComparisonController {

    private final ComparisonService comparisonService;

    @GetMapping
    public ApiResult<List<ComparisonView>> list(@RequestParam(required = false) Long studyId) {
        if (studyId == null) {
            throw BusinessException.badRequest("studyId 不能为空");
        }
        return ApiResult.ok(comparisonService.listByStudy(studyId));
    }

    @PostMapping
    public ApiResult<ComparisonView> create(@RequestBody Requests.ComparisonRequest req) {
        return ApiResult.ok(comparisonService.create(req));
    }
}
