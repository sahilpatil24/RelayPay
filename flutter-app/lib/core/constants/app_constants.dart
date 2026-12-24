class ApiConstants {
  ApiConstants._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8081',
  );

  static const String pinnedServerKeySha256 = String.fromEnvironment(
    'PINNED_SERVER_KEY_SHA256',
    defaultValue: '',
  );

  static const String register = '/api/auth/register';
  static const String login = '/api/auth/login';
  static const String deviceKey = '/api/auth/device-key';
  static const String users = '/api/users';
  static String userByUpiId(String upiId) => '/api/users/$upiId';
  static const String serverKey = '/api/server-key';
  static const String bridgeIngest = '/api/bridge/ingest';
  static const String accounts = '/api/accounts';
  static const String transactions = '/api/transactions';
  static const String transactionsSync = '/api/transactions/sync';
  static String transactionReceipt(String txId) => '/api/transactions/$txId/receipt';
  static const String offlineWalletStatus = '/api/wallet/offline/status';
  static const String offlineWalletLock = '/api/wallet/offline/lock';
  static const String offlineWalletRelease = '/api/wallet/offline/release';

  static const Duration connectTimeout = Duration(seconds: 8);
  static const Duration receiveTimeout = Duration(seconds: 10);
}

class HiveBoxNames {
  HiveBoxNames._();

  static const String session = 'session_box';
  static const String transactions = 'transactions_box';
  static const String serverKeyCache = 'server_key_box';
  static const String settings = 'settings_box';
}

class RelayDefaults {
  RelayDefaults._();

  static const double offlineWalletCap = 500.0;
  static const int packetMaxAgeSeconds = 3600; // 1 hour
  static const int clockSkewMarginSeconds = 300; // 5 min
  static const int maxHops = 5;
}

class BleProtocolConstants {
  BleProtocolConstants._();

  static const String serviceUuid = '6f1e0001-b5de-4c3c-8a9a-2e6f7a1c9d10';
  static const String transferCharacteristicUuid = '6f1e0002-b5de-4c3c-8a9a-2e6f7a1c9d10';
  static const String ackCharacteristicUuid = '6f1e0003-b5de-4c3c-8a9a-2e6f7a1c9d10';

  static const int chunkPayloadSize = 180;
  static const int chunkFrameHeaderSize = 5;
  static const int attWriteOverhead = 3;
  static const int minimumTransferMtu = chunkPayloadSize + chunkFrameHeaderSize + attWriteOverhead;
}

enum FundingSource {
  onlineBalance('ONLINE_BALANCE'),
  offlineWallet('OFFLINE_WALLET');

  final String wireValue;
  const FundingSource(this.wireValue);

  static FundingSource fromWire(String? v) =>
      v == 'OFFLINE_WALLET' ? FundingSource.offlineWallet : FundingSource.onlineBalance;
}

enum DeliveryRoute { internet, sms, ble }

enum PacketDirection { sent, received, relayed }

enum PacketStatus { pending, settled, rejected, expired }
