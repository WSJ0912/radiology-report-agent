package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.dto.AiGenerateResult;
import com.yueying.report.dto.Requests;
import com.yueying.report.service.AiService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/ai")
@RequiredArgsConstructor
public class AiController {

    private final AiService aiService;

    @PostMapping("/generate")
    public ApiResult<AiGenerateResult> generate(@RequestBody Requests.AiGenerateRequest req) {
        return ApiResult.ok(aiService.generate(req));
    }
}
