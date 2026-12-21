package com.demo.upimesh.model;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.math.BigDecimal;

/**
 * Decrypted payload inside MeshPacket.ciphertext.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public class PaymentInstruction {
    private String sender;
    private String receiver;
    private BigDecimal amount;
    private String nonce;
    private long signedAt;
    private FundingSource fundingSource;
    private String remarks;

    public PaymentInstruction() {}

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

    public FundingSource getFundingSource() { return fundingSource; }
    public void setFundingSource(FundingSource fundingSource) { this.fundingSource = fundingSource; }

    public String getRemarks() { return remarks; }
    public void setRemarks(String remarks) { this.remarks = remarks; }
}
