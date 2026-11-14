# Mesh-UPI --- Flutter Client

A Flutter Android application for the **Mesh-UPI** project: a payment
client designed to prepare encrypted payment packets and deliver them
either directly to the backend when internet is available or through
nearby devices over Bluetooth when the sender is offline.

> **Scope:** This README documents the Flutter/mobile application only.
> The Spring Boot backend is a separate component and is intentionally
> not documented here.

------------------------------------------------------------------------

## Overview

Mesh-UPI is built around a simple idea: a payment does not have to stop
merely because the sender temporarily has no internet connection.

``` text
                 Flutter App
                     |
              Compose payment
                     |
              Encrypt packet
                     |
             Internet available?
                /          \
              YES           NO
               |             |
               v             v
          Backend API    Bluetooth BLE
                             |
                             v
                       Nearby device
                             |
                       Store packet
                             |
                  Eventually reaches a
                  device with internet
                             |
                             v
                         Backend
                             |
                         Settlement
```

An offline payment is **deferred**, not locally settled. The phone
creates an encrypted payment packet, stores it, and attempts to pass it
through the mesh. Settlement occurs when a device holding the packet can
reach the backend.

------------------------------------------------------------------------

## Features

-   User authentication and registration UI
-   Dashboard and recipient selection
-   Payment composition with amount and optional remarks
-   Direct backend payment when internet is available
-   Local encrypted packet creation for offline operation
-   Local packet persistence and retry handling
-   Bluetooth Low Energy (BLE) sender/receiver transport
-   BLE packet framing and reassembly
-   ACK/NACK delivery confirmation
-   SHA-256 transfer-integrity checking
-   RSA-OAEP + AES-256-GCM hybrid encryption
-   Payment history and packet status tracking
-   Animated Bluetooth scanning/receiving feedback

------------------------------------------------------------------------

## Payment flow

### Online

When the sender has internet access:

1.  The user selects a recipient.
2.  The user enters the amount and optional remarks.
3.  The app prepares a `PaymentInstruction`.
4.  The payment payload is encrypted.
5.  A `MeshPacket` is created.
6.  The packet is uploaded directly to the backend.
7.  The backend performs settlement.
8.  The resulting status is stored locally.

This is the currently verified end-to-end path: an internet-connected
phone can contact the backend and the resulting account balances are
updated.

### Offline

When the sender has no internet access:

1.  The payment is prepared locally.
2.  The payment data is encrypted before it is transferred.
3.  The encrypted packet is stored locally.
4.  The app scans for nearby Mesh-UPI devices.
5.  A discovered peer can receive the packet over BLE.
6.  The receiving phone stores the packet locally.
7.  A device that later has internet access can upload the packet.

Intermediate phones do not need to decrypt the payment.

------------------------------------------------------------------------

## Architecture

``` text
lib/
├── core/
│   ├── constants/
│   ├── network/
│   ├── permissions/
│   ├── theme/
│   └── utils/
│
├── data/
│   ├── ble/
│   │   ├── ble_protocol.dart
│   │   └── ble_transport_impl.dart
│   ├── crypto/
│   │   └── hybrid_crypto_service.dart
│   ├── datasources/
│   │   ├── local/
│   │   └── remote/
│   ├── local/
│   └── repositories/
│
├── domain/
│   ├── entities/
│   └── repositories/
│
├── presentation/
│   ├── providers/
│   ├── screens/
│   │   ├── auth/
│   │   ├── dashboard/
│   │   ├── history/
│   │   ├── payment/
│   │   └── users/
│   └── widgets/
│
└── main.dart
```

### Core

Shared application configuration, networking, permissions, theme, and
utility classes.

### Data

Concrete implementations for BLE, cryptography, local storage, remote
APIs, and repositories.

### Domain

Application entities and repository contracts.

### Presentation

Flutter screens, Riverpod state management, and reusable UI widgets.

------------------------------------------------------------------------

## Cryptography

The app uses hybrid encryption rather than trying to encrypt the entire
payment directly with RSA.

``` text
Payment JSON
     |
     v
AES-256-GCM
     |
     +----> ciphertext + authentication tag
     |
AES key
     |
     v
RSA-OAEP using server public key
     |
     v
wrapped AES key
```

The resulting `MeshPacket.ciphertext` wire format is:

``` text
[ RSA-OAEP wrapped AES key ]
[ 12-byte AES-GCM IV       ]
[ AES-GCM ciphertext       ]
[ 16-byte GCM authentication tag ]
```

The current implementation uses:

-   RSA-2048
-   RSA-OAEP
-   AES-256-GCM
-   SHA-256 for BLE transfer-integrity checking

The server public key is obtained while online and cached in memory.
Offline packet creation therefore requires the device to have obtained
the public key beforehand.

------------------------------------------------------------------------

## Bluetooth transport

The app implements both BLE roles.

### Central / Sender

``` text
Scan
  ↓
Discover nearby Mesh-UPI device
  ↓
Connect
  ↓
Discover GATT service
  ↓
Write packet frames
  ↓
Wait for ACK
```

### Peripheral / Receiver

``` text
Advertise Mesh-UPI service
  ↓
Accept connection
  ↓
Receive packet frames
  ↓
Reassemble
  ↓
Validate transfer
  ↓
ACK / NACK
  ↓
Store packet
```

The current implementation uses `universal_ble` for both Central and
Peripheral functionality.

### Why packet framing is required

BLE characteristic writes have limited payload sizes. A complete
encrypted packet may therefore need to be divided into multiple frames.

``` text
MeshPacket
    |
    +--> Frame 1
    +--> Frame 2
    +--> Frame 3
    +--> ...
    |
    v
Receiver reassembly
    |
    v
Integrity validation
    |
    +--> valid   -> ACK
    |
    +--> invalid -> NACK
```

------------------------------------------------------------------------

## Local packet storage

Packets are persisted locally so temporary loss of internet connectivity
does not immediately destroy the payment attempt.

A packet tracks information including:

-   `packetId`
-   `ttl`
-   `createdAt`
-   `ciphertext`
-   `status`
-   `localCreatedAt`
-   `uploadAttempts`
-   `lastError`

The repository manages pending/received packets, uploads, retries, and
status transitions.

A previous packet failure should not permanently display an old error
after the packet later succeeds; the current implementation explicitly
clears stale error state on successful outcomes.

------------------------------------------------------------------------

## UI

The Flutter client contains screens for:

-   Login
-   Registration
-   Dashboard
-   Users / recipient selection
-   Send payment
-   Receive payment
-   History

### Bluetooth scanning animation

The sender displays a pulsing Bluetooth icon while searching for peers.

The receiver displays a similar animated Bluetooth indicator while
waiting for incoming packets.

The animation is implemented as a reusable:

``` text
lib/presentation/widgets/pulsing_icon.dart
```

widget.

------------------------------------------------------------------------

## Running the app

### Prerequisites

Install:

-   Flutter SDK
-   Android Studio
-   Android SDK
-   Android SDK Platform Tools
-   Android SDK Command-line Tools
-   JDK 21 for the current Android/Gradle setup
-   A physical Android device for BLE testing

Check the environment:

``` powershell
flutter doctor
java -version
```

The development environment used for the current project includes:

``` text
Flutter 3.47.1
Dart 3.13.1
```

### Install dependencies

From the Flutter project directory:

``` powershell
flutter pub get
```

### Find connected devices

``` powershell
flutter devices
```

### Run the application

``` powershell
flutter run
```

Or specify a device:

``` powershell
flutter run -d <device-id>
```

------------------------------------------------------------------------

## Android BLE permissions

BLE functionality requires the appropriate Android Bluetooth
permissions.

The project has a dedicated permission layer:

``` text
lib/core/permissions/permission_service.dart
```

For real phone-to-phone testing:

1.  Enable Bluetooth on both phones.
2.  Grant the permissions requested by the app.
3.  Keep the receiver screen open.
4.  Start payment on the sender.
5.  Allow the sender to scan.
6.  Keep the devices reasonably close together.
7.  Test with compatible versions of the application on both phones.

Android BLE behavior can vary between manufacturers and Android
versions, so real-device testing is important.

------------------------------------------------------------------------

## Testing the system

### Test 1 --- Online payment

1.  Start the backend separately.
2.  Connect the phone to the internet.
3.  Open the Flutter application.
4.  Select a recipient.
5.  Enter an amount.
6.  Send the payment.
7.  Verify the backend account balance.

### Test 2 --- Offline packet creation

1.  Start with internet access so the server public key can be obtained.
2.  Disable internet access.
3.  Compose a payment.
4.  Verify that the application can create/store the encrypted packet
    locally.

### Test 3 --- BLE transfer

Use two physical Android phones.

**Phone A --- Sender**

``` text
Send payment
    ↓
Bluetooth scan
    ↓
Select nearby device
    ↓
Connect
    ↓
Send frames
    ↓
Receive ACK
```

**Phone B --- Receiver**

``` text
Receiving screen
    ↓
Start BLE peripheral
    ↓
Wait for sender
    ↓
Receive frames
    ↓
Reassemble
    ↓
Validate
    ↓
Store packet
```

### Test 4 --- Deferred upload

After a packet has been received by another device:

1.  Give the receiving device internet access.
2.  Allow its pending packet upload path to run.
3.  Verify that the backend receives the packet.
4.  Verify the resulting settlement/account state.

------------------------------------------------------------------------

## Current development status

### Verified

-   Flutter Android application runs.
-   Payment UI is implemented.
-   Online connectivity path works.
-   An internet-connected phone can reach the backend.
-   Backend account balances reflect successful online payments.
-   Encrypted packet creation is implemented.
-   Local packet persistence is implemented.
-   Upload/retry state is implemented.
-   BLE Central and Peripheral architecture is implemented.
-   BLE framing/reassembly and ACK/NACK handling are implemented.
-   Transfer integrity checking is implemented.
-   Bluetooth scanning/receiving UI has animated feedback.
-   Stale packet error state can be cleared after a successful retry.

### Main area still being validated

**Real phone-to-phone BLE discovery and transfer remains the main
hardware-integration area.**

The application contains the BLE scanning, connection, advertising,
GATT, framing, and receiving logic, but reliable discovery/connection
must be validated on the actual Android devices used for the
demonstration.

BLE behavior can be affected by:

-   Android version
-   device manufacturer
-   Bluetooth implementation
-   runtime permissions
-   Bluetooth state
-   foreground/background restrictions

Therefore, implemented BLE code should not be interpreted as a guarantee
that every Android device will discover every other device reliably.

------------------------------------------------------------------------

## Known limitations

### Offline does not mean immediately settled

A successful BLE transfer means the encrypted packet reached another
device.

It does **not** mean the bank has already settled the payment.

The packet still needs to reach a device with internet access.

### The mesh requires forwarding

Bluetooth itself does not magically create a multi-hop payment network.

The application must explicitly receive, store, and forward packets
between devices.

The intended concept is:

``` text
Sender
  ↓
Nearby device
  ↓
Another nearby device
  ↓
Internet-connected bridge
  ↓
Backend
```

### Public key prerequisite

A device needs the server public key before it can create an offline
encrypted payment packet.

### Real banking security is more complex

This is a project/demo implementation, not a production banking
application.

A production offline payment system would additionally need robust
solutions for:

-   offline balance verification
-   double spending
-   trusted hardware
-   device compromise
-   key management
-   participant authentication
-   replay protection
-   distributed idempotency
-   regulatory requirements
-   recovery and dispute handling

------------------------------------------------------------------------

## Dependencies

The application uses packages for functionality including:

-   **Flutter Riverpod** --- state management
-   **Dio** --- HTTP networking
-   **Hive** --- local persistence
-   **Universal BLE** --- Bluetooth Central/Peripheral transport
-   **PointyCastle** --- RSA and SHA-256 operations
-   **cryptography** --- AES-GCM
-   **permission_handler** --- runtime permissions
-   **UUID utilities** --- identifiers

Exact versions are defined in `pubspec.yaml`.

Check dependency status with:

``` powershell
flutter pub outdated
```

Do not blindly upgrade every dependency because newer versions may be
incompatible with the project's current constraints.

------------------------------------------------------------------------

## Design principle

The application keeps the payment data, encryption, storage, and
transport concerns separate:

``` text
PaymentInstruction
       ↓
HybridCryptoService
       ↓
Encrypted MeshPacket
       ↓
PacketRepository
       ↓
   ┌───┴────┐
   ↓        ↓
 HTTP      BLE
   ↓        ↓
Backend   Nearby device
```

This means the encrypted `MeshPacket` can travel through different
transports without intermediate devices needing access to the plaintext
payment.

------------------------------------------------------------------------

## Project goal

The Flutter application demonstrates the mobile side of a deferred,
mesh-routed payment concept:

``` text
No internet
    ↓
Create encrypted payment packet
    ↓
Store locally
    ↓
Bluetooth transfer
    ↓
Nearby device
    ↓
Bluetooth transfer
    ↓
Internet-connected device
    ↓
Backend
    ↓
Settlement
```

The application is therefore focused on the parts that happen on the
phone: **user interaction, encryption, local persistence, connectivity
decisions, Bluetooth transport, packet delivery, and eventual upload.**
