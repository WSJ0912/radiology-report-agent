package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.Pagination;
import com.yueying.report.dto.ReviewItem;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.ReviewMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class ReviewService {

    private final ReviewMapper reviewMapper;

    public PageResult<ReviewItem> list(String scope, String keyword, Integer page, Integer size) {
        String s = scope == null || scope.isBlank() ? "pending" : scope.trim();
        if (!"pending".equals(s) && !"reviewed".equals(s)) {
            throw BusinessException.badRequest("scope 参数无效，应为 pending 或 reviewed");
        }
        SysUser current = AuthContext.require();
        Long reviewerId = null;
        Long doctorId = null;
        if ("REVIEWER".equals(current.getRole())) {
            if ("reviewed".equals(s)) {
                reviewerId = current.getId();
            }
        } else if (!"ADMIN".equals(current.getRole())) {
            doctorId = current.getId();
        }
        Pagination p = Pagination.of(page, size, 10);
        String kw = keyword == null ? null : keyword.trim();
        List<ReviewItem> rows = reviewMapper.search(s, kw, reviewerId, doctorId, p.offset(), p.size());
        long total = reviewMapper.countSearch(s, kw, reviewerId, doctorId);
        return PageResult.of(rows, total, p.page(), p.size());
    }
}
