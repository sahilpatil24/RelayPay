package com.demo.upimesh.controller;

import com.demo.upimesh.dto.UserResponse;
import com.demo.upimesh.repository.AccountRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

/**
 * GET /api/accounts — kept from the original demo backend's API reference,
 * and reused by the Flutter app's "Test Connection" feature (DioClient.testConnection())
 * as a lightweight reachability check, since it's a simple GET that always exists.
 */
@RestController
@RequestMapping("/api/accounts")
public class AccountController {

    @Autowired private AccountRepository accounts;

    @GetMapping
    public List<Map<String, Object>> list() {
        return accounts.findAll().stream()
                .map(a -> Map.<String, Object>of(
                        "upiId", a.getUpiId(),
                        "name", a.getName(),
                        "balance", a.getBalance()
                ))
                .toList();
    }
}
