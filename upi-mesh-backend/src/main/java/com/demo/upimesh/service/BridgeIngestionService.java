package com.demo.upimesh.service;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.SignatureVerificationService;
import com.demo.upimesh.dto.SignedReceipt;
import com.demo.upimesh.model.DeviceKey;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.model.PaymentInstruction;
import com.demo.upimesh.model.Transaction;
import com.demo.upimesh.repository.DeviceKeyRepository;
import com.demo.upimesh.repository.TransactionRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.util.Optional;

@Service
public class BridgeIngestionService {

    private static final Logger log = LoggerFactory.getLogger(BridgeIngestionService.class);

    @Autowired private HybridCryptoService crypto;
    @Autowired private SignatureVerificationService sigVerifier;
    @Autowired private IdempotencyService idempotency;
    @Autowired private SettlementService settlement;
    @Autowired private DeviceKeyRepository deviceKeys;
    @Autowired private TransactionRepository transactions;

    @Value("${upi.mesh.packet-max-age-seconds:3600}")
    private long maxAgeSeconds;

    @Value("${upi.mesh.clock-skew-margin-seconds:300}")
    private long clockSkewMarginSeconds;

    public IngestResult ingest(MeshPacket packet, String bridgeNodeId, int hopCountHeader, String route) {
        try {
            if (packet == null || isBlank(packet.getTxId()) || isBlank(packet.getKeyId())
                    || packet.getFundingSource() == null || isBlank(packet.getCiphertext())) {
                return IngestResult.invalid("?", "malformed_packet");
            }

            String packetHash = crypto.hashCiphertext(packet.getCiphertext());

            // 1. Verify ECDSA signature against registered DeviceKey BEFORE storing anything
            Optional<DeviceKey> keyOpt = deviceKeys.findByKeyIdAndActiveTrue(packet.getKeyId());
            if (keyOpt.isEmpty()) {
                return IngestResult.invalid(packetHash, "unknown_device_key");
            }
            DeviceKey deviceKey = keyOpt.get();
            if (!sigVerifier.verifyPacketSignature(packet, packetHash, deviceKey)) {
                log.warn("Invalid signature for txId={} keyId={}", packet.getTxId(), packet.getKeyId());
                return IngestResult.invalid(packetHash, "invalid_signature");
            }

            // 2. Look up stored result BEFORE checking expiry so late duplicates return the original receipt
            Optional<Transaction> existing = transactions.findByTxId(packet.getTxId());
            if (existing.isPresent()) {
                return toResult(existing.get(), true);
            }

            // 3. Check expiry & max age (note: hopCount is unsigned and NEVER causes bank rejection)
            long now = Instant.now().toEpochMilli();
            if (packet.getExpiresAt() < packet.getCreatedAt()) {
                return IngestResult.invalid(packetHash, "invalid_expiry");
            }
            if ((packet.getExpiresAt() - packet.getCreatedAt()) > maxAgeSeconds * 1000L) {
                return IngestResult.invalid(packetHash, "expiry_exceeds_max_age");
            }
            if (packet.getCreatedAt() > now + clockSkewMarginSeconds * 1000L) {
                return IngestResult.invalid(packetHash, "future_dated");
            }
            if (now > packet.getExpiresAt()) {
                return IngestResult.invalid(packetHash, "packet_expired");
            }

            // 4. Decrypt & verify key ownership + fundingSource match BEFORE storing anything
            PaymentInstruction instruction;
            try {
                instruction = crypto.decrypt(packet.getCiphertext());
            } catch (Exception e) {
                return IngestResult.invalid(packetHash, "decryption_failed");
            }

            if (!deviceKey.getUpiId().equals(instruction.getSender())) {
                log.warn("Key ownership mismatch for txId={}", packet.getTxId());
                return IngestResult.invalid(packetHash, "key_owner_mismatch");
            }
            if (instruction.getFundingSource() != packet.getFundingSource()) {
                return IngestResult.invalid(packetHash, "funding_source_mismatch");
            }

            // 5. Coordinate concurrent requests for the same txId
            IdempotencyService.Slot slot = idempotency.acquireSlot(packet.getTxId());
            if (!slot.isLeader()) {
                return slot.future().get();
            }

            IngestResult result = null;
            try {
                Optional<Transaction> doubleCheck = transactions.findByTxId(packet.getTxId());
                if (doubleCheck.isPresent()) {
                    result = toResult(doubleCheck.get(), true);
                } else {
                    String effectiveRoute = (route == null || route.isBlank()) ? "internet" : route;
                    Transaction tx = settlement.settleOrRecordRejection(
                            packet, instruction, packetHash, bridgeNodeId, effectiveRoute);
                    result = toResult(tx, false);
                }
                return result;
            } finally {
                if (result == null) {
                    result = IngestResult.invalid(packetHash, "internal_error");
                }
                idempotency.releaseSlot(packet.getTxId(), slot.future(), result);
            }
        } catch (Exception e) {
            log.error("Ingestion error for txId={}: {}", packet == null ? "?" : packet.getTxId(), e.getMessage());
            return IngestResult.invalid("?", "internal_error");
        }
    }

    public IngestResult toResult(Transaction tx, boolean duplicate) {
        SignedReceipt receipt = new SignedReceipt(
                1,
                tx.getTxId(),
                tx.getPacketHash(),
                tx.getStatus(),
                tx.getReasonCode(),
                tx.getSettledAt().toEpochMilli(),
                tx.getReceiptSignature()
        );
        return new IngestResult(tx.getStatus(), tx.getPacketHash(), tx.getReasonCode(), tx.getId(), duplicate, receipt);
    }

    private static boolean isBlank(String s) {
        return s == null || s.isBlank();
    }

    public record IngestResult(
            String outcome,
            String packetHash,
            String reason,
            Long transactionId,
            boolean duplicate,
            SignedReceipt receipt
    ) {
        public static IngestResult invalid(String hash, String reason) {
            return new IngestResult("INVALID", hash, reason, null, false, null);
        }
    }
}
