package com.demo.upimesh.dto;

import java.math.BigDecimal;

public record OfflineWalletStatusResponse(
        BigDecimal balance,
        BigDecimal offlineLockedBalance,
        Long offlineLockExpiresAt,
        BigDecimal maxOfflineCap,
        long clockSkewMarginSeconds,
        boolean canRelease,
        Long releaseAllowedAt
) {}
