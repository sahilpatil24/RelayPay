package com.demo.upimesh.dto;

/**
 * Server-signed receipt for SETTLED or REJECTED transactions.
 * Zero cleartext names, UPI IDs, or amounts.
 */
public record SignedReceipt(
        int version,
        String txId,
        String packetHash,
        String status,
        String reasonCode,
        long settledAt,
        String receiptSignature
) {}
