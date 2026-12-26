package com.demo.upimesh.model;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/**
 * Wire format for POST /api/bridge/ingest — zero cleartext UPI IDs, names, or amounts.
 * Only hopCount is mutable transport metadata.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public class MeshPacket {
    private int version = 1;
    private String txId;
    private String keyId;
    private FundingSource fundingSource;
    private long createdAt;
    private long expiresAt;
    private int maxHops = 5;
    private int hopCount = 0;
    private String ciphertext;
    private String signature;

    public MeshPacket() {}

    public int getVersion() { return version; }
    public void setVersion(int version) { this.version = version; }

    public String getTxId() { return txId; }
    public void setTxId(String txId) { this.txId = txId; }

    public String getKeyId() { return keyId; }
    public void setKeyId(String keyId) { this.keyId = keyId; }

    public FundingSource getFundingSource() { return fundingSource; }
    public void setFundingSource(FundingSource fundingSource) { this.fundingSource = fundingSource; }

    public long getCreatedAt() { return createdAt; }
    public void setCreatedAt(long createdAt) { this.createdAt = createdAt; }

    public long getExpiresAt() { return expiresAt; }
    public void setExpiresAt(long expiresAt) { this.expiresAt = expiresAt; }

    public int getMaxHops() { return maxHops; }
    public void setMaxHops(int maxHops) { this.maxHops = maxHops; }

    public int getHopCount() { return hopCount; }
    public void setHopCount(int hopCount) { this.hopCount = hopCount; }

    public String getCiphertext() { return ciphertext; }
    public void setCiphertext(String ciphertext) { this.ciphertext = ciphertext; }

    public String getSignature() { return signature; }
    public void setSignature(String signature) { this.signature = signature; }
}
