import 'package:equatable/equatable.dart';
import '../../core/constants/app_constants.dart';

/// Wire format matching the backend's `MeshPacket.java` exactly:
/// { packetId, ttl, createdAt, ciphertext }.
///
/// `status`, `localCreatedAt`, `sourceUpiId` (who composed it locally) and
/// `uploadAttempts` are LOCAL-ONLY bookkeeping fields, never sent to the
/// backend — they're stripped by [toWireJson].
class MeshPacket extends Equatable {
  final String packetId;
  final int ttl;
  final int createdAt;
  final String ciphertext; // base64: [256B RSA-wrapped AES key][12B IV][AES-GCM ciphertext+tag]

  // Local-only bookkeeping — not part of the backend wire format.
  final PacketStatus status;
  final int localCreatedAt;
  final int uploadAttempts;
  final String? lastError;

  const MeshPacket({
    required this.packetId,
    required this.ttl,
    required this.createdAt,
    required this.ciphertext,
    this.status = PacketStatus.pending,
    required this.localCreatedAt,
    this.uploadAttempts = 0,
    this.lastError,
  });

  /// Exactly the shape the backend expects on the wire (BLE transfer AND
  /// /api/bridge/ingest use this same JSON — no extra fields).
  Map<String, dynamic> toWireJson() => {
        'packetId': packetId,
        'ttl': ttl,
        'createdAt': createdAt,
        'ciphertext': ciphertext,
      };

  factory MeshPacket.fromWireJson(Map<String, dynamic> json, {required PacketStatus status}) =>
      MeshPacket(
        packetId: json['packetId'] as String,
        ttl: json['ttl'] as int,
        createdAt: json['createdAt'] as int,
        ciphertext: json['ciphertext'] as String,
        status: status,
        localCreatedAt: DateTime.now().millisecondsSinceEpoch,
      );

  /// Full local persistence shape (includes bookkeeping fields), used for Hive storage.
  Map<String, dynamic> toStorageJson() => {
        ...toWireJson(),
        'status': status.name,
        'localCreatedAt': localCreatedAt,
        'uploadAttempts': uploadAttempts,
        'lastError': lastError,
      };

  factory MeshPacket.fromStorageJson(Map<String, dynamic> json) => MeshPacket(
        packetId: json['packetId'] as String,
        ttl: json['ttl'] as int,
        createdAt: json['createdAt'] as int,
        ciphertext: json['ciphertext'] as String,
        status: PacketStatus.values.byName(json['status'] as String),
        localCreatedAt: json['localCreatedAt'] as int,
        uploadAttempts: json['uploadAttempts'] as int? ?? 0,
        lastError: json['lastError'] as String?,
      );

  MeshPacket copyWith({
    PacketStatus? status,
    int? uploadAttempts,
    String? lastError,
  }) =>
      MeshPacket(
        packetId: packetId,
        ttl: ttl,
        createdAt: createdAt,
        ciphertext: ciphertext,
        status: status ?? this.status,
        localCreatedAt: localCreatedAt,
        uploadAttempts: uploadAttempts ?? this.uploadAttempts,
        lastError: lastError ?? this.lastError,
      );

  @override
  List<Object?> get props => [packetId, ttl, createdAt, ciphertext, status, uploadAttempts];
}

/// Outcome shape returned by POST /api/bridge/ingest.
class BridgeIngestResult extends Equatable {
  final String outcome; // SETTLED | DUPLICATE_DROPPED | INVALID
  final String packetHash;
  final String? reason;
  final int? transactionId;

  const BridgeIngestResult({
    required this.outcome,
    required this.packetHash,
    this.reason,
    this.transactionId,
  });

  factory BridgeIngestResult.fromJson(Map<String, dynamic> json) => BridgeIngestResult(
        outcome: json['outcome'] as String,
        packetHash: json['packetHash'] as String,
        reason: json['reason'] as String?,
        transactionId: json['transactionId'] as int?,
      );

  bool get isSettled => outcome == 'SETTLED';
  bool get isDuplicate => outcome == 'DUPLICATE_DROPPED';
  bool get isInvalid => outcome == 'INVALID';

  @override
  List<Object?> get props => [outcome, packetHash, reason, transactionId];
}
