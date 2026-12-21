package com.demo.upimesh;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.ReceiptSigningService;
import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.crypto.SignatureVerificationService;
import com.demo.upimesh.exception.ConflictException;
import com.demo.upimesh.model.Account;
import com.demo.upimesh.model.DeviceKey;
import com.demo.upimesh.model.FundingSource;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.repository.AccountRepository;
import com.demo.upimesh.repository.DeviceKeyRepository;
import com.demo.upimesh.service.BridgeIngestionService;
import com.demo.upimesh.service.OfflineWalletService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.*;
import java.security.spec.ECGenParameterSpec;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
class RelayPaySecurityAndWalletTest {

    @Autowired private HybridCryptoService crypto;
    @Autowired private ServerKeyHolder serverKey;
    @Autowired private SignatureVerificationService sigVerifier;
    @Autowired private ReceiptSigningService receiptSigner;
    @Autowired private BridgeIngestionService ingestion;
    @Autowired private OfflineWalletService walletService;
    @Autowired private AccountRepository accounts;
    @Autowired private DeviceKeyRepository deviceKeys;

    private KeyPair aliceKey;
    private String aliceKeyId;
    private KeyPair bobKey;
    private String bobKeyId;

    @BeforeEach
    void setupKeys() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("EC");
        kpg.initialize(new ECGenParameterSpec("secp256r1"));

        aliceKey = kpg.generateKeyPair();
        String alicePub = Base64.getEncoder().encodeToString(aliceKey.getPublic().getEncoded());
        aliceKeyId = sigVerifier.deriveKeyId(alicePub);
        var aliceCert = sigVerifier.issueKeyCert(aliceKeyId, alicePub);
        deviceKeys.save(new DeviceKey(aliceKeyId, "alice@demo", alicePub,
                Instant.ofEpochMilli(aliceCert.issuedAt()), Instant.ofEpochMilli(aliceCert.expiresAt()), aliceCert.certSignature()));

        bobKey = kpg.generateKeyPair();
        String bobPub = Base64.getEncoder().encodeToString(bobKey.getPublic().getEncoded());
        bobKeyId = sigVerifier.deriveKeyId(bobPub);
        var bobCert = sigVerifier.issueKeyCert(bobKeyId, bobPub);
        deviceKeys.save(new DeviceKey(bobKeyId, "bob@demo", bobPub,
                Instant.ofEpochMilli(bobCert.issuedAt()), Instant.ofEpochMilli(bobCert.expiresAt()), bobCert.certSignature()));
    }

    private MeshPacket signPacket(KeyPair kp, String keyId, String sender, String receiver,
                                  BigDecimal amount, FundingSource outerSource, FundingSource innerSource,
                                  long createdAt, long expiresAt, String txId) throws Exception {
        PaymentInstruction instruction = new PaymentInstruction();
        instruction.setSender(sender);
        instruction.setReceiver(receiver);
        instruction.setAmount(amount);
        instruction.setNonce(UUID.randomUUID().toString());
        instruction.setSignedAt(createdAt);
        instruction.setFundingSource(innerSource);

        String ciphertext = crypto.encrypt(instruction, serverKey.getPublicKey());
        String packetHash = crypto.hashCiphertext(ciphertext);

        MeshPacket packet = new MeshPacket();
        packet.setVersion(1);
        packet.setTxId(txId);
        packet.setKeyId(keyId);
        packet.setFundingSource(outerSource);
        packet.setCreatedAt(createdAt);
        packet.setExpiresAt(expiresAt);
        packet.setMaxHops(5);
        packet.setHopCount(0);
        packet.setCiphertext(ciphertext);

        String canonical = sigVerifier.canonicalPacketPayload(packet, packetHash);
        Signature sig = Signature.getInstance("SHA256withECDSA");
        sig.initSign(kp.getPrivate());
        sig.update(canonical.getBytes(StandardCharsets.UTF_8));
        packet.setSignature(Base64.getEncoder().encodeToString(sig.sign()));
        return packet;
    }

    @Test
    void unsignedHopCountDoesNotCauseBankRejectionAndTamperedFieldsFail() throws Exception {
        long now = System.currentTimeMillis();
        MeshPacket valid = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("10.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 1800_000L, UUID.randomUUID().toString());

        // Relay increments hopCount beyond 5 — bank must NOT reject based on hopCount
        valid.setHopCount(9);
        var ok = ingestion.ingest(valid, "bridge-1", 9, "internet");
        assertEquals("SETTLED", ok.outcome());
        assertNotNull(ok.receipt());

        // Verify server RSA signature on receipt
        Signature rsaVerify = Signature.getInstance("SHA256withRSA");
        rsaVerify.initVerify(serverKey.getPublicKey());
        String canonicalReceipt = receiptSigner.canonicalReceiptPayload(
                ok.receipt().version(), ok.receipt().txId(), ok.receipt().packetHash(),
                ok.receipt().status(), ok.receipt().reasonCode(), ok.receipt().settledAt());
        rsaVerify.update(canonicalReceipt.getBytes(StandardCharsets.UTF_8));
        assertTrue(rsaVerify.verify(Base64.getDecoder().decode(ok.receipt().receiptSignature())));

        // Tampered expiresAt must fail signature check
        MeshPacket tampered = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("10.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 1800_000L, UUID.randomUUID().toString());
        tampered.setExpiresAt(now + 1900_000L);
        var bad = ingestion.ingest(tampered, "bridge-1", 0, "internet");
        assertEquals("INVALID", bad.outcome());
        assertEquals("invalid_signature", bad.reason());
    }

    @Test
    void forgedPacketDoesNotPoisonTxIdForRealPacket() throws Exception {
        long now = System.currentTimeMillis();
        String sharedTxId = UUID.randomUUID().toString();

        // Attacker submits forged packet using alice's txId but bob's keyId (ownership mismatch)
        MeshPacket forged = signPacket(bobKey, bobKeyId, "alice@demo", "bob@demo",
                new BigDecimal("25.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 1800_000L, sharedTxId);
        var forgedRes = ingestion.ingest(forged, "attacker", 0, "internet");
        assertEquals("INVALID", forgedRes.outcome());
        assertEquals("key_owner_mismatch", forgedRes.reason());

        // Real sender submits valid packet with the same txId — must succeed!
        MeshPacket real = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("25.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 1800_000L, sharedTxId);
        var realRes = ingestion.ingest(real, "bridge-1", 0, "internet");
        assertEquals("SETTLED", realRes.outcome());
    }

    @Test
    void fundingSourceMismatchAndMaxAgeAreRejected() throws Exception {
        long now = System.currentTimeMillis();
        MeshPacket mismatch = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("5.00"), FundingSource.OFFLINE_WALLET, FundingSource.ONLINE_BALANCE,
                now, now + 1800_000L, UUID.randomUUID().toString());
        var res = ingestion.ingest(mismatch, "bridge-1", 0, "ble");
        assertEquals("INVALID", res.outcome());
        assertEquals("funding_source_mismatch", res.reason());

        MeshPacket tooLong = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("5.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 7200_000L, UUID.randomUUID().toString());
        var res2 = ingestion.ingest(tooLong, "bridge-1", 0, "internet");
        assertEquals("INVALID", res2.outcome());
        assertEquals("expiry_exceeds_max_age", res2.reason());
    }

    @Test
    void offlineWalletCapLockExpiryAndSkewGatedRelease() throws Exception {
        assertThrows(ConflictException.class, () ->
                walletService.lock("carol@demo", new BigDecimal("600.00"), 3600L));

        var locked = walletService.lock("carol@demo", new BigDecimal("200.00"), 3600L);
        assertEquals(0, new BigDecimal("200.00").compareTo(locked.offlineLockedBalance()));
        assertFalse(locked.canRelease());

        // Cannot release before expiry + clock skew margin
        assertThrows(ConflictException.class, () -> walletService.release("carol@demo"));

        // Simulate expired lock past clock-skew margin (300s)
        Account carol = accounts.findByUpiId("carol@demo").orElseThrow();
        carol.setOfflineLockExpiresAt(Instant.now().minusSeconds(400));
        accounts.saveAndFlush(carol);

        var released = walletService.release("carol@demo");
        assertEquals(0, BigDecimal.ZERO.compareTo(released.offlineLockedBalance()));
    }

    @Test
    void lateDuplicateReturnsOriginalReceiptEvenAfterExpiry() throws Exception {
        long now = System.currentTimeMillis();
        MeshPacket packet = signPacket(aliceKey, aliceKeyId, "alice@demo", "bob@demo",
                new BigDecimal("15.00"), FundingSource.ONLINE_BALANCE, FundingSource.ONLINE_BALANCE,
                now, now + 500L, UUID.randomUUID().toString());
        var first = ingestion.ingest(packet, "bridge-1", 0, "internet");
        assertEquals("SETTLED", first.outcome());

        // Wait past packet's expiresAt
        Thread.sleep(600);
        var lateDup = ingestion.ingest(packet, "bridge-2", 3, "ble");
        assertEquals("SETTLED", lateDup.outcome());
        assertTrue(lateDup.duplicate());
        assertEquals(first.transactionId(), lateDup.transactionId());
        assertEquals(first.receipt().receiptSignature(), lateDup.receipt().receiptSignature());
    }
}
