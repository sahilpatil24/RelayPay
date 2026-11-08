package com.demo.upimesh.service;

import com.demo.upimesh.model.Account;
import com.demo.upimesh.repository.AccountRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;

/**
 * Seeds 5 demo accounts on every startup (H2 is in-memory, so this always
 * starts fresh). These are the SAME upiId/password pair as the Flutter
 * app's DummyUsers fallback (alice@demo … eve@demo, shared password
 * "demo1234") — now that the real backend supports them, the Flutter app's
 * local dummy-account fallback becomes redundant for these five, though it
 * still helps the app run with zero backend at all for quick UI testing.
 */
@Component
public class DemoService implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(DemoService.class);
    private static final String SHARED_PASSWORD = "demo1234";

    @Autowired private AccountRepository accounts;
    @Autowired private PasswordEncoder passwordEncoder;

    @Override
    public void run(String... args) {
        if (accounts.count() > 0) {
            return;
        }

        String hash = passwordEncoder.encode(SHARED_PASSWORD);

        seed("Alice", "alice@demo.com", "9000000001", "alice@demo", hash, "5000.00");
        seed("Bob", "bob@demo.com", "9000000002", "bob@demo", hash, "1000.00");
        seed("Carol", "carol@demo.com", "9000000003", "carol@demo", hash, "2500.00");
        seed("Dave", "dave@demo.com", "9000000004", "dave@demo", hash, "500.00");
        seed("Eve", "eve@demo.com", "9000000005", "eve@demo", hash, "1500.00");

        log.info("Seeded 5 demo accounts (alice@demo … eve@demo, password: {})", SHARED_PASSWORD);
    }

    private void seed(String name, String email, String mobile, String upiId, String passwordHash, String balance) {
        accounts.save(new Account(upiId, name, email, mobile, passwordHash, new BigDecimal(balance)));
    }
}
