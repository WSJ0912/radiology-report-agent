package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.common.Dictionaries;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.Pagination;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.UserView;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.SysUserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
public class UserService {

    private final SysUserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final AuditService auditService;

    public PageResult<UserView> list(String keyword, String role, Integer status, Integer page, Integer size) {
        String kw = trimToNull(keyword);
        String r = trimToNull(role);
        if (r != null && !Dictionaries.ROLES.contains(r)) {
            throw BusinessException.badRequest("角色参数无效");
        }
        Pagination p = Pagination.of(page, size, 10);
        List<SysUser> rows = userMapper.search(kw, r, status, p.offset(), p.size());
        long total = userMapper.countSearch(kw, r, status);
        return PageResult.of(rows.stream().map(UserView::from).toList(), total, p.page(), p.size());
    }

    public List<UserView> options(String role) {
        String r = trimToNull(role);
        if (r != null && !Dictionaries.ROLES.contains(r)) {
            throw BusinessException.badRequest("角色参数无效");
        }
        return userMapper.options(r).stream().map(UserView::from).toList();
    }

    @Transactional
    public UserView create(Requests.UserRequest req) {
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        String username = trimToNull(req.getUsername());
        if (username == null) {
            throw BusinessException.badRequest("用户名不能为空");
        }
        if (username.length() > 50) {
            throw BusinessException.badRequest("用户名不能超过 50 个字符");
        }
        if (req.getPassword() == null || req.getPassword().length() < 6) {
            throw BusinessException.badRequest("密码长度不能少于 6 位");
        }
        String realName = trimToNull(req.getRealName());
        if (realName == null) {
            throw BusinessException.badRequest("姓名不能为空");
        }
        String role = trimToNull(req.getRole());
        if (role == null || !Dictionaries.ROLES.contains(role)) {
            throw BusinessException.badRequest("角色无效");
        }
        if (userMapper.findByUsername(username) != null) {
            throw BusinessException.conflict("用户名已存在");
        }
        SysUser user = new SysUser();
        user.setUsername(username);
        user.setPasswordHash(passwordEncoder.encode(req.getPassword()));
        user.setRealName(realName);
        user.setRole(role);
        user.setTitle(trimToNull(req.getTitle()));
        user.setDepartment(trimToNull(req.getDepartment()));
        user.setPhone(trimToNull(req.getPhone()));
        user.setStatus(req.getStatus() == null ? 1 : req.getStatus());
        userMapper.insert(user);
        auditService.logCurrent("USER_CREATE", "USER", user.getId(), "新增用户：" + username + "（" + realName + "）");
        return UserView.from(userMapper.findById(user.getId()));
    }

    @Transactional
    public UserView update(Long id, Requests.UserRequest req) {
        if (req == null) {
            throw BusinessException.badRequest("请求内容不能为空");
        }
        SysUser existing = userMapper.findById(id);
        if (existing == null) {
            throw BusinessException.notFound("用户不存在");
        }
        SysUser current = AuthContext.require();
        String newRole = trimToNull(req.getRole());
        if (newRole != null) {
            if (!Dictionaries.ROLES.contains(newRole)) {
                throw BusinessException.badRequest("角色无效");
            }
            if (id.equals(current.getId()) && !newRole.equals(existing.getRole())) {
                throw BusinessException.badRequest("不能修改当前登录账号的角色");
            }
        }
        if (req.getStatus() != null) {
            if (req.getStatus() != 0 && req.getStatus() != 1) {
                throw BusinessException.badRequest("状态参数无效");
            }
            if (id.equals(current.getId()) && req.getStatus() == 0) {
                throw BusinessException.badRequest("不能停用当前登录账号");
            }
        }
        if (req.getRealName() != null) {
            String rn = trimToNull(req.getRealName());
            if (rn == null) {
                throw BusinessException.badRequest("姓名不能为空");
            }
            existing.setRealName(rn);
        }
        if (newRole != null) {
            existing.setRole(newRole);
        }
        if (req.getTitle() != null) {
            existing.setTitle(trimToNull(req.getTitle()));
        }
        if (req.getDepartment() != null) {
            existing.setDepartment(trimToNull(req.getDepartment()));
        }
        if (req.getPhone() != null) {
            existing.setPhone(trimToNull(req.getPhone()));
        }
        if (req.getStatus() != null) {
            existing.setStatus(req.getStatus());
        }
        if (req.getPassword() != null && !req.getPassword().isBlank()) {
            if (req.getPassword().length() < 6) {
                throw BusinessException.badRequest("密码长度不能少于 6 位");
            }
            existing.setPasswordHash(passwordEncoder.encode(req.getPassword()));
        }
        userMapper.update(existing);
        auditService.logCurrent("USER_UPDATE", "USER", id, "更新用户：" + existing.getUsername());
        return UserView.from(userMapper.findById(id));
    }

    private String trimToNull(String s) {
        if (s == null) {
            return null;
        }
        String t = s.trim();
        return t.isEmpty() ? null : t;
    }
}
