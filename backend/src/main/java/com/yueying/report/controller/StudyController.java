package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.PageResult;
import com.yueying.report.dto.PriorStudy;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.StudySummary;
import com.yueying.report.service.StudyService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/studies")
@RequiredArgsConstructor
public class StudyController {

    private final StudyService studyService;

    @GetMapping
    public ApiResult<PageResult<StudySummary>> list(@RequestParam(required = false) String keyword,
                                                   @RequestParam(required = false) String status,
                                                   @RequestParam(required = false) String modality,
                                                   @RequestParam(required = false) String bodyPart,
                                                   @RequestParam(required = false) Boolean assignedToMe,
                                                   @RequestParam(required = false) Boolean urgent,
                                                   @RequestParam(required = false) Integer page,
                                                   @RequestParam(required = false) Integer size) {
        return ApiResult.ok(studyService.list(keyword, status, modality, bodyPart, assignedToMe, urgent, page, size));
    }

    @GetMapping("/{id}")
    public ApiResult<Map<String, Object>> detail(@PathVariable Long id) {
        return ApiResult.ok(studyService.detail(id));
    }

    @PostMapping
    public ApiResult<StudySummary> create(@RequestBody Requests.StudyRequest req) {
        return ApiResult.ok(studyService.create(req));
    }

    @PutMapping("/{id}")
    public ApiResult<StudySummary> update(@PathVariable Long id, @RequestBody Requests.StudyRequest req) {
        return ApiResult.ok(studyService.update(id, req));
    }

    @PostMapping("/{id}/assign")
    public ApiResult<StudySummary> assign(@PathVariable Long id, @RequestBody Requests.AssignRequest req) {
        return ApiResult.ok(studyService.assign(id, req));
    }

    @GetMapping("/{id}/priors")
    public ApiResult<List<PriorStudy>> priors(@PathVariable Long id) {
        return ApiResult.ok(studyService.priors(id));
    }
}
