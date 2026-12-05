# RelayPay

RelayPay is a Flutter and Spring Boot proof of concept for payments that can
be prepared offline, relayed over Bluetooth LE, and settled by the backend when
a device regains internet access.

## Repository layout

- [`flutter-app`](flutter-app/README.md) — Android/iOS client, local packet
  storage, hybrid encryption, BLE transport, and account screens.
- [`upi-mesh-backend`](upi-mesh-backend/README.md) — Spring Boot API, RSA key
  management, packet decryption, idempotency, and settlement.
- [`context.txt`](context.txt) — detailed architecture and historical bug notes
  from the source project.

## Quick start

1. Start the backend from `upi-mesh-backend` with `mvn spring-boot:run`.
2. Start the client from `flutter-app` with `flutter pub get` and `flutter run`.
3. Use `http://10.0.2.2:8081` on the Android emulator, or configure the
   computer's LAN address for a physical phone.

See [Flutter setup](flutter-app/SETUP.md) for testing, BLE requirements, and a
Dart-to-Spring encryption interoperability check.

## Development checks

- Backend: `cd upi-mesh-backend && mvn test`
- Flutter: `cd flutter-app && flutter analyze && flutter test`
- Crypto interoperability: start the backend, then run
  `cd flutter-app && dart run tool/crypto_interop_smoke.dart`

This project is a demo, not a production payment system. The backend README
documents security and persistence limitations that still need design work.
