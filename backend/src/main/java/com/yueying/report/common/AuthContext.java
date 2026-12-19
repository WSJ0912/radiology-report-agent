package com.yueying.report.common;

import com.yueying.report.entity.SysUser;

/**
 * 一次请求内的登录用户上下文。由 AuthInterceptor 设置和清理。
 */
public final class AuthContext {

    private static final ThreadLocal<SysUser> HOLDER = new ThreadLocal<>();

    private AuthContext() {
    }

    public static void set(SysUser user) {
        HOLDER.set(user);
    }

    public static SysUser get() {
        return HOLDER.get();
    }

    public static SysUser require() {
        SysUser user = HOLDER.get();
        if (user == null) {
            throw new BusinessException(401, "未登录，请先登录");
        }
        return user;
    }

    public static Long userId() {
        return require().getId();
    }

    public static void clear() {
        HOLDER.remove();
    }
}
