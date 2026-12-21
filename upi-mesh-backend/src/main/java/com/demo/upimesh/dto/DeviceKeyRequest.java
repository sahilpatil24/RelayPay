package com.demo.upimesh.dto;

import jakarta.validation.constraints.NotBlank;

public record DeviceKeyRequest(@NotBlank String publicKeyBase64) {}
