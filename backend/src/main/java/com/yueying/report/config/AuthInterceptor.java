package com.yueying.report.config;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.yueying.report.common.ApiResult;
import com.yueying.report.common.AuthContext;
import com.yueying.report.common.RequireRole;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.SysUserMapper;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;

import java.io.IOException;
import java.util.Arrays;

@Component
@RequiredArgsConstructor
public class AuthInterceptor implements HandlerInterceptor {

    private final JwtUtils jwtUtils;
    private final SysUserMapper sysUserMapper;
    private final ObjectMapper objectMapper;

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) throws Exception {
        if ("OPTIONS".equalsIgnoreCase(request.getMethod())) {
            return true;
        }
        if (!(handler instanceof HandlerMethod handlerMethod)) {
            return true;
        }
        String header = request.getHeader("Authorization");
        if (header == null || !header.startsWith("Bearer ")) {
            return reject(response, 401, "请先登录后再访问");
        }
        String token = header.substring(7).trim();
        Long userId;
        try {
            userId = jwtUtils.parseUserId(token);
        } catch (Exception ex) {
            return reject(response, 401, ex.getMessage() == null ? "登录状态已失效，请重新登录" : ex.getMessage());
        }
        SysUser user = sysUserMapper.findById(userId);
        if (user == null) {
            return reject(response, 401, "登录账号不存在，请重新登录");
        }
        if (user.getStatus() == null || user.getStatus() != 1) {
            return reject(response, 403, "账号已停用，请联系管理员");
        }
        RequireRole role = handlerMethod.getMethod().getAnnotation(RequireRole.class);
        if (role == null) {
            role = handlerMethod.getBeanType().getAnnotation(RequireRole.class);
        }
        if (role != null && Arrays.stream(role.value()).noneMatch(r -> r.equals(user.getRole()))) {
            return reject(response, 403, "无权限执行此操作");
        }
        AuthContext.set(user);
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler, Exception ex) {
        AuthContext.clear();
    }

    private boolean reject(HttpServletResponse response, int status, String message) throws IOException {
        AuthContext.clear();
        response.setStatus(status);
        response.setContentType("application/json;charset=UTF-8");
        response.getWriter().write(objectMapper.writeValueAsString(ApiResult.fail(status, message)));
        return false;
    }
}
