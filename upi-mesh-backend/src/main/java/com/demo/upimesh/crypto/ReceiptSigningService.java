package com.demo.upimesh.crypto;

import com.demo.upimesh.dto.SignedReceipt;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.Signature;
import java.time.Instant;
import java.util.Base64;

@Service
public class ReceiptSigningService {

    @Autowired private ServerKeyHolder serverKey;

    public String canonicalReceiptPayload(int version, String txId, String packetHash,
                                          String status, String reasonCode, long settledAt) {
        return "RPR1|" + version + "|" + txId + "|" + packetHash + "|"
                + status + "|" + (reasonCode == null ? "" : reasonCode) + "|" + settledAt;
    }

    public SignedReceipt signReceipt(String txId, String packetHash, String status,
                                     String reasonCode, Instant settledAt) throws Exception {
        long settledAtMillis = settledAt.toEpochMilli();
        String canonical = canonicalReceiptPayload(1, txId, packetHash, status, reasonCode, settledAtMillis);
        Signature sig = Signature.getInstance("SHA256withRSA");
        sig.initSign(serverKey.getPrivateKey());
        sig.update(canonical.getBytes(StandardCharsets.UTF_8));
        String signatureBase64 = Base64.getEncoder().encodeToString(sig.sign());
        return new SignedReceipt(1, txId, packetHash, status, reasonCode, settledAtMillis, signatureBase64);
    }
}
