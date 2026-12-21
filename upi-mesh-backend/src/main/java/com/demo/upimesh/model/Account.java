package com.demo.upimesh.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * One row per registered user — doubles as both the login/profile record
 * AND the bank account (with an online balance and an offline-locked wallet).
 */
@Entity
@Table(name = "accounts")
public class Account {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true)
    private String upiId;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false, unique = true)
    private String email;

    @Column(nullable = false)
    private String mobile;

    /** BCrypt hash — never the raw password. */
    @Column(nullable = false)
    private String passwordHash;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal balance = BigDecimal.ZERO;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal offlineLockedBalance = BigDecimal.ZERO;

    private Instant offlineLockExpiresAt;

    @Version
    private Long version;

    protected Account() {
        // JPA
    }

    public Account(String upiId, String name, String email, String mobile, String passwordHash, BigDecimal balance) {
        this.upiId = upiId;
        this.name = name;
        this.email = email;
        this.mobile = mobile;
        this.passwordHash = passwordHash;
        this.balance = balance;
        this.offlineLockedBalance = BigDecimal.ZERO;
    }

    public Long getId() { return id; }
    public String getUpiId() { return upiId; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public String getMobile() { return mobile; }
    public String getPasswordHash() { return passwordHash; }
    public BigDecimal getBalance() { return balance; }
    public BigDecimal getOfflineLockedBalance() { return offlineLockedBalance; }
    public Instant getOfflineLockExpiresAt() { return offlineLockExpiresAt; }
    public Long getVersion() { return version; }

    public void setBalance(BigDecimal balance) { this.balance = balance; }
    public void setOfflineLockedBalance(BigDecimal offlineLockedBalance) {
        this.offlineLockedBalance = offlineLockedBalance;
    }
    public void setOfflineLockExpiresAt(Instant offlineLockExpiresAt) {
        this.offlineLockExpiresAt = offlineLockExpiresAt;
    }
}
