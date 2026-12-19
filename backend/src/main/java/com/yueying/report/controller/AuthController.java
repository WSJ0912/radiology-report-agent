package com.yueying.report.controller;

import com.yueying.report.common.ApiResult;
import com.yueying.report.dto.Requests;
import com.yueying.report.dto.UserView;
import com.yueying.report.service.AuthService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    @PostMapping("/login")
    public ApiResult<Map<String, Object>> login(@RequestBody Requests.LoginRequest req) {
        return ApiResult.ok(authService.login(req));
    }

    @GetMapping("/me")
    public ApiResult<UserView> me() {
        return ApiResult.ok(authService.me());
    }

    @PostMapping("/logout")
    public ApiResult<Void> logout() {
        authService.logout();
        return ApiResult.ok(null);
    }

    @PutMapping("/password")
    public ApiResult<Void> password(@RequestBody Requests.PasswordRequest req) {
        authService.changePassword(req);
        return ApiResult.ok(null);
    }

    @PutMapping("/profile")
    public ApiResult<UserView> profile(@RequestBody Requests.ProfileRequest req) {
        return ApiResult.ok(authService.updateProfile(req));
    }
}
