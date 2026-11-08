# Setup

## Prerequisites

- **JDK 17 or newer** (you already have JDK 21 — confirmed from your earlier
  terminal output, that's plenty).
- **Maven** — you already have it installed and working (`mvn spring-boot:run`
  succeeded earlier in this project), so no wrapper scripts are included here;
  just use your existing `mvn`.

## Run it

```
cd upi-mesh-backend
mvn spring-boot:run
```

It starts on **port 8081** by default (set in `application.properties`, no
need to pass `--server.port` anymore like before). First run compiles
everything, so it'll take a little longer than subsequent restarts.

You'll know it's up when you see:
```
Tomcat started on port 8081 (http) with context path '/'
Started UpiMeshApplication in X.XXX seconds
```

## Run the tests

```
mvn test
```

The one worth actually reading is `IdempotencyConcurrencyTest` — it fires
three threads at the ingestion pipeline with the identical encrypted packet
simultaneously and asserts exactly one settles. `CryptoRoundTripTest` checks
encrypt→decrypt recovers the original data, and that a single flipped byte
in the ciphertext makes decryption fail rather than silently succeed.

## Connecting the Flutter app

1. Find your PC's LAN IP (`ipconfig` on Windows → the Wi-Fi adapter's IPv4
   address, the one with a Default Gateway listed).
2. In the Flutter app: login screen → gear icon → enter
   `http://<your-PC-IP>:8081` → **Test Connection** → **Save**.
3. Log in with any of the 5 demo accounts (see README.md), or register a
   new one — registration now actually works against this real backend.

If Test Connection fails, that's almost certainly your Windows Firewall or
network setup, not this backend — you've already been through that
troubleshooting once this project; same steps apply (confirm the network
profile is Private, confirm a firewall rule allows inbound TCP on 8081,
confirm phone and PC are on the identical Wi-Fi network).

## If you see "Padding error in decryption" again

This backend's crypto (`HybridCryptoService.java`) is byte-for-byte the
same scheme as the Flutter app's `hybrid_crypto_service.dart` as of this
handoff — SHA-256 OAEP, AES-256-GCM, identical wire byte order. If this
error reappears, the two have drifted apart again. Don't guess — open both
files side by side:

- Backend: the `RSA_TRANSFORMATION` constant and the `encrypt()`/`decrypt()`
  byte-packing order in `HybridCryptoService.java`.
- Flutter: `_rsaOaepEncrypt()` and the `combined = [...wrappedKey, ...iv, ...aesCiphertextAndTag]`
  line in `hybrid_crypto_service.dart`.

They should match exactly. If you change one side (e.g. add sender
signatures later), change both together and re-run
`CryptoRoundTripTest` before touching the Flutter side at all — that test
will catch a self-inconsistency in the Java code alone, before you even
involve the phone.

## What's deliberately not included

The original demo repo had a fancy dark-themed dashboard (`dashboard.html`)
with a software-simulated mesh (virtual phones, gossip rounds, a "reset"
button). That's dropped here — the Flutter app is now the real client
exercising real BLE, so a simulated one in the browser doesn't add much,
and cutting it kept this rebuild focused on getting the actual API contract
exactly right. If you want it back for demo purposes later, the original
`MeshSimulatorService`/`DemoService` pattern from the very first backend
you built is the reference to bring back in.

## Known gaps

See the "Known gaps" section in `README.md` — every one of them is listed
there deliberately, not hidden. If an interviewer or reviewer asks about
this project, that section is your honest, ready answer.
