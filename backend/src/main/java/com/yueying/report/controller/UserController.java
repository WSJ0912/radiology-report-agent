package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.common.PageResult;
import com.yueying.report.common.RequireRole;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.UserView;
import com.yueying.report.service.UserService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;

    @GetMapping
    @RequireRole("ADMIN")
    public ApiResult<PageResult<UserView>> list(@RequestParam(required = false) String keyword,
                                                @RequestParam(required = false) String role,
                                                @RequestParam(required = false) Integer status,
                                                @RequestParam(required = false) Integer page,
                                                @RequestParam(required = false) Integer size) {
        return ApiResult.ok(userService.list(keyword, role, status, page, size));
    }

    @GetMapping("/options")
    public ApiResult<List<UserView>> options(@RequestParam(required = false) String role) {
        return ApiResult.ok(userService.options(role));
    }

    @PostMapping
    @RequireRole("ADMIN")
    public ApiResult<UserView> create(@RequestBody Requests.UserRequest req) {
        return ApiResult.ok(userService.create(req));
    }

    @PutMapping("/{id}")
    @RequireRole("ADMIN")
    public ApiResult<UserView> update(@PathVariable Long id, @RequestBody Requests.UserRequest req) {
        return ApiResult.ok(userService.update(id, req));
    }
}
