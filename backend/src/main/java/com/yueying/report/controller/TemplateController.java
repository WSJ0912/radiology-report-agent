package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.TemplateView;
import com.yueying.report.service.TemplateService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/templates")
@RequiredArgsConstructor
public class TemplateController {

    private final TemplateService templateService;

    @GetMapping
    public ApiResult<List<TemplateView>> list(@RequestParam(required = false) String keyword,
                                              @RequestParam(required = false) String modality) {
        return ApiResult.ok(templateService.list(keyword, modality));
    }

    @PostMapping
    public ApiResult<TemplateView> create(@RequestBody Requests.TemplateRequest req) {
        return ApiResult.ok(templateService.create(req));
    }

    @PutMapping("/{id}")
    public ApiResult<TemplateView> update(@PathVariable Long id, @RequestBody Requests.TemplateRequest req) {
        return ApiResult.ok(templateService.update(id, req));
    }

    @DeleteMapping("/{id}")
    public ApiResult<Void> delete(@PathVariable Long id) {
        templateService.delete(id);
        return ApiResult.ok(null);
    }

    @PostMapping("/{id}/use")
    public ApiResult<TemplateView> use(@PathVariable Long id) {
        return ApiResult.ok(templateService.use(id));
    }
}
