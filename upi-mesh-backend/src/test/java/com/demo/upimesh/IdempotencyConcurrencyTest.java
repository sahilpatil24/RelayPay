package com.demo.upimesh;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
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
}
