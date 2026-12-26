import 'dart:convert';
import 'package:equatable/equatable.dart';
import '../../core/constants/app_constants.dart';

class SignedReceipt extends Equatable {
  final int version;
  final String txId;
  final String packetHash;
  final String status; // SETTLED or REJECTED
  final String? reasonCode;
  final int settledAt;
  final String receiptSignature;

  const SignedReceipt({
    required this.version,
    required this.txId,
    required this.packetHash,
    required this.status,
    this.reasonCode,
    required this.settledAt,
    required this.receiptSignature,
  });

  String get canonicalPayload =>
      'RPR1|$version|$txId|$packetHash|$status|${reasonCode ?? ''}|$settledAt';

  Map<String, dynamic> toJson() => {
        'version': version,
        'txId': txId,
        'packetHash': packetHash,
        'status': status,
        'reasonCode': reasonCode,
        'settledAt': settledAt,
        'receiptSignature': receiptSignature,
      };

  factory SignedReceipt.fromJson(Map<String, dynamic> json) => SignedReceipt(
        version: (json['version'] as num?)?.toInt() ?? 1,
        txId: json['txId'] as String,
        packetHash: json['packetHash'] as String,
        status: json['status'] as String,
        reasonCode: json['reasonCode'] as String?,
        settledAt: (json['settledAt'] as num).toInt(),
        receiptSignature: json['receiptSignature'] as String,
      );

  @override
  List<Object?> get props => [version, txId, packetHash, status, reasonCode, settledAt, receiptSignature];
}

class SignedKeyCert extends Equatable {
  final String keyId;
  final String publicKeyBase64;
  final int issuedAt;
  final int expiresAt;
  final String certSignature;

  const SignedKeyCert({
    required this.keyId,
    required this.publicKeyBase64,
    required this.issuedAt,
    required this.expiresAt,
    required this.certSignature,
  });

  String get canonicalPayload => 'RPCERT1|$keyId|$publicKeyBase64|$issuedAt|$expiresAt';

  Map<String, dynamic> toJson() => {
        'keyId': keyId,
        'publicKeyBase64': publicKeyBase64,
        'issuedAt': issuedAt,
        'expiresAt': expiresAt,
        'certSignature': certSignature,
      };

  factory SignedKeyCert.fromJson(Map<String, dynamic> json) => SignedKeyCert(
        keyId: json['keyId'] as String,
        publicKeyBase64: json['publicKeyBase64'] as String,
        issuedAt: (json['issuedAt'] as num).toInt(),
        expiresAt: (json['expiresAt'] as num).toInt(),
        certSignature: json['certSignature'] as String,
      );

  @override
  List<Object?> get props => [keyId, publicKeyBase64, issuedAt, expiresAt, certSignature];
}

class FaceToFaceClaim extends Equatable {
  final String txId;
  final String packetHash;
  final String receiverUpiId;
  final String amount;
  final int expiresAt;
  final String claimSignature;

  const FaceToFaceClaim({
    required this.txId,
    required this.packetHash,
    required this.receiverUpiId,
    required this.amount,
    required this.expiresAt,
    required this.claimSignature,
  });

  static String canonicalFor({
    required String txId,
    required String packetHash,
    required String receiverUpiId,
    required String amount,
    required int expiresAt,
  }) =>
      'RPCLAIM1|$txId|$packetHash|$receiverUpiId|$amount|$expiresAt';

  String get canonicalPayload => canonicalFor(
        txId: txId,
        packetHash: packetHash,
        receiverUpiId: receiverUpiId,
        amount: amount,
        expiresAt: expiresAt,
      );

  Map<String, dynamic> toJson() => {
        'txId': txId,
        'packetHash': packetHash,
        'receiverUpiId': receiverUpiId,
        'amount': amount,
        'expiresAt': expiresAt,
        'claimSignature': claimSignature,
      };

  factory FaceToFaceClaim.fromJson(Map<String, dynamic> json) => FaceToFaceClaim(
        txId: json['txId'] as String,
        packetHash: json['packetHash'] as String,
        receiverUpiId: json['receiverUpiId'] as String,
        amount: json['amount'].toString(),
        expiresAt: (json['expiresAt'] as num).toInt(),
        claimSignature: json['claimSignature'] as String,
      );

  @override
  List<Object?> get props => [txId, packetHash, receiverUpiId, amount, expiresAt, claimSignature];
}

class MeshPacket extends Equatable {
  final int version;
  final String txId;
  final String keyId;
  final FundingSource fundingSource;
  final int createdAt;
  final int expiresAt;
  final int maxHops;
  final int hopCount;
  final String ciphertext;
  final String signature;

  // Local metadata (stored in native Room, never sent in wire cleartext)
  final PacketDirection direction;
  final DeliveryRoute route;
  final PacketStatus status;
  final double? localAmount;
  final String? localCounterparty;
  final String? localRemarks;
  final String? lastError;
  final SignedReceipt? receipt;

  const MeshPacket({
    this.version = 1,
    required this.txId,
    required this.keyId,
    required this.fundingSource,
    required this.createdAt,
    required this.expiresAt,
    this.maxHops = RelayDefaults.maxHops,
    this.hopCount = 0,
    required this.ciphertext,
    required this.signature,
    this.direction = PacketDirection.sent,
    this.route = DeliveryRoute.internet,
    this.status = PacketStatus.pending,
    this.localAmount,
    this.localCounterparty,
    this.localRemarks,
    this.lastError,
    this.receipt,
  });

  bool get isExpired => DateTime.now().millisecondsSinceEpoch > expiresAt;

  static String canonicalPayload({
    required int version,
    required String txId,
    required String keyId,
    required FundingSource fundingSource,
    required int createdAt,
    required int expiresAt,
    required int maxHops,
    required String packetHash,
  }) =>
      'RP1|$version|$txId|$keyId|${fundingSource.wireValue}|$createdAt|$expiresAt|$maxHops|$packetHash';

  Map<String, dynamic> toWireJson() => {
        'version': version,
        'txId': txId,
        'keyId': keyId,
        'fundingSource': fundingSource.wireValue,
        'createdAt': createdAt,
        'expiresAt': expiresAt,
        'maxHops': maxHops,
        'hopCount': hopCount,
        'ciphertext': ciphertext,
        'signature': signature,
      };

  factory MeshPacket.fromWireJson(
    Map<String, dynamic> json, {
    PacketDirection direction = PacketDirection.received,
    DeliveryRoute route = DeliveryRoute.ble,
    PacketStatus status = PacketStatus.pending,
  }) =>
      MeshPacket(
        version: (json['version'] as num?)?.toInt() ?? 1,
        txId: json['txId'] as String,
        keyId: json['keyId'] as String,
        fundingSource: FundingSource.fromWire(json['fundingSource'] as String?),
        createdAt: (json['createdAt'] as num).toInt(),
        expiresAt: (json['expiresAt'] as num).toInt(),
        maxHops: (json['maxHops'] as num?)?.toInt() ?? RelayDefaults.maxHops,
        hopCount: (json['hopCount'] as num?)?.toInt() ?? 0,
        ciphertext: json['ciphertext'] as String,
        signature: json['signature'] as String,
        direction: direction,
        route: route,
        status: status,
      );

  factory MeshPacket.fromNativeMap(Map<dynamic, dynamic> map) {
    SignedReceipt? parsedReceipt;
    final rJson = map['receiptJson'] as String?;
    if (rJson != null && rJson.isNotEmpty) {
      try {
        parsedReceipt = SignedReceipt.fromJson(jsonDecode(rJson) as Map<String, dynamic>);
      } catch (_) {}
    }
    return MeshPacket(
      version: (map['version'] as num?)?.toInt() ?? 1,
      txId: map['txId'] as String,
      keyId: map['keyId'] as String,
      fundingSource: FundingSource.fromWire(map['fundingSource'] as String?),
      createdAt: (map['createdAt'] as num).toInt(),
      expiresAt: (map['expiresAt'] as num).toInt(),
      maxHops: (map['maxHops'] as num?)?.toInt() ?? RelayDefaults.maxHops,
      hopCount: (map['hopCount'] as num?)?.toInt() ?? 0,
      ciphertext: map['ciphertext'] as String,
      signature: map['signature'] as String,
      direction: PacketDirection.values.firstWhere(
        (d) => d.name.toUpperCase() == (map['direction'] as String?)?.toUpperCase(),
        orElse: () => PacketDirection.sent,
      ),
      route: DeliveryRoute.values.firstWhere(
        (r) => r.name.toLowerCase() == (map['route'] as String?)?.toLowerCase(),
        orElse: () => DeliveryRoute.internet,
      ),
      status: PacketStatus.values.firstWhere(
        (s) => s.name.toUpperCase() == (map['status'] as String?)?.toUpperCase(),
        orElse: () => PacketStatus.pending,
      ),
      localAmount: (map['localAmount'] as num?)?.toDouble(),
      localCounterparty: map['localCounterparty'] as String?,
      localRemarks: map['localRemarks'] as String?,
      lastError: map['lastError'] as String?,
      receipt: parsedReceipt,
    );
  }

  Map<String, dynamic> toNativeMap() => {
        ...toWireJson(),
        'direction': direction.name.toUpperCase(),
        'route': route.name,
        'status': status.name.toUpperCase(),
        'localAmount': localAmount,
        'localCounterparty': localCounterparty,
        'localRemarks': localRemarks,
        'lastError': lastError,
        'receiptJson': receipt == null ? null : jsonEncode(receipt!.toJson()),
      };

  MeshPacket copyWith({
    int? hopCount,
    DeliveryRoute? route,
    PacketStatus? status,
    String? lastError,
    bool clearLastError = false,
    SignedReceipt? receipt,
  }) =>
      MeshPacket(
        version: version,
        txId: txId,
        keyId: keyId,
        fundingSource: fundingSource,
        createdAt: createdAt,
        expiresAt: expiresAt,
        maxHops: maxHops,
        hopCount: hopCount ?? this.hopCount,
        ciphertext: ciphertext,
        signature: signature,
        direction: direction,
        route: route ?? this.route,
        status: status ?? this.status,
        localAmount: localAmount,
        localCounterparty: localCounterparty,
        localRemarks: localRemarks,
        lastError: clearLastError ? null : (lastError ?? this.lastError),
        receipt: receipt ?? this.receipt,
      );

  @override
  List<Object?> get props => [txId, hopCount, route, status, receipt];
}

class BridgeIngestResult extends Equatable {
  final String outcome;
  final String packetHash;
  final String? reason;
  final int? transactionId;
  final bool duplicate;
  final SignedReceipt? receipt;

  const BridgeIngestResult({
    required this.outcome,
    required this.packetHash,
    this.reason,
    this.transactionId,
    this.duplicate = false,
    this.receipt,
  });

  factory BridgeIngestResult.fromJson(Map<String, dynamic> json) => BridgeIngestResult(
        outcome: json['outcome'] as String,
        packetHash: json['packetHash'] as String,
        reason: json['reason'] as String?,
        transactionId: (json['transactionId'] as num?)?.toInt(),
        duplicate: json['duplicate'] as bool? ?? false,
        receipt: json['receipt'] != null
            ? SignedReceipt.fromJson(json['receipt'] as Map<String, dynamic>)
            : null,
      );

  bool get isSettled => outcome == 'SETTLED';
  bool get isRejected => outcome == 'REJECTED';
  bool get isInvalid => outcome == 'INVALID';

  @override
  List<Object?> get props => [outcome, packetHash, reason, transactionId, duplicate, receipt];
}

class OfflineWalletStatus extends Equatable {
  final double balance;
  final double offlineLockedBalance;
  final int? offlineLockExpiresAt;
  final double maxOfflineCap;
  final int clockSkewMarginSeconds;
  final bool canRelease;
  final int? releaseAllowedAt;

  const OfflineWalletStatus({
    required this.balance,
    required this.offlineLockedBalance,
    this.offlineLockExpiresAt,
    required this.maxOfflineCap,
    required this.clockSkewMarginSeconds,
    required this.canRelease,
    this.releaseAllowedAt,
  });

  factory OfflineWalletStatus.fromJson(Map<String, dynamic> json) => OfflineWalletStatus(
        balance: (json['balance'] as num).toDouble(),
        offlineLockedBalance: (json['offlineLockedBalance'] as num).toDouble(),
        offlineLockExpiresAt: (json['offlineLockExpiresAt'] as num?)?.toInt(),
        maxOfflineCap: (json['maxOfflineCap'] as num).toDouble(),
        clockSkewMarginSeconds: (json['clockSkewMarginSeconds'] as num).toInt(),
        canRelease: json['canRelease'] as bool,
        releaseAllowedAt: (json['releaseAllowedAt'] as num?)?.toInt(),
      );

  @override
  List<Object?> get props => [
        balance,
        offlineLockedBalance,
        offlineLockExpiresAt,
        maxOfflineCap,
        clockSkewMarginSeconds,
        canRelease,
        releaseAllowedAt,
      ];
}
