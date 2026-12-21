package com.demo.upimesh.model;

import jakarta.persistence.*;
import java.time.Instant;

/**
 * Registered Android Keystore ECDSA P-256 public key bound to a user's UPI ID.
 */
@Entity
@Table(name = "device_keys", indexes = {
    @Index(name = "idx_device_keys_upi", columnList = "upiId")
})
public class DeviceKey {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 64)
    private String keyId;

    @Column(nullable = false)
    private String upiId;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String publicKeyBase64;

    @Column(nullable = false)
    private Instant issuedAt;

    @Column(nullable = false)
    private Instant expiresAt;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String certSignature;

    @Column(nullable = false)
    private boolean active = true;

    protected DeviceKey() {}

    public DeviceKey(String keyId, String upiId, String publicKeyBase64,
                     Instant issuedAt, Instant expiresAt, String certSignature) {
        this.keyId = keyId;
        this.upiId = upiId;
        this.publicKeyBase64 = publicKeyBase64;
        this.issuedAt = issuedAt;
        this.expiresAt = expiresAt;
        this.certSignature = certSignature;
        this.active = true;
    }

    public Long getId() { return id; }
    public String getKeyId() { return keyId; }
    public String getUpiId() { return upiId; }
    public String getPublicKeyBase64() { return publicKeyBase64; }
    public Instant getIssuedAt() { return issuedAt; }
    public Instant getExpiresAt() { return expiresAt; }
    public String getCertSignature() { return certSignature; }
    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }
}
