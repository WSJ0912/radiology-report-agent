package com.yueying.report.service;

import com.yueying.report.common.AuthContext;
import com.yueying.report.common.BusinessException;
import com.yueying.report.config.JwtUtils;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.UserView;
import com.yueying.report.entity.SysUser;
import com.yueying.report.mapper.SysUserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final SysUserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtils jwtUtils;
    private final AuditService auditService;

    public Map<String, Object> login(Requests.LoginRequest req) {
        String username = req == null || req.getUsername() == null ? "" : req.getUsername().trim();
        String password = req == null || req.getPassword() == null ? "" : req.getPassword();
        if (username.isEmpty() || password.isEmpty()) {
            throw BusinessException.unauthorized("用户名或密码错误");
        }
        SysUser user = userMapper.findByUsername(username);
        if (user == null || user.getPasswordHash() == null || !passwordEncoder.matches(password, user.getPasswordHash())) {
            throw BusinessException.unauthorized("用户名或密码错误");
        }
        if (user.getStatus() == null || user.getStatus() != 1) {
            throw BusinessException.forbidden("账号已停用，请联系管理员");
        }
        LocalDateTime now = LocalDateTime.now();
        userMapper.updateLastLogin(user.getId(), now);
        user.setLastLoginAt(now);
        auditService.log(user, "LOGIN", "USER", user.getId(), "用户登录系统");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("token", jwtUtils.createToken(user));
        data.put("user", UserView.from(user));
        return data;
    }

    public UserView me() {
        return UserView.from(AuthContext.require());
    }

    public void logout() {
        auditService.logCurrent("LOGOUT", "USER", AuthContext.userId(), "用户退出登录");
    }

    @Transactional
    public void changePassword(Requests.PasswordRequest req) {
        SysUser current = AuthContext.require();
        String oldPassword = req == null || req.getOldPassword() == null ? "" : req.getOldPassword();
        String newPassword = req == null || req.getNewPassword() == null ? "" : req.getNewPassword();
        if (!passwordEncoder.matches(oldPassword, current.getPasswordHash())) {
            throw BusinessException.badRequest("原密码不正确");
        }
        if (newPassword.length() < 6) {
            throw BusinessException.badRequest("新密码长度不能少于 6 位");
        }
        current.setPasswordHash(passwordEncoder.encode(newPassword));
        userMapper.update(current);
        auditService.logCurrent("PASSWORD_CHANGE", "USER", current.getId(), "用户修改登录密码");
    }

    @Transactional
    public UserView updateProfile(Requests.ProfileRequest req) {
        SysUser current = AuthContext.require();
        if (req != null) {
            if (req.getTitle() != null) {
                String t = req.getTitle().trim();
                if (t.length() > 50) {
                    throw BusinessException.badRequest("职称不能超过 50 个字符");
                }
                current.setTitle(t);
            }
            if (req.getPhone() != null) {
                String ph = req.getPhone().trim();
                if (ph.length() > 20) {
                    throw BusinessException.badRequest("联系电话不能超过 20 个字符");
                }
                current.setPhone(ph);
            }
        }
        userMapper.update(current);
        auditService.logCurrent("PROFILE_UPDATE", "USER", current.getId(), "更新个人资料");
        return UserView.from(userMapper.findById(current.getId()));
    }
}
