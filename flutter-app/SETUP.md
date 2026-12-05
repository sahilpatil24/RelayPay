# Development setup

This folder contains the Flutter client. The Spring Boot backend lives in
`../upi-mesh-backend`.

## Requirements

- Flutter stable with Dart 3.3 or newer
- JDK 21
- Maven 3.9 or newer

## Start the backend

From the repository root:

```bash
cd upi-mesh-backend
mvn spring-boot:run
```

The API listens on port `8081`. The demo database is in memory and seeds
`alice@demo`, `bob@demo`, `carol@demo`, `dave@demo`, and `eve@demo` with the
password `demo1234` on each startup.

## Run the client

In another terminal:

```bash
cd flutter-app
flutter pub get
flutter analyze
flutter test
flutter run
```

The Android emulator default is `http://10.0.2.2:8081`. For a physical phone,
set the backend to the development computer's LAN address:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:8081
```

Replace the example address with the computer's actual LAN IP. The phone and
computer must be on the same network. The Android manifest permits cleartext
HTTP for this local demo; use HTTPS and a production key-management setup
before exposing the service beyond a trusted development network.

## Verify client/backend encryption compatibility

With the backend running and its seeded accounts available, run:

```bash
cd flutter-app
dart run tool/crypto_interop_smoke.dart
```

An optional first argument overrides the backend URL. The check fetches the
backend's RSA public key, encrypts a one-paisa payment in Dart, and submits it
to `/api/bridge/ingest`; it succeeds only when Spring Boot decrypts and settles
the packet. This adds one demo transaction to the in-memory database.

## BLE notes

The client uses `universal_ble` for both sender (central) and receiver
(peripheral) roles. A transfer requires a negotiated BLE MTU of at least 188
bytes for the current 180-byte chunk payload and frame header. The sender now
reports an actionable error if the connected device cannot negotiate that
size. The protocol tests validate frame sizing; real-device BLE behavior still
needs physical Android/iOS devices to verify.

The project is a development proof of concept. The backend README lists known
security limitations, including the absence of sender signatures and enforced
bridge authentication.
