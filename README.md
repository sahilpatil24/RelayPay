# Relay Pay — Offline-Resilient Payment Mesh

> **Simulated Money Notice:** Relay Pay is a **simulated** payment network built for offline delivery, cryptography, and mesh-relay testing. No real bank accounts, UPI rails, or real money are involved.

---

## Architecture

Relay Pay combines a **Flutter Android app** (`flutter-app`, Riverpod + native Kotlin foreground service) and a **Spring Boot backend** (`upi-mesh-backend`, port `8081`, file-backed H2).

### 3-Tier Delivery & Fallback
1. **Internet (`POST /api/bridge/ingest`)**: Direct upload when online.
2. **Cellular Only (`SmsManager.sendMultipartTextMessage`)**: Encodes `OFFLINE_WALLET` packets using `:`-delimited `RP1:...` multipart SMS to an in-app **Gateway Mode** phone, which uploads to `/api/bridge/ingest` and replies with `RPR1:...` signed receipts. **BLE relay stays active until a signed receipt arrives, even after SMS shows as sent.**
3. **No Signal (`RelayForegroundService`)**: Native Kotlin `connectedDevice|dataSync` foreground service runs `SCAN_MODE_BALANCED` BLE scanning, GATT server, and advertising, relaying immutable `OFFLINE_WALLET` packets (`hopCount + 1`, capped at `5`) to every Relay Pay device in range.

`ONLINE_BALANCE` packets use **internet only**. SMS and BLE accept **only** `OFFLINE_WALLET` packets.

### Packet & Cryptography
- **Hybrid Encryption**: `RSA/ECB/OAEPWithSHA-256AndMGF1Padding` + `AES-256-GCM` (`256B RSA-wrapped key | 12B IV | ciphertext+tag`).
- **Keystore Signing**: Android Keystore ECDSA `P-256` (`SHA256withECDSA`) signs `RP1|{version}|{txId}|{keyId}|{fundingSource}|{createdAt}|{expiresAt}|{maxHops}|{packetHash}`.
- **Zero Cleartext**: Outer `MeshPacket`, BLE frames, SMS payloads, and `SignedReceipt`s contain **no** UPI IDs, names, or amounts.
- **Mutable `hopCount`**: Unsigned transport metadata enforced only by relays (`<= 5`), never rejected by the bank.
- **Anti-Poisoning Idempotency**: Signature and key-ownership checks run *before* storing anything; stored results are looked up by `txId` *before* expiry checks so late duplicates return the original `SignedReceipt`.
- **Server Key Persistence & Pinning**: `ServerKeyHolder` persists the RSA-2048 keypair in `./server-keypair.dat`; the app pins the SPKI SHA-256 fingerprint.
- **Offline Wallet**: Default `₹500` cap, `1 hour` expiry, `5 min` clock-skew margin. Overspending is blocked locally and server-side; unspent funds release only after `offlineLockExpiresAt + clockSkewMargin`.
- **Face-to-Face Handover**: Payer attaches a separate ECDSA-signed `FaceToFaceClaim` (`RPCLAIM1|...`) + server-issued `SignedKeyCert`. Receiver sees **"Payer says ₹X"**, expiry countdown, and **"Payment promised"** (never **"Paid"** until bank receipt arrives).

---

## Setup

### 1. Spring Boot Backend (`upi-mesh-backend`)
```bash
cd upi-mesh-backend
mvn spring-boot:run
```
- Runs on `http://0.0.0.0:8081` with file-backed H2 (`./data/upimesh`) and persistent RSA keys (`./server-keypair.dat`).
- Demo accounts seeded on first start: `alice@demo` .. `eve@demo` (password: `demo1234`).

### 2. Flutter Android App (`flutter-app`)
```bash
cd flutter-app
flutter pub get
flutter build apk --debug
```
- Configure the backend URL in **Settings** (use `http://10.0.2.2:8081` for Android emulator or your LAN IP for physical phones).
- On Android 13+, grant **Bluetooth**, **SMS**, **Notifications**, and **Unrestricted Battery** in the in-app **Permissions** screen (enable *Allow restricted settings* in App Info if SMS is blocked for sideloaded APKs).

---

## Threat Model & Known Limits
- **Replay / Forgery**: Mitigated by `txId` DB uniqueness, ECDSA P-256 Keystore signatures, `DeviceKey.upiId == instruction.sender` ownership check, and anti-poisoning ordering.
- **Double Spend Offline**: Mitigated by locking capped funds (`₹500`) online with an expiry (`1h`) + clock-skew margin (`5m`) before release; `packet.expiresAt <= lock.expiresAt`.
- **Known Limits**:
  - Real-device BLE radio discovery, `BOOT_COMPLETED` FGS behavior on specific OEMs, and carrier multipart SMS delivery require physical Android devices with SIMs.
  - `TokenService` uses in-memory bearer tokens (restart requires re-login); production would use signed JWTs.

---

## Demo Script
1. **Online Setup**: Log in as `alice@demo` on Phone A and `bob@demo` on Phone B. Tap **Prepare Offline Keys** on both, then lock `₹200` in **Wallet** on Phone A.
2. **Tier 1 (Internet)**: Send `₹50` from `alice@demo` to `bob@demo` using **Online Only** -> verify immediate **Settled** receipt.
3. **Tier 2 (SMS Fallback)**: Enable **Gateway Mode** on a 3rd phone (Phone C) and set Phone C's number in Phone A's **Settings**. Turn off Wi-Fi/mobile data on Phone A (keep cellular on) and send `₹50` via **Offline Wallet** -> watch **Internet → SMS → Mesh** tracker send `RP1:...` SMS and keep BLE active until Phone C uploads and replies with `RPR1:...`.
4. **Tier 3 (BLE Mesh)**: Put Phone A & Phone B in Airplane Mode with Bluetooth ON. Send `₹50` from Phone A -> watch **Mesh Radar** & `RelayForegroundService` relay the packet to Phone B; turn internet back on Phone B to auto-upload and settle.
5. **Face-to-Face**: Tap **Show Face-to-Face Promise QR** on Phone A and scan on Phone B -> Phone B verifies the server cert & claim signature and displays **"Payer says ₹50.00 • Payment promised"**.
