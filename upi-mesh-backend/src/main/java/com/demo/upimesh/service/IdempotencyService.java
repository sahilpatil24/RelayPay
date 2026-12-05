package com.demo.upimesh.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Exactly-once delivery guard. The core operation is a single atomic
 * ConcurrentHashMap.putIfAbsent — under truly simultaneous requests (see
 * IdempotencyConcurrencyTest), exactly one caller gets back "you claimed
 * it first" (null previous value), and every other caller is told it's a
 * duplicate, BEFORE any decryption or database work happens.
 *
 * Known limitation (same one flagged in the original demo): this is
 * JVM-local memory. It works correctly on a single instance, but if you
 * ever run two backend instances behind a load balancer, each has its own
 * cache and a duplicate could slip through to a different instance. The
 * fix at that point is swapping this for Redis's SET NX EX, which gives
 * the same atomic-claim semantics across every instance. The database's
 * unique constraint on Transaction.packetHash (see that entity) is the
 * defense-in-depth backstop for exactly that scenario.
 */
@Service
public class IdempotencyService {

    private final Map<String, Instant> seen = new ConcurrentHashMap<>();

    @Value("${upi.mesh.packet-max-age-seconds:86400}")
    private long maxAgeSeconds;

    /** Returns true if this is the FIRST time this hash has been seen. */
    public boolean claim(String packetHash) {
        Instant previous = seen.putIfAbsent(packetHash, Instant.now());
        return previous == null;
    }

    /** Allows a transient or rejected settlement to be retried with the same packet. */
    public void release(String packetHash) {
        seen.remove(packetHash);
    }

    public int cacheSize() {
        return seen.size();
    }

    /**
     * Evicts entries older than the freshness window every 10 minutes, so
     * this doesn't grow unbounded forever — once a packet is older than
     * maxAgeSeconds, BridgeIngestionService would reject it as stale anyway,
     * so there's no correctness reason to remember it any longer.
     */
    @Scheduled(fixedRate = 10 * 60 * 1000)
    public void evictStale() {
        Instant cutoff = Instant.now().minusSeconds(maxAgeSeconds);
        seen.entrySet().removeIf(entry -> entry.getValue().isBefore(cutoff));
    }
}
