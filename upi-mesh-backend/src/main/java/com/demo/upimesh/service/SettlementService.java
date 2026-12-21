package com.demo.upimesh.service;

import com.demo.upimesh.crypto.ReceiptSigningService;
import com.demo.upimesh.dto.SignedReceipt;
import com.demo.upimesh.exception.SettlementException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.model.FundingSource;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.model.Transaction;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.repository.TransactionRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.util.Optional;

@Service
public class SettlementService {

    @Autowired private AccountRepository accounts;
    @Autowired private TransactionRepository transactions;
    @Autowired private ReceiptSigningService receiptSigner;

    @Transactional
    public Transaction settleOrRecordRejection(MeshPacket packet, PaymentInstruction instruction,
                                               String packetHash, String bridgeNodeId, String route) throws Exception {
        // Double-check DB inside transaction in case another node/thread just committed
        Optional<Transaction> existing = transactions.findByTxId(packet.getTxId());
        if (existing.isPresent()) {
            return existing.get();
        }

        String senderId = instruction.getSender();
        String receiverId = instruction.getReceiver();

        // Lock accounts in deterministic lexicographical order to prevent deadlocks
        Account sender;
        Account receiver;
        if (senderId.compareTo(receiverId) <= 0) {
            sender = accounts.findLockedByUpiId(senderId).orElse(null);
            receiver = senderId.equals(receiverId) ? sender : accounts.findLockedByUpiId(receiverId).orElse(null);
        } else {
            receiver = accounts.findLockedByUpiId(receiverId).orElse(null);
            sender = accounts.findLockedByUpiId(senderId).orElse(null);
        }

        String rejectionReason = validateBusinessRules(packet, instruction, sender, receiver);
        Instant settledAt = Instant.now();

        if (rejectionReason != null) {
            BigDecimal safeAmount = instruction.getAmount() == null ? BigDecimal.ZERO
                    : instruction.getAmount().setScale(2, RoundingMode.HALF_UP);
            SignedReceipt receipt = receiptSigner.signReceipt(
                    packet.getTxId(), packetHash, "REJECTED", rejectionReason, settledAt);
            Transaction rejectedTx = new Transaction(
                    packet.getTxId(), packetHash, senderId, receiverId == null ? "" : receiverId,
                    safeAmount, packet.getFundingSource(), instruction.getRemarks(),
                    bridgeNodeId, route, packet.getHopCount(),
                    "REJECTED", rejectionReason, settledAt, receipt.receiptSignature()
            );
            return transactions.save(rejectedTx);
        }

        BigDecimal amount = instruction.getAmount().setScale(2, RoundingMode.UNNECESSARY);
        if (packet.getFundingSource() == FundingSource.OFFLINE_WALLET) {
            sender.setOfflineLockedBalance(sender.getOfflineLockedBalance().subtract(amount));
        } else {
            sender.setBalance(sender.getBalance().subtract(amount));
        }
        receiver.setBalance(receiver.getBalance().add(amount));
        accounts.save(sender);
        accounts.save(receiver);

        SignedReceipt receipt = receiptSigner.signReceipt(
                packet.getTxId(), packetHash, "SETTLED", null, settledAt);
        Transaction settledTx = new Transaction(
                packet.getTxId(), packetHash, sender.getUpiId(), receiver.getUpiId(),
                amount, packet.getFundingSource(), instruction.getRemarks(),
                bridgeNodeId, route, packet.getHopCount(),
                "SETTLED", null, settledAt, receipt.receiptSignature()
        );
        return transactions.save(settledTx);
    }

    private String validateBusinessRules(MeshPacket packet, PaymentInstruction instruction,
                                         Account sender, Account receiver) {
        if (sender == null) return "unknown_sender";
        if (receiver == null) return "unknown_receiver";
        if (sender.getUpiId().equals(receiver.getUpiId())) return "self_transfer_not_allowed";

        BigDecimal amount = instruction.getAmount();
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) return "invalid_amount";
        try {
            amount = amount.setScale(2, RoundingMode.UNNECESSARY);
        } catch (ArithmeticException e) {
            return "invalid_amount_precision";
        }

        if (packet.getFundingSource() == FundingSource.OFFLINE_WALLET) {
            if (sender.getOfflineLockExpiresAt() == null) {
                return "no_active_offline_lock";
            }
            if (packet.getExpiresAt() > sender.getOfflineLockExpiresAt().toEpochMilli()) {
                return "packet_expiry_exceeds_lock_expiry";
            }
            if (sender.getOfflineLockedBalance().compareTo(amount) < 0) {
                return "insufficient_offline_locked_balance";
            }
        } else {
            if (sender.getBalance().compareTo(amount) < 0) {
                return "insufficient_balance";
            }
        }
        return null;
    }
}
