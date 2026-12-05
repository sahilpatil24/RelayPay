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

  static const int _defaultTtl = 5;
  static const _uuid = Uuid();

  PacketRepositoryImpl(this._local, this._remote, this._crypto, this._dioClient);


  /// Whether this device is currently ready to create payments offline —
  /// i.e. the bank's public key is already cached locally. Doesn't trigger
  /// a fetch; just reports current status.
  bool get isReadyForOfflinePayments => _crypto.hasPublicKey;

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

//   Future<void> primePublicKeyCache() async {
//     try {
//       await _ensurePublicKeyCached();
//     } catch (_) {}
//   }

  /// Returns true if the server's public key is cached and ready for
  /// offline packet creation — whether it was already cached or was just
  /// fetched successfully. Returns false (instead of silently swallowing
  /// the error, as this used to) if fetching failed, so callers — like the
  /// Dashboard's "Prepare for offline use" card — can actually show the
  /// user whether this device is ready to create payments offline.
  Future<bool> primePublicKeyCache() async {
    if (_crypto.hasPublicKey) return true;
    try {
      await _ensurePublicKeyCached();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Result<MeshPacket>> storeReceivedPacket(MeshPacket packet) async {
    if (_local.exists(packet.packetId)) {
      return Result.failure(
        const AppFailure(FailureType.duplicatePacket, 'This packet was already received on this device.'),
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
      return Result.failure(const AppFailure(FailureType.notFound, 'Packet not found locally.'));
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
      // clearLastError:!result.isInvalid is the fix — on a successful
      // outcome (including DUPLICATE_DROPPED, which counts as "already
      // handled elsewhere"), any stale error from a previous failed
      // attempt now actually gets wiped instead of sticking forever.
      await _local.save(attempting.copyWith(
        status: finalStatus,
        lastError: result.isInvalid ? result.reason : null,
        clearLastError: !result.isInvalid,
      ));

      return Result.success(result);
    } catch (e) {
      final failure = await _dioClient.mapError(e);
      final exhausted = attempting.uploadAttempts >= BleProtocolConstants.maxRetries;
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
      await uploadPacket(packet);
    }
  }

  @override
  Stream<List<MeshPacket>> watchAllPackets() => _local.watchAll();
}
