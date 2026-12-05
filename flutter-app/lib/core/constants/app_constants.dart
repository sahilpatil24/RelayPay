class ApiConstants {
  ApiConstants._();

  /// Point this at the Spring Boot backend. Emulator-to-host default for
  /// Android is 10.0.2.2; change per environment (see AppConfig below).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8081',
  );

  static const String register = '/api/auth/register';
  static const String login = '/api/auth/login';
  static const String users = '/api/users';
  static String userByUpiId(String upiId) => '/api/users/$upiId';
  static const String serverKey = '/api/server-key';
  static const String bridgeIngest = '/api/bridge/ingest';
  static const String accounts = '/api/accounts';
  static const String transactions = '/api/transactions';

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 10);
}

class HiveBoxNames {
  HiveBoxNames._();

  static const String session = 'session_box';
  static const String packets = 'packets_box'; // stores serialized MeshPacket + status
  static const String transactions = 'transactions_box';
  static const String serverKeyCache = 'server_key_box';
  static const String settings = 'settings_box';
}

class BleProtocolConstants {
  BleProtocolConstants._();

  // Custom 128-bit UUIDs shared by the central and peripheral BLE roles.
  static const String serviceUuid = '6f1e0001-b5de-4c3c-8a9a-2e6f7a1c9d10';
  static const String transferCharacteristicUuid = '6f1e0002-b5de-4c3c-8a9a-2e6f7a1c9d10';
  static const String ackCharacteristicUuid = '6f1e0003-b5de-4c3c-8a9a-2e6f7a1c9d10';

  /// Chunk size used when an MTU of at least [minimumTransferMtu] is negotiated.
  static const int chunkPayloadSize = 180;
  static const int chunkFrameHeaderSize = 5; // type byte + 4-byte chunk index
  static const int attWriteOverhead = 3;
  static const int minimumTransferMtu = chunkPayloadSize + chunkFrameHeaderSize + attWriteOverhead;

  static const Duration connectionTimeout = Duration(seconds: 15);
  static const Duration transferTimeout = Duration(seconds: 30);
  static const int maxRetries = 3;
}

enum PacketStatus { pending, received, uploaded, completed, failed }
