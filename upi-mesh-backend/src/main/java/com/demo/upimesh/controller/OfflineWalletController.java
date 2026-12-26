package com.demo.upimesh.controller;

import com.demo.upimesh.dto.OfflineLockRequest;
import com.demo.upimesh.dto.OfflineWalletStatusResponse;
import com.demo.upimesh.security.TokenService;
import com.demo.upimesh.service.OfflineWalletService;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/wallet/offline")
public class OfflineWalletController {

    @Autowired private OfflineWalletService walletService;
    @Autowired private TokenService tokenService;

    @GetMapping("/status")
    public OfflineWalletStatusResponse status(
            @RequestHeader(value = "Authorization", required = false) String authHeader
    ) {
        String upiId = tokenService.requireUpiId(authHeader);
        return walletService.status(upiId);
    }

    @PostMapping("/lock")
    public OfflineWalletStatusResponse lock(
            @RequestHeader(value = "Authorization", required = false) String authHeader,
            @Valid @RequestBody OfflineLockRequest req
    ) {
        String upiId = tokenService.requireUpiId(authHeader);
        return walletService.lock(upiId, req.amount(), req.ttlSeconds());
    }

    @PostMapping("/release")
    public OfflineWalletStatusResponse release(
            @RequestHeader(value = "Authorization", required = false) String authHeader
    ) {
        String upiId = tokenService.requireUpiId(authHeader);
        return walletService.release(upiId);
    }
}
