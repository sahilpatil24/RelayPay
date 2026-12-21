package com.demo.upimesh.repository;

import com.demo.upimesh.model.Transaction;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface TransactionRepository extends JpaRepository<Transaction, Long> {
    Optional<Transaction> findByTxId(String txId);
    List<Transaction> findTop50ByOrderBySettledAtDesc();
    List<Transaction> findTop100BySenderUpiIdOrReceiverUpiIdOrderBySettledAtDesc(String senderUpiId, String receiverUpiId);
}
