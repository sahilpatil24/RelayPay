package com.demo.upimesh;

import com.demo.upimesh.crypto.HybridCryptoService;
import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.model.PaymentInstruction;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

import java.math.BigDecimal;
import java.util.Base64;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
class CryptoRoundTripTest {

    @Autowired private HybridCryptoService crypto;
    @Autowired private ServerKeyHolder serverKey;

    @Test
    void encryptThenDecryptRecoversTheOriginalInstruction() throws Exception {
        PaymentInstruction original = new PaymentInstruction();
        original.setSender("alice@demo");
        original.setReceiver("bob@demo");
        original.setAmount(new BigDecimal("123.45"));
        original.setNonce(UUID.randomUUID().toString());
        original.setSignedAt(System.currentTimeMillis());

        String ciphertext = crypto.encrypt(original, serverKey.getPublicKey());
        PaymentInstruction recovered = crypto.decrypt(ciphertext);

        assertEquals(original.getSender(), recovered.getSender());
        assertEquals(original.getReceiver(), recovered.getReceiver());
        assertEquals(0, original.getAmount().compareTo(recovered.getAmount()));
        assertEquals(original.getNonce(), recovered.getNonce());
    }

    @Test
    void tamperedCiphertextFailsToDecrypt() throws Exception {
        PaymentInstruction instruction = new PaymentInstruction();
        instruction.setSender("alice@demo");
        instruction.setReceiver("bob@demo");
        instruction.setAmount(new BigDecimal("10.00"));
        instruction.setNonce(UUID.randomUUID().toString());
        instruction.setSignedAt(System.currentTimeMillis());

        String ciphertext = crypto.encrypt(instruction, serverKey.getPublicKey());

        byte[] bytes = Base64.getDecoder().decode(ciphertext);
        bytes[bytes.length - 1] ^= 0xFF; // flip the last byte — inside the GCM tag
        String tampered = Base64.getEncoder().encodeToString(bytes);

        assertThrows(Exception.class, () -> crypto.decrypt(tampered),
                "A single flipped bit should make the GCM tag check fail, not silently decrypt.");
    }
}
