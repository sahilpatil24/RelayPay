package com.demo.upimesh.controller;

import com.demo.upimesh.crypto.ServerKeyHolder;
import com.demo.upimesh.model.MeshPacket;
import com.demo.upimesh.service.BridgeIngestionService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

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
            @RequestHeader(value = "X-Hop-Count", defaultValue = "0") int hopCount,
            @RequestHeader(value = "X-Delivery-Route", defaultValue = "internet") String route
    ) {
        return ingestion.ingest(packet, bridgeNodeId, hopCount, route);
    }
}
