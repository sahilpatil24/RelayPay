import 'package:equatable/equatable.dart';
import '../../core/constants/app_constants.dart';

class MeshPacket extends Equatable {
  final String packetId;
  final int ttl;
  final int createdAt;
  final String ciphertext;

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

  // clearLastError is the fix: passing lastError:null alone can't actually
  // clear the field (Dart's `??` treats null as "not provided" and falls
  // back to the old value) — this flag makes clearing explicit.
  MeshPacket copyWith({
    PacketStatus? status,
    int? uploadAttempts,
    String? lastError,
    bool clearLastError = false,
  }) =>
      MeshPacket(
        packetId: packetId,
        ttl: ttl,
        createdAt: createdAt,
        ciphertext: ciphertext,
        status: status ?? this.status,
        localCreatedAt: localCreatedAt,
        uploadAttempts: uploadAttempts ?? this.uploadAttempts,
        lastError: clearLastError ? null : (lastError ?? this.lastError),
      );

  @override
  List<Object?> get props => [packetId, ttl, createdAt, ciphertext, status, uploadAttempts];
}

class BridgeIngestResult extends Equatable {
  final String outcome;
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