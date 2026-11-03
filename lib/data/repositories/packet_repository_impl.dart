import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/entities/payment_instruction.dart';
import '../../domain/repositories/packet_repository.dart';
import '../crypto/hybrid_crypto_service.dart';
import '../datasources/local/packet_local_datasource.dart';
import '../datasources/remote/bridge_remote_datasource.dart';
import '../local/hive_boxes.dart';

class PacketRepositoryImpl implements PacketRepository {
  final PacketLocalDataSource _local;
  final BridgeRemoteDataSource _remote;
  final HybridCryptoService _crypto;
  final DioClient _dioClient;

  static const int _defaultTtl = 5; // matches the backend simulator's default TTL
  static const _uuid = Uuid();

  PacketRepositoryImpl(this._local, this._remote, this._crypto, this._dioClient);

  String get _thisDeviceId {
    const key = 'device_id';
    final existing = HiveBoxes.session.get(key) as String?;
    if (existing != null) return existing;
    final generated = _uuid.v4();
    HiveBoxes.session.put(key, generated);
    return generated;
  }

  @override
  Future<Result<MeshPacket>> createEncryptedPacket({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    String? remarks,
  }) async {
    try {
      if (!_crypto.hasPublicKey) {
        await _ensurePublicKeyCached();
      }
      final instruction = PaymentInstruction(
        sender: senderUpiId,
        receiver: receiverUpiId,
        amount: amount,
        nonce: _uuid.v4(),
        signedAt: DateTime.now().millisecondsSinceEpoch,
        remarks: remarks,
      );

      final ciphertext = await _crypto.encryptToWireFormat(instruction.toJson());

      final packet = MeshPacket(
        packetId: _uuid.v4(),
        ttl: _defaultTtl,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        ciphertext: ciphertext,
        status: PacketStatus.pending,
        localCreatedAt: DateTime.now().millisecondsSinceEpoch,
      );

      await _local.save(packet);
      return Result.success(packet);
    } on StateError catch (e) {
      // No cached public key and we're offline — cannot encrypt without it.
      return Result.failure(AppFailure(FailureType.noInternet,
          'Payment can\'t be prepared: no cached bank key yet and no internet to fetch one. $e'));
    } catch (e) {
      return Result.failure(AppFailure(FailureType.unknown, 'Failed to create payment packet: $e', cause: e));
    }
  }

  Future<void> _ensurePublicKeyCached() async {
    final cached = HiveBoxes.serverKeyCache.get('server_public_key') as String?;
    if (cached != null) {
      _crypto.loadPublicKeyFromBase64(cached);
      return;
    }
    final fetched = await _remote.fetchServerPublicKey();
    await HiveBoxes.serverKeyCache.put('server_public_key', fetched);
    _crypto.loadPublicKeyFromBase64(fetched);
  }

  /// Called once at app start / login while online, so packets can later be
  /// composed offline. Safe to call repeatedly — no-op if already cached.
  Future<void> primePublicKeyCache() async {
    try {
      await _ensurePublicKeyCached();
    } catch (_) {
      // Best-effort — if it fails, createEncryptedPacket will retry when needed.
    }
  }

  @override
  Future<Result<MeshPacket>> storeReceivedPacket(MeshPacket packet) async {
    if (_local.exists(packet.packetId)) {
      return Result.failure(
        AppFailure(FailureType.duplicatePacket, 'This packet was already received on this device.'),
      );
    }
    final received = packet.copyWith(status: PacketStatus.received);
    await _local.save(received);
    return Result.success(received);
  }

  @override
  Future<List<MeshPacket>> getAllPackets() async => _local.getAll();

  @override
  Future<List<MeshPacket>> getPendingUploadPackets() async =>
      _local.getByStatuses([PacketStatus.pending, PacketStatus.received]);

  @override
  Future<Result<MeshPacket>> updateStatus(String packetId, PacketStatus status, {String? error}) async {
    final existing = _local.getById(packetId);
    if (existing == null) {
      return Result.failure(AppFailure(FailureType.notFound, 'Packet not found locally.'));
    }
    final updated = existing.copyWith(status: status, lastError: error);
    await _local.save(updated);
    return Result.success(updated);
  }

  @override
  Future<Result<BridgeIngestResult>> uploadPacket(MeshPacket packet) async {
    final attempting = packet.copyWith(status: PacketStatus.uploaded, uploadAttempts: packet.uploadAttempts + 1);
    await _local.save(attempting);

    try {
      final result = await _remote.ingestPacket(packet, bridgeNodeId: _thisDeviceId);

      final finalStatus = result.isInvalid ? PacketStatus.failed : PacketStatus.completed;
      await _local.save(attempting.copyWith(status: finalStatus, lastError: result.isInvalid ? result.reason : null));

      return Result.success(result);
    } catch (e) {
      final failure = await _dioClient.mapError(e);
      final exhausted = attempting.uploadAttempts >= BleProtocolConstants.maxRetries;
      // Revert to a retryable state unless retries are exhausted, so the next
      // connectivity-restored event or manual retry picks it back up.
      await _local.save(
        attempting.copyWith(
          status: exhausted ? PacketStatus.failed : packet.status,
          lastError: failure.message,
        ),
      );
      return Result.failure(failure);
    }
  }

  @override
  Future<void> uploadAllPending() async {
    final pending = await getPendingUploadPackets();
    for (final packet in pending) {
      await uploadPacket(packet); // sequential — keeps ordering and avoids hammering the backend
    }
  }

  @override
  Stream<List<MeshPacket>> watchAllPackets() => _local.watchAll();
}
