package com.demo.upimesh;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.crypto.SignatureVerificationService;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.model.DeviceKey;
import com.demo.upimesh.model.FundingSource;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.repository.DeviceKeyRepository;
import com.demo.upimesh.service.BridgeIngestionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.security.spec.ECGenParameterSpec;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.concurrent.*;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
class IdempotencyConcurrencyTest {

    @Autowired private HybridCryptoService crypto;
    @Autowired private ServerKeyHolder serverKey;
    @Autowired private SignatureVerificationService sigVerifier;
    @Autowired private BridgeIngestionService ingestion;
    @Autowired private AccountRepository accounts;
    @Autowired private DeviceKeyRepository deviceKeys;

    private KeyPair ecKeyPair;
    private String keyId;

    @BeforeEach
    void setupKey() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("EC");
        kpg.initialize(new ECGenParameterSpec("secp256r1"));
        ecKeyPair = kpg.generateKeyPair();
        String pubBase64 = Base64.getEncoder().encodeToString(ecKeyPair.getPublic().getEncoded());
        keyId = sigVerifier.deriveKeyId(pubBase64);
        if (deviceKeys.findByKeyIdAndActiveTrue(keyId).isEmpty()) {
            var cert = sigVerifier.issueKeyCert(keyId, pubBase64);
            deviceKeys.save(new DeviceKey(
                    keyId, "alice@demo", pubBase64,
                    Instant.ofEpochMilli(cert.issuedAt()),
                    Instant.ofEpochMilli(cert.expiresAt()),
                    cert.certSignature()
            ));
        }
    }

    private MeshPacket buildSignedPacket(String sender, String receiver, BigDecimal amount, FundingSource source) throws Exception {
        long now = System.currentTimeMillis();
        PaymentInstruction instruction = new PaymentInstruction();
        instruction.setSender(sender);
        instruction.setReceiver(receiver);
        instruction.setAmount(amount);
        instruction.setNonce(UUID.randomUUID().toString());
        instruction.setSignedAt(now);
        instruction.setFundingSource(source);

        String ciphertext = crypto.encrypt(instruction, serverKey.getPublicKey());
        String packetHash = crypto.hashCiphertext(ciphertext);

        MeshPacket packet = new MeshPacket();
        packet.setVersion(1);
        packet.setTxId(UUID.randomUUID().toString());
        packet.setKeyId(keyId);
        packet.setFundingSource(source);
        packet.setCreatedAt(now);
        packet.setExpiresAt(now + 1800_000L);
        packet.setMaxHops(5);
        packet.setHopCount(0);
        packet.setCiphertext(ciphertext);

        String canonical = sigVerifier.canonicalPacketPayload(packet, packetHash);
        Signature sig = Signature.getInstance("SHA256withECDSA");
        sig.initSign(ecKeyPair.getPrivate());
        sig.update(canonical.getBytes(StandardCharsets.UTF_8));
        packet.setSignature(Base64.getEncoder().encodeToString(sig.sign()));
        return packet;
    }

    @Test
    void samePacketDeliveredConcurrentlySettlesExactlyOnceAndReturnsSameReceipt() throws Exception {
        Account aliceBefore = accounts.findByUpiId("alice@demo").orElseThrow();
        BigDecimal startBal = aliceBefore.getBalance();
        MeshPacket packet = buildSignedPacket("alice@demo", "bob@demo", new BigDecimal("50.00"), FundingSource.ONLINE_BALANCE);

        int threadCount = 8;
        ExecutorService pool = Executors.newFixedThreadPool(threadCount);
        CountDownLatch startGate = new CountDownLatch(1);
        List<Future<BridgeIngestionService.IngestResult>> futures = new ArrayList<>();

        for (int i = 0; i < threadCount; i++) {
            futures.add(pool.submit(() -> {
                startGate.await();
                return ingestion.ingest(packet, "phone-bridge-test", 0, "internet");
            }));
        }

        startGate.countDown();
        List<BridgeIngestionService.IngestResult> results = new ArrayList<>();
        for (var f : futures) {
            results.add(f.get(10, TimeUnit.SECONDS));
        }
        pool.shutdown();

        Set<Long> txIds = new HashSet<>();
        Set<String> receiptSigs = new HashSet<>();
        for (var r : results) {
            assertEquals("SETTLED", r.outcome());
            assertNotNull(r.receipt());
            txIds.add(r.transactionId());
            receiptSigs.add(r.receipt().receiptSignature());
        }
        assertEquals(1, txIds.size(), "All concurrent calls must resolve to the same transactionId");
        assertEquals(1, receiptSigs.size(), "All concurrent calls must return the same signed receipt");

        Account aliceAfter = accounts.findByUpiId("alice@demo").orElseThrow();
        assertEquals(0, startBal.subtract(new BigDecimal("50.00")).compareTo(aliceAfter.getBalance()));
    }

    @Test
    void rejectsSubCentAmountsAndSelfTransfersWithSignedRejectionReceipt() throws Exception {
        for (var testCase : new Object[][] {
                {"bob@demo", new BigDecimal("0.001")},
                {"alice@demo", new BigDecimal("1.00")}
        }) {
            MeshPacket packet = buildSignedPacket(
                    "alice@demo", (String) testCase[0], (BigDecimal) testCase[1], FundingSource.ONLINE_BALANCE);
            var result = ingestion.ingest(packet, "validation-test", 0, "internet");
            assertEquals("REJECTED", result.outcome());
            assertNotNull(result.receipt());
            assertEquals("REJECTED", result.receipt().status());
        }
    }
}
