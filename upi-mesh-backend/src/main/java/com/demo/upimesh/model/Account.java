package com.demo.upimesh.model;

import jakarta.persistence.*;
import java.math.BigDecimal;

/**
 * One row per registered user — doubles as both the login/profile record
 * AND the bank account, since the Flutter app treats upiId as a single
 * identifier for both. @Version gives optimistic locking on the balance
 * (see SettlementService) so concurrent debits/credits on the same account
 * retry instead of corrupting each other, without holding a DB row lock for
 * the whole transaction.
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
    }

    public Long getId() { return id; }
    public String getUpiId() { return upiId; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public String getMobile() { return mobile; }
    public String getPasswordHash() { return passwordHash; }
    public BigDecimal getBalance() { return balance; }
    public Long getVersion() { return version; }

    public void setBalance(BigDecimal balance) { this.balance = balance; }
}
