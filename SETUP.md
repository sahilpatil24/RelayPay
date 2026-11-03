
# Setup

This zip contains only the `lib/` Dart source + `pubspec.yaml` — no `android/`,
`ios/`, or other platform folders, because this environment doesn't have the
Flutter SDK installed to generate them. Three steps to get it running:

## 1. Scaffold the platform folders

```bash
cd upi_mesh_app
flutter create . --project-name upi_mesh_app --org com.yourorg
flutter pub get
```

This generates `android/`, `ios/`, etc. around the existing `lib/` — it won't
touch your Dart files.

## 2. Add BLE permissions

### Android — `android/app/src/main/AndroidManifest.xml`

Add inside `<manifest>`, above `<application>`:

```xml
<!-- Android 12+ (API 31+) -->
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" tools:targetApi="s" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<uses-permission android:name="android.permission.BLUETOOTH_ADVERTISE" />

<!-- Pre-Android 12 -->
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />

<uses-permission android:name="android.permission.INTERNET" />

<uses-feature android:name="android.hardware.bluetooth_le" android:required="true" />
```

Add `xmlns:tools="http://schemas.android.com/tools"` to the `<manifest>` tag if
it isn't already there (needed for `tools:targetApi`).

`android/app/build.gradle` — set `minSdkVersion 21` or higher (BLE central
requires this floor regardless of Flutter's own default).

### iOS — `ios/Runner/Info.plist`

Add inside the root `<dict>`:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app uses Bluetooth to transfer encrypted payment packets between nearby phones when there's no internet connection.</string>
<key>NSBluetoothPeripheralUsageDescription</key>
<string>This app uses Bluetooth to receive encrypted payment packets from nearby phones.</string>
<key>UIBackgroundModes</key>
<array>
  <string>bluetooth-central</string>
  <string>bluetooth-peripheral</string>
</array>
```

## 3. Point the app at your backend

The default base URL is `http://10.0.2.2:8080` (Android emulator → host
loopback). Override it at build/run time:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:8080
```

Use your machine's LAN IP (not `localhost`) when testing on a **real** phone,
since `10.0.2.2` only resolves inside the Android emulator.

---

## Known gaps — read before you rely on this

1. **Receiver (peripheral) BLE role is not implemented.** `BleTransportImpl.startReceiving()`
   throws `UnimplementedError` with a sketch of what it needs. `flutter_reactive_ble`
   only does the Central role (scan/connect/write); receiving requires a
   peripheral-capable plugin (`flutter_ble_peripheral` is pinned in pubspec.yaml
   as a starting point) whose exact API I couldn't verify without a live SDK.
   The Central/sender path (`sendPacket`, `scanForPeers`, `connectionStateFor`)
   is implemented against `flutter_reactive_ble` 5.3.1's real API.

2. **OAEP hash algorithm assumption.** `HybridCryptoService` (Dart) uses
   SHA-256 for RSA-OAEP. If your Java `HybridCryptoService`'s `Cipher.getInstance(...)`
   string differs (e.g. plain `"RSA/ECB/OAEPPadding"`, which is SHA-1 by JDK
   default), decryption will fail server-side with a padding exception —
   change `_oaepDigest`-related calls in `hybrid_crypto_service.dart` to match.
   This is the single highest-value thing to verify first: run one end-to-end
   encrypt (Dart) → decrypt (Java) test before building anything else on top.

3. **`/api/auth/register`, `/api/auth/login`, `/api/users`, `/api/users/{upiId}`**
   don't exist on the backend yet — see the contract I gave you in chat. The
   app is built against that contract exactly (field names, response shapes).

4. **No codegen.** Hive models are stored as plain JSON strings in
   `Box<dynamic>` (no `hive_generator`), and Riverpod providers are hand-written
   (no `riverpod_generator`). This was a deliberate choice so the project
   builds with a plain `flutter pub get` — no `build_runner` step required. If
   you later want typed Hive adapters, that's a mechanical refactor.

5. **Not compiled or run.** I don't have a Flutter/Dart SDK in this sandbox,
   so nothing here has been through `flutter analyze` or `flutter run`. I
   reviewed every file for obvious type/import errors, but budget a first pass
   of `flutter analyze` + fixing typos before treating this as working code.
