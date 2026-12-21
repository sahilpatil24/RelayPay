package com.demo.upimesh.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

public record OfflineLockRequest(
        @NotNull @DecimalMin("1.00") BigDecimal amount,
        Long ttlSeconds
) {}
