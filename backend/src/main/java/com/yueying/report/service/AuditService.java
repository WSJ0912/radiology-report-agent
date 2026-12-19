package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.Pagination;
import com.yueying.report.entity.AuditLog;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.AuditLogMapper;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

import java.util.List;

/**
 * 统一写操作审计。审计失败不影响主业务。
 */
@Service
@RequiredArgsConstructor
public class AuditService {

    private final AuditLogMapper auditLogMapper;

    public void logCurrent(String action, String targetType, Long targetId, String detail) {
        log(AuthContext.get(), action, targetType, targetId, detail);
    }

    public PageResult<AuditLog> list(String keyword, String action, Integer page, Integer size) {
        Pagination p = Pagination.of(page, size, 20);
        String kw = keyword == null || keyword.isBlank() ? null : keyword.trim();
        String act = action == null || action.isBlank() ? null : action.trim();
        List<AuditLog> rows = auditLogMapper.search(kw, act, p.offset(), p.size());
        long total = auditLogMapper.countSearch(kw, act);
        return PageResult.of(rows, total, p.page(), p.size());
    }

    public void log(SysUser user, String action, String targetType, Long targetId, String detail) {
        try {
            AuditLog log = new AuditLog();
            if (user != null) {
                log.setUserId(user.getId());
                log.setUsername(user.getUsername());
                log.setRealName(user.getRealName());
            }
            log.setAction(action);
            log.setTargetType(targetType);
            log.setTargetId(targetId);
            log.setDetail(truncate(detail, 500));
            log.setIp(truncate(currentIp(), 64));
            auditLogMapper.insert(log);
        } catch (Exception ignored) {
            // 审计记录失败不应中断业务主流程
        }
    }

    private String currentIp() {
        try {
            ServletRequestAttributes attrs = (ServletRequestAttributes) RequestContextHolder.getRequestAttributes();
            if (attrs == null) {
                return null;
            }
            HttpServletRequest request = attrs.getRequest();
            String xff = request.getHeader("X-Forwarded-For");
            if (xff != null && !xff.isBlank()) {
                return xff.split(",")[0].trim();
            }
            return request.getRemoteAddr();
        } catch (Exception e) {
            return null;
        }
    }

    private String truncate(String text, int max) {
        if (text == null) {
            return null;
        }
        return text.length() <= max ? text : text.substring(0, max);
    }
}
