# UPI Offline Mesh — Backend

Spring Boot backend for the Offline UPI Mesh Network project — the "bank"
that the Flutter app talks to, either directly (when online) or via a relay
device carrying an encrypted packet (when offline).

This backend was rebuilt to match the Flutter client's exact contract —
every endpoint, field name, and byte-level detail below is verified against
`upi_mesh_app`'s Dart source, not assumed.

## Architecture

```
config/       CORS, password hashing bean, global exception → JSON error mapping
controller/   REST endpoints — thin, delegate to services
crypto/       HybridCryptoService (RSA-OAEP + AES-GCM), ServerKeyHolder (keypair, persisted to disk)
dto/          Request/response shapes — never expose the Account entity directly (passwordHash!)
exception/    Typed exceptions the GlobalExceptionHandler converts to proper HTTP statuses
model/        JPA entities (Account, Transaction) + wire-format POJOs (MeshPacket, PaymentInstruction)
repository/   Spring Data JPA interfaces
security/     TokenService — simple opaque bearer tokens
service/      Business logic: AuthService, BridgeIngestionService, IdempotencyService, SettlementService, DemoService
```

## Endpoints

| Method | Path | Notes |
|---|---|---|
| POST | `/api/auth/register` | `{name, email, mobile, upiId, password}` → 201, or 409 `UPI_ID_TAKEN`/`EMAIL_TAKEN` |
| POST | `/api/auth/login` | `{upiId, password}` → `{token, upiId, name, email, mobile}`, or 401 |
| GET | `/api/users?search=` | List of users (never includes passwordHash) |
| GET | `/api/users/{upiId}` | Single user, 404 if not found |
| GET | `/api/server-key` | `{"publicKey": "<base64 X.509 DER>"}` |
| POST | `/api/bridge/ingest` | Body: MeshPacket. Headers: `X-Bridge-Node-Id`, `X-Hop-Count`. Returns `{outcome, packetHash, reason, transactionId}` |
| GET | `/api/accounts` | Balances — also used by the Flutter app's "Test Connection" feature as a reachability check |
| GET | `/api/transactions` | Last 50 settled transactions |
| GET | `/h2-console` | Browse the in-memory DB — JDBC URL `jdbc:h2:mem:upimesh`, user `sa`, no password |

## The crypto scheme (verified against the Flutter client)

Hybrid RSA-OAEP + AES-256-GCM, same pattern TLS uses:

```
[ 256 bytes RSA-OAEP-wrapped AES-256 key ]
[ 12 bytes AES-GCM IV ]
[ AES-256-GCM ciphertext + 16-byte tag ]
```

- RSA transform: `RSA/ECB/OAEPWithSHA-256AndMGF1Padding` — SHA-256 for both the hash and MGF1
- AES transform: `AES/GCM/NoPadding`, 256-bit key, 128-bit tag
- Idempotency key: SHA-256 of the ciphertext STRING (not the decoded bytes — see `hashCiphertext`)

If you ever see `"Padding error in decryption"` in the logs, it almost
always means the Flutter side (`hybrid_crypto_service.dart`) and this
backend have drifted apart on OAEP digest or byte order. Check both files
side by side before touching either one blind.

## Demo accounts

Seeded fresh on every startup (H2 is in-memory):

| UPI ID | Password | Starting balance |
|---|---|---|
| alice@demo | demo1234 | ₹5,000 |
| bob@demo | demo1234 | ₹1,000 |
| carol@demo | demo1234 | ₹2,500 |
| dave@demo | demo1234 | ₹500 |
| eve@demo | demo1234 | ₹1,500 |

Same upiId/password as the Flutter app's local `DummyUsers` fallback — now
that the real backend supports them, that fallback becomes redundant for
these five specifically (it's still useful for testing the app's UI with
zero backend running at all).

## Known gaps — honest, not hidden

- **No authentication on `/api/bridge/ingest`.** Anyone who can reach this
  server can POST directly to it. Production needs mutual TLS or signed
  bridge-node certificates.
- **No sender-side digital signature.** The payment instruction is
  encrypted (confidential) but not signed by the sender's own key, so
  there's no cryptographic non-repudiation yet — only that *a* valid
  packet existed, not cryptographic proof of *who* authorized it.
- **Bearer tokens aren't actually enforced.** `TokenService` issues them
  and the Flutter app sends them, but no endpoint currently checks the
  `Authorization` header. Wiring a filter to validate it is the natural
  next step.
- **In-memory idempotency cache.** Correct on a single instance (see
  `IdempotencyConcurrencyTest`), but wouldn't survive a restart or work
  across multiple load-balanced instances without moving to Redis.
- **H2 in-memory DB.** Every restart wipes all accounts/transactions. The
  RSA keypair now persists across restarts (`ServerKeyHolder`), but the
  data doesn't.
