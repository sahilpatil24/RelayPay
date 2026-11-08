package com.demo.upimesh.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * The settled-transaction ledger. `packetHash` has a UNIQUE constraint as a
 * defense-in-depth backstop to the in-memory idempotency cache (see
 * IdempotencyService) — if the cache layer is ever bypassed or wrong, the
 * database itself refuses a second settlement for the same packet.
 */
@Entity
@Table(name = "transactions", uniqueConstraints = @UniqueConstraint(columnNames = "packetHash"))
public class Transaction {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true)
    private String packetHash;

    @Column(nullable = false)
    private String senderUpiId;

    @Column(nullable = false)
    private String receiverUpiId;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal amount;

    private String remarks;

    @Column(nullable = false)
    private String bridgeNodeId;

    private int hopCount;

    @Column(nullable = false)
    private Instant settledAt;

    protected Transaction() {
        // JPA
    }

    public Transaction(String packetHash, String senderUpiId, String receiverUpiId, BigDecimal amount,
                        String remarks, String bridgeNodeId, int hopCount) {
        this.packetHash = packetHash;
        this.senderUpiId = senderUpiId;
        this.receiverUpiId = receiverUpiId;
        this.amount = amount;
        this.remarks = remarks;
        this.bridgeNodeId = bridgeNodeId;
        this.hopCount = hopCount;
        this.settledAt = Instant.now();
    }

    public Long getId() { return id; }
    public String getPacketHash() { return packetHash; }
    public String getSenderUpiId() { return senderUpiId; }
    public String getReceiverUpiId() { return receiverUpiId; }
    public BigDecimal getAmount() { return amount; }
    public String getRemarks() { return remarks; }
    public String getBridgeNodeId() { return bridgeNodeId; }
    public int getHopCount() { return hopCount; }
    public Instant getSettledAt() { return settledAt; }
}
