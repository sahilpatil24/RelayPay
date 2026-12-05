package com.demo.upimesh.service;

import com.demo.upimesh.exception.SettlementException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.model.Transaction;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.repository.TransactionRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * The actual money movement. @Transactional means the debit, the credit,
 * and the ledger insert either ALL commit together or ALL roll back
 * together — there's no window where the sender is debited but the
 * receiver isn't credited.
 *
 * Account.version (optimistic locking, see that entity) means concurrent
 * settlements touching the SAME account retry rather than silently
 * overwriting each other's balance change.
 */
@Service
public class SettlementService {

    @Autowired private AccountRepository accounts;
    @Autowired private TransactionRepository transactions;

    @Transactional
    public Transaction settle(PaymentInstruction instruction, String packetHash, String bridgeNodeId, int hopCount) {
        Account sender = accounts.findByUpiId(instruction.getSender())
                .orElseThrow(() -> new SettlementException("Unknown sender UPI ID: " + instruction.getSender()));
        Account receiver = accounts.findByUpiId(instruction.getReceiver())
                .orElseThrow(() -> new SettlementException("Unknown receiver UPI ID: " + instruction.getReceiver()));

        BigDecimal amount = instruction.getAmount();
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new SettlementException("Invalid amount: " + amount);
        }
        try {
            amount = amount.setScale(2, RoundingMode.UNNECESSARY);
        } catch (ArithmeticException e) {
            throw new SettlementException("Amount must use no more than two decimal places.");
        }
        if (sender.getUpiId().equals(receiver.getUpiId())) {
            throw new SettlementException("Sender and receiver must be different accounts.");
        }
        if (sender.getBalance().compareTo(amount) < 0) {
            throw new SettlementException("Insufficient balance for " + sender.getUpiId());
        }

        sender.setBalance(sender.getBalance().subtract(amount));
        receiver.setBalance(receiver.getBalance().add(amount));
        accounts.save(sender);
        accounts.save(receiver);

        Transaction tx = new Transaction(
                packetHash, sender.getUpiId(), receiver.getUpiId(), amount,
                instruction.getRemarks(), bridgeNodeId, hopCount
        );
        return transactions.save(tx);
    }
}
