package com.demo.upimesh.crypto;

import com.demo.upimesh.dto.SignedKeyCert;
import com.demo.upimesh.model.DeviceKey;
import com.demo.upimesh.model.MeshPacket;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.MessageDigest;
import java.security.PublicKey;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;

@Service
public class SignatureVerificationService {

    @Autowired private ServerKeyHolder serverKey;

    public String deriveKeyId(String publicKeyBase64) throws Exception {
        byte[] der = Base64.getDecoder().decode(publicKeyBase64);
        byte[] hash = MessageDigest.getInstance("SHA-256").digest(der);
        StringBuilder hex = new StringBuilder("k_");
        for (int i = 0; i < 8; i++) {
            hex.append(String.format("%02x", hash[i]));
        }
        return hex.toString();
    }

    public PublicKey parseEcPublicKey(String publicKeyBase64) throws Exception {
        byte[] der = Base64.getDecoder().decode(publicKeyBase64);
        KeyFactory kf = KeyFactory.getInstance("EC");
        return kf.generatePublic(new X509EncodedKeySpec(der));
    }

    public String canonicalPacketPayload(MeshPacket packet, String packetHash) {
        return "RP1|"
                + packet.getVersion() + "|"
                + packet.getTxId() + "|"
                + packet.getKeyId() + "|"
                + packet.getFundingSource().name() + "|"
                + packet.getCreatedAt() + "|"
                + packet.getExpiresAt() + "|"
                + packet.getMaxHops() + "|"
                + packetHash;
    }

    public boolean verifyPacketSignature(MeshPacket packet, String packetHash, DeviceKey deviceKey) {
        if (packet.getSignature() == null || packet.getSignature().isBlank()) {
            return false;
        }
        if (Instant.now().isAfter(deviceKey.getExpiresAt())) {
            return false;
        }
        try {
            PublicKey pub = parseEcPublicKey(deviceKey.getPublicKeyBase64());
            Signature sig = Signature.getInstance("SHA256withECDSA");
            sig.initVerify(pub);
            sig.update(canonicalPacketPayload(packet, packetHash).getBytes(StandardCharsets.UTF_8));
            byte[] sigBytes = Base64.getDecoder().decode(packet.getSignature());
            return sig.verify(sigBytes);
        } catch (Exception e) {
            return false;
        }
    }

    public SignedKeyCert issueKeyCert(String keyId, String publicKeyBase64) throws Exception {
        Instant issuedAt = Instant.now();
        Instant expiresAt = issuedAt.plus(365, ChronoUnit.DAYS);
        String canonical = "RPCERT1|" + keyId + "|" + publicKeyBase64 + "|"
                + issuedAt.toEpochMilli() + "|" + expiresAt.toEpochMilli();
        Signature sig = Signature.getInstance("SHA256withRSA");
        sig.initSign(serverKey.getPrivateKey());
        sig.update(canonical.getBytes(StandardCharsets.UTF_8));
        String certSig = Base64.getEncoder().encodeToString(sig.sign());
        return new SignedKeyCert(keyId, publicKeyBase64, issuedAt.toEpochMilli(), expiresAt.toEpochMilli(), certSig);
    }
}
