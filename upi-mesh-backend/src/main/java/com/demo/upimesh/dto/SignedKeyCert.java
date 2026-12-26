package com.demo.upimesh.dto;

public record SignedKeyCert(
        String keyId,
        String publicKeyBase64,
        long issuedAt,
        long expiresAt,
        String certSignature
) {}
