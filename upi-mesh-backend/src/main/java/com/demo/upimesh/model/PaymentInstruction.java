package com.demo.upimesh.model;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.math.BigDecimal;

/**
 * The DECRYPTED payload inside a MeshPacket's ciphertext — matches the
 * Flutter client's PaymentInstruction.toJson() field-for-field: sender,
 * receiver, amount, nonce, signedAt, and optional remarks.
 *
 * @JsonIgnoreProperties(ignoreUnknown = true) is deliberate insurance: if the
 * client ever adds a field this class doesn't know about yet, decryption
 * shouldn't fail over it.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public class PaymentInstruction {
    private String sender;
    private String receiver;
    private BigDecimal amount;
    private String nonce;
    private long signedAt;
    private String remarks;

    public PaymentInstruction() {
        // Jackson
    }

    public String getSender() { return sender; }
    public void setSender(String sender) { this.sender = sender; }

    public String getReceiver() { return receiver; }
    public void setReceiver(String receiver) { this.receiver = receiver; }

    public BigDecimal getAmount() { return amount; }
    public void setAmount(BigDecimal amount) { this.amount = amount; }

    public String getNonce() { return nonce; }
    public void setNonce(String nonce) { this.nonce = nonce; }

    public long getSignedAt() { return signedAt; }
    public void setSignedAt(long signedAt) { this.signedAt = signedAt; }

    public String getRemarks() { return remarks; }
    public void setRemarks(String remarks) { this.remarks = remarks; }
}
