package com.demo.upimesh.controller;

import com.demo.upimesh.crypto.SignatureVerificationService;
import com.demo.upimesh.dto.AuthResponse;
import com.demo.upimesh.dto.DeviceKeyRequest;
import com.demo.upimesh.dto.LoginRequest;
import com.demo.upimesh.dto.RegisterRequest;
import com.demo.upimesh.dto.SignedKeyCert;
import com.demo.upimesh.dto.UserResponse;
import com.demo.upimesh.model.DeviceKey;
import com.demo.upimesh.repository.DeviceKeyRepository;
import com.demo.upimesh.security.TokenService;
import com.demo.upimesh.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.Instant;
import java.util.Optional;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    @Autowired private AuthService authService;
    @Autowired private TokenService tokenService;
    @Autowired private SignatureVerificationService sigVerifier;
    @Autowired private DeviceKeyRepository deviceKeys;

    @PostMapping("/register")
    public ResponseEntity<UserResponse> register(@Valid @RequestBody RegisterRequest req) {
        UserResponse response = authService.register(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest req) {
        return ResponseEntity.ok(authService.login(req));
    }

    @PostMapping("/device-key")
    public ResponseEntity<SignedKeyCert> registerDeviceKey(
            @RequestHeader(value = "Authorization", required = false) String authHeader,
            @Valid @RequestBody DeviceKeyRequest req
    ) throws Exception {
        String upiId = tokenService.requireUpiId(authHeader);
        sigVerifier.parseEcPublicKey(req.publicKeyBase64());
        String keyId = sigVerifier.deriveKeyId(req.publicKeyBase64());

        Optional<DeviceKey> existing = deviceKeys.findByKeyIdAndActiveTrue(keyId);
        if (existing.isPresent()) {
            DeviceKey dk = existing.get();
            if (!dk.getUpiId().equals(upiId)) {
                return ResponseEntity.status(HttpStatus.CONFLICT).build();
            }
            return ResponseEntity.ok(new SignedKeyCert(
                    dk.getKeyId(), dk.getPublicKeyBase64(),
                    dk.getIssuedAt().toEpochMilli(), dk.getExpiresAt().toEpochMilli(),
                    dk.getCertSignature()
            ));
        }

        SignedKeyCert cert = sigVerifier.issueKeyCert(keyId, req.publicKeyBase64());
        DeviceKey saved = new DeviceKey(
                cert.keyId(), upiId, cert.publicKeyBase64(),
                Instant.ofEpochMilli(cert.issuedAt()),
                Instant.ofEpochMilli(cert.expiresAt()),
                cert.certSignature()
        );
        deviceKeys.save(saved);
        return ResponseEntity.ok(cert);
    }
}
