package com.demo.upimesh.controller;

import com.demo.upimesh.dto.AuthResponse;
import com.demo.upimesh.dto.LoginRequest;
import com.demo.upimesh.dto.RegisterRequest;
import com.demo.upimesh.dto.UserResponse;
import com.demo.upimesh.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

/** Matches Flutter's AuthRemoteDataSource: POST /api/auth/register, POST /api/auth/login. */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    @Autowired private AuthService authService;

    @PostMapping("/register")
    public ResponseEntity<UserResponse> register(@Valid @RequestBody RegisterRequest req) {
        UserResponse response = authService.register(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest req) {
        return ResponseEntity.ok(authService.login(req));
    }
}
