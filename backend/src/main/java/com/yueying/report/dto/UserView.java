package com.yueying.report.dto;

import com.yueying.report.entity.SysUser;
import lombok.Data;

import java.time.LocalDateTime;

@Data
public class UserView {
    private Long id;
    private String username;
    private String realName;
    private String role;
    private String title;
    private String department;
    private String phone;
    private Integer status;
    private LocalDateTime lastLoginAt;
    private LocalDateTime createdAt;

    public static UserView from(SysUser u) {
        UserView v = new UserView();
        v.setId(u.getId());
        v.setUsername(u.getUsername());
        v.setRealName(u.getRealName());
        v.setRole(u.getRole());
        v.setTitle(u.getTitle());
        v.setDepartment(u.getDepartment());
        v.setPhone(u.getPhone());
        v.setStatus(u.getStatus());
        v.setLastLoginAt(u.getLastLoginAt());
        v.setCreatedAt(u.getCreatedAt());
        return v;
    }
}
