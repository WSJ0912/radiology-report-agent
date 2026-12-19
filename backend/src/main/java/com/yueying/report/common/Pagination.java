package com.yueying.report.common;

public record Pagination(int page, int size, int offset) {

    public static Pagination of(Integer page, Integer size, int defaultSize) {
        int p = page == null || page < 1 ? 1 : page;
        int s = size == null || size < 1 ? defaultSize : Math.min(size, 100);
        return new Pagination(p, s, (p - 1) * s);
    }
}
