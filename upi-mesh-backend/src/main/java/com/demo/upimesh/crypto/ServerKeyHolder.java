package com.demo.upimesh.crypto;

import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.*;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.PublicKey;
import java.util.Base64;

/**
 * Holds the server's RSA keypair.
 *
 * In real production this would live in an HSM (Hardware Security Module) or
 * at least a KMS like AWS KMS / HashiCorp Vault. NEVER in the JAR or source.
 *
 * IMPROVEMENT over the original demo: that version regenerated a fresh
 * keypair on every restart, which silently invalidated any packet still
 * "in the mesh" at that moment — a packet encrypted against public key A
 * can never be decrypted once the server is now holding private key B. This
 * version persists the keypair to a local file (Java-serialized, see
 * upi.mesh.key-store-path in application.properties) and reuses it across
 * restarts, so packets survive a backend restart. Still not remotely
 * production-grade (a real KMS/HSM would sign with hardware-protected keys
 * and support proper rotation), but it removes the single most disruptive
 * gap for local development and demoing.
 */
@Component
public class ServerKeyHolder {

    private static final Logger log = LoggerFactory.getLogger(ServerKeyHolder.class);

    @Value("${upi.mesh.key-store-path:./server-keypair.dat}")
    private String keyStorePath;

    private KeyPair keyPair;

    @PostConstruct
    public void init() throws Exception {
        File file = new File(keyStorePath);

        if (file.exists()) {
            try {
                this.keyPair = loadFromDisk(file);
                log.info("Loaded existing server RSA keypair from {} (persists across restarts).", keyStorePath);
            } catch (Exception e) {
                log.warn("Could not load existing keypair from {} ({}) — generating a new one.",
                        keyStorePath, e.getMessage());
                this.keyPair = generateAndSave(file);
            }
        } else {
            this.keyPair = generateAndSave(file);
            log.info("No existing keypair found — generated a new one and saved it to {}.", keyStorePath);
        }

        log.info("Server RSA keypair ready (2048-bit). Public key fingerprint: {}",
                getPublicKeyBase64().substring(0, 32) + "...");
    }

    private KeyPair generateAndSave(File file) throws Exception {
        KeyPairGenerator gen = KeyPairGenerator.getInstance("RSA");
        gen.initialize(2048);
        KeyPair generated = gen.generateKeyPair();
        saveToDisk(generated, file);
        return generated;
    }

    private void saveToDisk(KeyPair pair, File file) throws IOException {
        try (ObjectOutputStream out = new ObjectOutputStream(new FileOutputStream(file))) {
            out.writeObject(pair);
        }
    }

    private KeyPair loadFromDisk(File file) throws IOException, ClassNotFoundException {
        try (ObjectInputStream in = new ObjectInputStream(new FileInputStream(file))) {
            return (KeyPair) in.readObject();
        }
    }

    public PublicKey getPublicKey() {
        return keyPair.getPublic();
    }

    public PrivateKey getPrivateKey() {
        return keyPair.getPrivate();
    }

    public String getPublicKeyBase64() {
        return Base64.getEncoder().encodeToString(keyPair.getPublic().getEncoded());
    }
}
