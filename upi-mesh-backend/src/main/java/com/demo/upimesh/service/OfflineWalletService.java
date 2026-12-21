package com.demo.upimesh.service;

import com.demo.upimesh.dto.OfflineWalletStatusResponse;
import com.demo.upimesh.exception.ConflictException;
import com.demo.upimesh.exception.NotFoundException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.repository.AccountRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;

@Service
public class OfflineWalletService {

    @Autowired private AccountRepository accounts;

    @Value("${upi.mesh.offline-wallet-cap:500.00}")
    private BigDecimal offlineCap;

    @Value("${upi.mesh.packet-max-age-seconds:3600}")
    private long defaultLockTtlSeconds;

    @Value("${upi.mesh.clock-skew-margin-seconds:300}")
    private long clockSkewMarginSeconds;

    @Transactional
    public OfflineWalletStatusResponse lock(String upiId, BigDecimal amount, Long requestedTtlSeconds) {
        Account account = accounts.findLockedByUpiId(upiId)
                .orElseThrow(() -> new NotFoundException("Account not found: " + upiId));

        BigDecimal scaled = amount.setScale(2, RoundingMode.UNNECESSARY);
        if (scaled.compareTo(BigDecimal.ZERO) <= 0) {
            throw new ConflictException("Lock amount must be positive.");
        }
        long ttl = (requestedTtlSeconds == null || requestedTtlSeconds <= 0)
                ? defaultLockTtlSeconds : Math.min(requestedTtlSeconds, defaultLockTtlSeconds);

        BigDecimal newLocked = account.getOfflineLockedBalance().add(scaled);
        if (newLocked.compareTo(offlineCap) > 0) {
            throw new ConflictException("Offline wallet cap of " + offlineCap + " exceeded.");
        }
        if (account.getBalance().compareTo(scaled) < 0) {
            throw new ConflictException("Insufficient online balance to lock.");
        }

        account.setBalance(account.getBalance().subtract(scaled));
        account.setOfflineLockedBalance(newLocked);
        Instant expiresAt = Instant.now().plusSeconds(ttl);
        if (account.getOfflineLockExpiresAt() == null || expiresAt.isAfter(account.getOfflineLockExpiresAt())) {
            account.setOfflineLockExpiresAt(expiresAt);
        }
        accounts.save(account);
        return toStatus(account);
    }

    @Transactional
    public OfflineWalletStatusResponse release(String upiId) {
        Account account = accounts.findLockedByUpiId(upiId)
                .orElseThrow(() -> new NotFoundException("Account not found: " + upiId));

        if (account.getOfflineLockedBalance().compareTo(BigDecimal.ZERO) <= 0) {
            account.setOfflineLockExpiresAt(null);
            accounts.save(account);
            return toStatus(account);
        }

        Instant expiresAt = account.getOfflineLockExpiresAt();
        if (expiresAt != null) {
            Instant releaseAllowedAt = expiresAt.plusSeconds(clockSkewMarginSeconds);
            if (Instant.now().isBefore(releaseAllowedAt)) {
                throw new ConflictException("Locked funds cannot be released until " + releaseAllowedAt);
            }
        }

        account.setBalance(account.getBalance().add(account.getOfflineLockedBalance()));
        account.setOfflineLockedBalance(BigDecimal.ZERO);
        account.setOfflineLockExpiresAt(null);
        accounts.save(account);
        return toStatus(account);
    }

    @Transactional(readOnly = true)
    public OfflineWalletStatusResponse status(String upiId) {
        Account account = accounts.findByUpiId(upiId)
                .orElseThrow(() -> new NotFoundException("Account not found: " + upiId));
        return toStatus(account);
    }

    private OfflineWalletStatusResponse toStatus(Account account) {
        Instant exp = account.getOfflineLockExpiresAt();
        Instant releaseAllowed = exp == null ? null : exp.plusSeconds(clockSkewMarginSeconds);
        boolean canRelease = account.getOfflineLockedBalance().compareTo(BigDecimal.ZERO) > 0
                && (releaseAllowed == null || !Instant.now().isBefore(releaseAllowed));
        return new OfflineWalletStatusResponse(
                account.getBalance(),
                account.getOfflineLockedBalance(),
                exp == null ? null : exp.toEpochMilli(),
                offlineCap,
                clockSkewMarginSeconds,
                canRelease,
                releaseAllowed == null ? null : releaseAllowed.toEpochMilli()
        );
    }
}
