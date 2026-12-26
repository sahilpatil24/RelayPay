package com.demo.upimesh.service;

import org.springframework.stereotype.Service;

import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Per-txId in-flight coordinator so concurrent submissions of the same txId
 * wait for the first thread's result instead of racing on settlement.
 *
 * Anti-poisoning guarantee: nothing is persisted in the DB if signature or
 * key-ownership checks fail, and the in-flight future is removed in finally.
 */
@Service
public class IdempotencyService {

    private final ConcurrentHashMap<String, CompletableFuture<BridgeIngestionService.IngestResult>> inFlight =
            new ConcurrentHashMap<>();

    public record Slot(boolean isLeader, CompletableFuture<BridgeIngestionService.IngestResult> future) {}

    public Slot acquireSlot(String txId) {
        CompletableFuture<BridgeIngestionService.IngestResult> created = new CompletableFuture<>();
        CompletableFuture<BridgeIngestionService.IngestResult> existing = inFlight.putIfAbsent(txId, created);
        if (existing == null) {
            return new Slot(true, created);
        }
        return new Slot(false, existing);
    }

    public void releaseSlot(String txId, CompletableFuture<BridgeIngestionService.IngestResult> future,
                            BridgeIngestionService.IngestResult result) {
        inFlight.remove(txId, future);
        future.complete(result);
    }
}
