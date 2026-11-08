package com.demo.upimesh.model;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/**
 * Wire format for POST /api/bridge/ingest — matches the Flutter client's
 * MeshPacket.toWireJson() field-for-field: packetId, ttl, createdAt, ciphertext.
 */
@JsonIgnoreProperties(ignoreUnknown = true)
public class MeshPacket {
    private String packetId;
    private int ttl;
    private long createdAt;
    private String ciphertext;

    public MeshPacket() {
        // Jackson
    }

    public String getPacketId() { return packetId; }
    public void setPacketId(String packetId) { this.packetId = packetId; }

    public int getTtl() { return ttl; }
    public void setTtl(int ttl) { this.ttl = ttl; }

    public long getCreatedAt() { return createdAt; }
    public void setCreatedAt(long createdAt) { this.createdAt = createdAt; }

    public String getCiphertext() { return ciphertext; }
    public void setCiphertext(String ciphertext) { this.ciphertext = ciphertext; }
}
