package com.demo.upimesh.controller;

import com.demo.upimesh.dto.SignedReceipt;
import com.demo.upimesh.dto.TransactionSyncItem;
import com.demo.upimesh.model.Transaction;
import com.demo.upimesh.repository.TransactionRepository;
import com.demo.upimesh.security.TokenService;
import com.demo.upimesh.service.BridgeIngestionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.Optional;

@RestController
@RequestMapping("/api/transactions")
public class TransactionController {

    @Autowired private TransactionRepository transactions;
    @Autowired private BridgeIngestionService ingestion;
    @Autowired private TokenService tokenService;

    @GetMapping
    public List<Transaction> recent() {
        return transactions.findTop50ByOrderBySettledAtDesc();
    }

    @GetMapping("/{txId}/receipt")
    public ResponseEntity<?> getReceipt(@PathVariable String txId) {
        Optional<Transaction> tx = transactions.findByTxId(txId);
        if (tx.isEmpty()) {
            return ResponseEntity.status(HttpStatus.ACCEPTED).body(Map.of("status", "PENDING", "txId", txId));
        }
        return ResponseEntity.ok(ingestion.toResult(tx.get(), true));
    }

    @GetMapping("/sync")
    public List<TransactionSyncItem> sync(
            @RequestHeader(value = "Authorization", required = false) String authHeader
    ) {
        String upiId = tokenService.requireUpiId(authHeader);
        return transactions.findTop100BySenderUpiIdOrReceiverUpiIdOrderBySettledAtDesc(upiId, upiId)
                .stream()
                .map(tx -> new TransactionSyncItem(
                        tx.getTxId(),
                        tx.getSenderUpiId(),
                        tx.getReceiverUpiId(),
                        tx.getAmount(),
                        tx.getFundingSource(),
                        tx.getRemarks(),
                        tx.getRoute(),
                        tx.getHopCount(),
                        tx.getStatus(),
                        tx.getReasonCode(),
                        tx.getSettledAt().toEpochMilli(),
                        new SignedReceipt(
                                1,
                                tx.getTxId(),
                                tx.getPacketHash(),
                                tx.getStatus(),
                                tx.getReasonCode(),
                                tx.getSettledAt().toEpochMilli(),
                                tx.getReceiptSignature()
                        )
                ))
                .toList();
    }
}
