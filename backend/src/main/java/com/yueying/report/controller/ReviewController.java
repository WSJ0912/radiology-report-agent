package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.PageResult;
import com.yueying.report.dto.ReviewItem;
import com.yueying.report.service.ReviewService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/reviews")
@RequiredArgsConstructor
public class ReviewController {

    private final ReviewService reviewService;

    @GetMapping
    public ApiResult<PageResult<ReviewItem>> list(@RequestParam(required = false) String scope,
                                                  @RequestParam(required = false) String keyword,
                                                  @RequestParam(required = false) Integer page,
                                                  @RequestParam(required = false) Integer size) {
        return ApiResult.ok(reviewService.list(scope, keyword, page, size));
    }
}
