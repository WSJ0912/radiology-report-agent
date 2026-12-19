package com.yueying.report.common;

import java.util.List;

public record PageResult<T>(List<T> items, long total, int page, int size, int pages) {

    public static <T> PageResult<T> of(List<T> items, long total, int page, int size) {
        int pages = size <= 0 ? 0 : (int) ((total + size - 1) / size);
        return new PageResult<>(items == null ? List.of() : items, total, page, size, pages);
    }
}
