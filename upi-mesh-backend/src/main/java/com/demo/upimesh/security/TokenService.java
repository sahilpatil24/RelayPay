package com.demo.upimesh.security;

import com.demo.upimesh.exception.InvalidCredentialsException;
import org.springframework.stereotype.Service;

import java.security.SecureRandom;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Deliberately simple opaque-token auth — same pattern as IdempotencyService
 * (a ConcurrentHashMap, atomic where it needs to be). No expiry yet, no
 * refresh flow: good enough for this stage, and the Flutter client already
 * sends `Authorization: Bearer <token>` on every request in anticipation of
 * this being tightened later (see DioClient in the Flutter app). Swapping
 * this for real JWTs or session expiry is a mechanical follow-up, not a
 * redesign — every caller already goes through validate()/issue() here.
 */
@Service
public class TokenService {

    private final SecureRandom rng = new SecureRandom();
    private final Map<String, String> tokenToUpiId = new ConcurrentHashMap<>();

    public String issue(String upiId) {
        byte[] bytes = new byte[32];
        rng.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        tokenToUpiId.put(token, upiId);
        return token;
    }

    public Optional<String> resolve(String token) {
        return Optional.ofNullable(tokenToUpiId.get(token));
    }

    public String requireUpiId(String authorizationHeader) {
        if (authorizationHeader == null || !authorizationHeader.startsWith("Bearer ")) {
            throw new InvalidCredentialsException("Missing or invalid Authorization header.");
        }
        String token = authorizationHeader.substring(7).trim();
        return resolve(token).orElseThrow(() -> new InvalidCredentialsException("Invalid or expired token."));
    }
}
