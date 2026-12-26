package com.demo.upimesh.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * Processed transaction ledger (SETTLED or REJECTED).
 * `txId` has a UNIQUE constraint so duplicate submissions always resolve to the stored result.
 */
@Entity
@Table(name = "transactions", uniqueConstraints = @UniqueConstraint(columnNames = "txId"))
public class Transaction {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, unique = true, length = 64)
    private String txId;

    @Column(nullable = false, length = 64)
    private String packetHash;

    @Column(nullable = false)
    private String senderUpiId;

    @Column(nullable = false)
    private String receiverUpiId;

    @Column(nullable = false, precision = 19, scale = 2)
    private BigDecimal amount;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 32)
    private FundingSource fundingSource;

    private String remarks;

    @Column(nullable = false)
    private String bridgeNodeId;

    @Column(nullable = false, length = 16)
    private String route;

    private int hopCount;

    @Column(nullable = false, length = 16)
    private String status; // SETTLED or REJECTED

    private String reasonCode;

    @Column(nullable = false)
    private Instant settledAt;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String receiptSignature;

    protected Transaction() {
        // JPA
    }

    public Transaction(String txId, String packetHash, String senderUpiId, String receiverUpiId,
                       BigDecimal amount, FundingSource fundingSource, String remarks,
                       String bridgeNodeId, String route, int hopCount,
                       String status, String reasonCode, Instant settledAt, String receiptSignature) {
        this.txId = txId;
        this.packetHash = packetHash;
        this.senderUpiId = senderUpiId;
        this.receiverUpiId = receiverUpiId;
        this.amount = amount;
        this.fundingSource = fundingSource;
        this.remarks = remarks;
        this.bridgeNodeId = bridgeNodeId;
        this.route = route;
        this.hopCount = hopCount;
        this.status = status;
        this.reasonCode = reasonCode;
        this.settledAt = settledAt;
        this.receiptSignature = receiptSignature;
    }

    public Long getId() { return id; }
    public String getTxId() { return txId; }
    public String getPacketHash() { return packetHash; }
    public String getSenderUpiId() { return senderUpiId; }
    public String getReceiverUpiId() { return receiverUpiId; }
    public BigDecimal getAmount() { return amount; }
    public FundingSource getFundingSource() { return fundingSource; }
    public String getRemarks() { return remarks; }
    public String getBridgeNodeId() { return bridgeNodeId; }
    public String getRoute() { return route; }
    public int getHopCount() { return hopCount; }
    public String getStatus() { return status; }
    public String getReasonCode() { return reasonCode; }
    public Instant getSettledAt() { return settledAt; }
    public String getReceiptSignature() { return receiptSignature; }
}
