package com.demo.upimesh.controller;

import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.service.BridgeIngestionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * The two endpoints the Flutter client's BridgeRemoteDataSource calls:
 *   GET  /api/server-key    — fetch + cache the bank's RSA public key
 *   POST /api/bridge/ingest — the production ingestion endpoint
 *
 * Note (same gap flagged from the very start of this project): there's no
 * authentication on /api/bridge/ingest yet. Anyone who can reach this
 * server can POST directly to it. Production would need mutual TLS or
 * signed bridge-node certificates here — see README "Known gaps".
 */
@RestController
@RequestMapping("/api")
public class BridgeController {

    @Autowired private ServerKeyHolder serverKey;
    @Autowired private BridgeIngestionService ingestion;

    @GetMapping("/server-key")
    public Map<String, String> getServerKey() {
        return Map.of("publicKey", serverKey.getPublicKeyBase64());
    }

    @PostMapping("/bridge/ingest")
    public BridgeIngestionService.IngestResult ingest(
            @RequestBody MeshPacket packet,
            @RequestHeader(value = "X-Bridge-Node-Id", defaultValue = "unknown") String bridgeNodeId,
            @RequestHeader(value = "X-Hop-Count", defaultValue = "0") int hopCount
    ) {
        return ingestion.ingest(packet, bridgeNodeId, hopCount);
    }
}
