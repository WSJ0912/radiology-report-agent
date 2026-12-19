package com.yueying.report.common;

/**
 * 统一响应结构：code=0 表示成功；失败时 code 等于 HTTP 状态码。
 */
public record ApiResult<T>(int code, String message, T data) {

    public static <T> ApiResult<T> ok(T data) {
        return new ApiResult<>(0, "ok", data);
    }

    public static <T> ApiResult<T> fail(int code, String message) {
        return new ApiResult<>(code, message, null);
    }
}
