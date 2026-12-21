package com.demo.upimesh.dto;

import com.demo.upimesh.model.FundingSource;
import java.math.BigDecimal;

public record TransactionSyncItem(
        String txId,
        String senderUpiId,
        String receiverUpiId,
        BigDecimal amount,
        FundingSource fundingSource,
        String remarks,
        String route,
        int hopCount,
        String status,
        String reasonCode,
        long settledAt,
        SignedReceipt receipt
) {}
