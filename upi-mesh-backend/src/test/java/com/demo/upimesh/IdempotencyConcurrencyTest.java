package com.demo.upimesh;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.service.BridgeIngestionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

import java.math.BigDecimal;
import java.util.UUID;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * The headline test for this whole project: fires the SAME encrypted packet
 * at BridgeIngestionService.ingest() from 3 threads simultaneously, and
 * asserts exactly one settles while the other two are dropped as duplicates
 * — proving the atomic-claim idempotency mechanism actually holds under
 * real concurrency, not just in the happy-path single-request case.
 */
@SpringBootTest
class IdempotencyConcurrencyTest {

    @Autowired private HybridCryptoService crypto;
    @Autowired private ServerKeyHolder serverKey;
    @Autowired private BridgeIngestionService ingestion;
    @Autowired private AccountRepository accounts;

    @Test
    void samePacketDeliveredConcurrentlySettlesExactlyOnce() throws Exception {
        PaymentInstruction instruction = new PaymentInstruction();
        instruction.setSender("alice@demo");
        instruction.setReceiver("bob@demo");
        instruction.setAmount(new BigDecimal("50.00"));
        instruction.setNonce(UUID.randomUUID().toString());
        instruction.setSignedAt(System.currentTimeMillis());

        String ciphertext = crypto.encrypt(instruction, serverKey.getPublicKey());

        MeshPacket packet = new MeshPacket();
        packet.setPacketId(UUID.randomUUID().toString());
        packet.setTtl(5);
        packet.setCreatedAt(System.currentTimeMillis());
        packet.setCiphertext(ciphertext);

        int threadCount = 3;
        ExecutorService pool = Executors.newFixedThreadPool(threadCount);
        CountDownLatch startGate = new CountDownLatch(1);
        CountDownLatch doneGate = new CountDownLatch(threadCount);
        AtomicInteger settledCount = new AtomicInteger();
        AtomicInteger duplicateCount = new AtomicInteger();

        for (int i = 0; i < threadCount; i++) {
            pool.submit(() -> {
                try {
                    startGate.await();
                    var result = ingestion.ingest(packet, "phone-bridge-test", 1);
                    if ("SETTLED".equals(result.outcome())) settledCount.incrementAndGet();
                    if ("DUPLICATE_DROPPED".equals(result.outcome())) duplicateCount.incrementAndGet();
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                } finally {
                    doneGate.countDown();
                }
            });
        }

        startGate.countDown(); // release all 3 threads at the same instant
        doneGate.await(10, TimeUnit.SECONDS);
        pool.shutdown();

        assertEquals(1, settledCount.get(), "Exactly one thread should settle the payment");
        assertEquals(threadCount - 1, duplicateCount.get(), "The rest should be dropped as duplicates");
    }

    @Test
    void failedSettlementCanBeRetriedAfterTheAccountIsFunded() throws Exception {
        Account sender = accounts.findByUpiId("alice@demo").orElseThrow();
        BigDecimal initialBalance = sender.getBalance();
        BigDecimal amount = initialBalance.add(new BigDecimal("1.00"));

        PaymentInstruction instruction = new PaymentInstruction();
        instruction.setSender("alice@demo");
        instruction.setReceiver("bob@demo");
        instruction.setAmount(amount);
        instruction.setNonce(UUID.randomUUID().toString());
        instruction.setSignedAt(System.currentTimeMillis());

        MeshPacket packet = new MeshPacket();
        packet.setPacketId(UUID.randomUUID().toString());
        packet.setTtl(5);
        packet.setCreatedAt(System.currentTimeMillis());
        packet.setCiphertext(crypto.encrypt(instruction, serverKey.getPublicKey()));

        var rejected = ingestion.ingest(packet, "retry-test", 1);
        assertEquals("INVALID", rejected.outcome());

        sender.setBalance(initialBalance.add(amount));
        accounts.saveAndFlush(sender);
        var retried = ingestion.ingest(packet, "retry-test", 1);

        assertEquals("SETTLED", retried.outcome());
        Account restoredSender = accounts.findByUpiId("alice@demo").orElseThrow();
        assertEquals(0, initialBalance.compareTo(restoredSender.getBalance()));
    }

    @Test
    void rejectsSubCentAmountsAndSelfTransfers() throws Exception {
        for (var testCase : new Object[][] {
                {"bob@demo", new BigDecimal("0.001")},
                {"alice@demo", new BigDecimal("1.00")}
        }) {
            PaymentInstruction instruction = new PaymentInstruction();
            instruction.setSender("alice@demo");
            instruction.setReceiver((String) testCase[0]);
            instruction.setAmount((BigDecimal) testCase[1]);
            instruction.setNonce(UUID.randomUUID().toString());
            instruction.setSignedAt(System.currentTimeMillis());

            MeshPacket packet = new MeshPacket();
            packet.setPacketId(UUID.randomUUID().toString());
            packet.setTtl(5);
            packet.setCreatedAt(System.currentTimeMillis());
            packet.setCiphertext(crypto.encrypt(instruction, serverKey.getPublicKey()));

            var result = ingestion.ingest(packet, "validation-test", 1);
            assertEquals("INVALID", result.outcome());
        }
    }
}
