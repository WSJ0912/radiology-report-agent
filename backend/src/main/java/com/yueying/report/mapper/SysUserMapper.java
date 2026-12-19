package com.yueying.report.mapper;

import com.yueying.report.entity.SysUser;
import org.apache.ibatis.annotations.Param;

import java.time.LocalDateTime;
import java.util.List;

public interface SysUserMapper {
    SysUser findById(@Param("id") Long id);

    SysUser findByUsername(@Param("username") String username);

    List<SysUser> search(@Param("keyword") String keyword, @Param("role") String role,
                         @Param("status") Integer status, @Param("offset") int offset, @Param("size") int size);

    long countSearch(@Param("keyword") String keyword, @Param("role") String role, @Param("status") Integer status);

    List<SysUser> options(@Param("role") String role);

    int insert(SysUser user);

    int update(SysUser user);

    int updateLastLogin(@Param("id") Long id, @Param("time") LocalDateTime time);
}
