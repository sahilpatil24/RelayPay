import 'dart:async';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';
import '../../domain/entities/payment_instruction.dart';
import '../../domain/repositories/packet_repository.dart';
import '../crypto/hybrid_crypto_service.dart';
import '../datasources/remote/auth_remote_datasource.dart';
import '../datasources/remote/bridge_remote_datasource.dart';
import '../local/hive_boxes.dart';
import '../native/native_relay_bridge.dart';
import '../sms/sms_wire_codec.dart';

class PacketRepositoryImpl implements PacketRepository {
  final BridgeRemoteDataSource _remote;
  final AuthRemoteDataSource _authRemote;
  final HybridCryptoService _crypto;
  final DioClient _dioClient;
  final NativeRelayBridge _native;

  final _packetsController = StreamController<List<MeshPacket>>.broadcast();
  StreamSubscription<Map<String, dynamic>>? _nativeEventSub;

  static const _uuid = Uuid();

  PacketRepositoryImpl(
    this._remote,
    this._authRemote,
    this._crypto,
    this._dioClient,
    this._native,
  ) {
    _nativeEventSub = _native.events.listen((_) => _emitPackets());
  }

  void dispose() {
    _nativeEventSub?.cancel();
    _packetsController.close();
  }

  bool get isReadyForOfflinePayments =>
      _crypto.hasPublicKey && getCachedKeyCert() != null;

  SignedKeyCert? getCachedKeyCert() {
    final raw = HiveBoxes.serverKeyCache.get('device_key_cert') as String?;
    if (raw == null) return null;
    try {
      return SignedKeyCert.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _emitPackets() async {
    try {
      final list = await _native.getAllPackets();
      if (!_packetsController.isClosed) {
        _packetsController.add(list);
      }
    } catch (_) {}
  }

  Future<bool> primePublicKeyAndCert() async {
    try {
      await _ensurePublicKeyPinned();
      await ensureDeviceKeyRegistered();
      return isReadyForOfflinePayments;
    } catch (_) {
      return false;
    }
  }

  Future<void> _ensurePublicKeyPinned() async {
    final cachedB64 = HiveBoxes.serverKeyCache.get('server_public_key') as String?;
    final pinnedSha = (HiveBoxes.serverKeyCache.get('pinned_server_key_sha256') as String?) ??
        ApiConstants.pinnedServerKeySha256;

    if (cachedB64 != null) {
      _crypto.loadPublicKeyFromBase64(cachedB64, expectedSha256: pinnedSha.isEmpty ? null : pinnedSha);
      await _native.setConfig(
        pinnedRsaBase64: cachedB64,
        pinnedRsaSha256: _crypto.cachedPublicKeySha256,
      );
      return;
    }

    final fetched = await _remote.fetchServerPublicKey();
    final actualSha = HybridCryptoService.computeSpkiSha256(fetched);
    if (pinnedSha.isNotEmpty && actualSha != pinnedSha) {
      throw const AppFailure(
        FailureType.securityKeyMismatch,
        'Server public key does not match the pinned fingerprint.',
      );
    }
    _crypto.loadPublicKeyFromBase64(fetched, expectedSha256: actualSha);
    await HiveBoxes.serverKeyCache.put('server_public_key', fetched);
    await HiveBoxes.serverKeyCache.put('pinned_server_key_sha256', actualSha);
    await _native.setConfig(pinnedRsaBase64: fetched, pinnedRsaSha256: actualSha);
  }

  Future<void> resetPinnedServerKey() async {
    await HiveBoxes.serverKeyCache.delete('server_public_key');
    await HiveBoxes.serverKeyCache.delete('pinned_server_key_sha256');
    await _native.setConfig(clearPinnedRsa: true);
  }

  Future<SignedKeyCert> ensureDeviceKeyRegistered() async {
    final existing = getCachedKeyCert();
    if (existing != null && DateTime.now().millisecondsSinceEpoch < existing.expiresAt) {
      return existing;
    }
    final pubB64 = await _native.getOrCreatePublicKey();
    final cert = await _authRemote.registerDeviceKey(pubB64);
    if (_crypto.hasPublicKey && !_crypto.verifyKeyCert(cert)) {
      throw const AppFailure(
        FailureType.securityKeyMismatch,
        'Server certificate signature verification failed.',
      );
    }
    await HiveBoxes.serverKeyCache.put('device_key_cert', jsonEncode(cert.toJson()));
    return cert;
  }

  @override
  Future<Result<MeshPacket>> createSignedPacket({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    required FundingSource fundingSource,
    int? offlineLockExpiresAt,
    String? remarks,
  }) async {
    try {
      if (!_crypto.hasPublicKey) {
        await _ensurePublicKeyPinned();
      }
      final cert = await ensureDeviceKeyRegistered();

      final now = DateTime.now().millisecondsSinceEpoch;
      var expiresAt = now + RelayDefaults.packetMaxAgeSeconds * 1000;
      if (fundingSource == FundingSource.offlineWallet) {
        if (offlineLockExpiresAt == null || offlineLockExpiresAt <= now) {
          return Result.failure(const AppFailure(
            FailureType.insufficientOfflineBalance,
            'Lock funds in your Offline Wallet before making an offline payment.',
          ));
        }
        if (expiresAt > offlineLockExpiresAt) {
          expiresAt = offlineLockExpiresAt;
        }
      }

      final txId = _uuid.v4();
      final instruction = PaymentInstruction(
        sender: senderUpiId,
        receiver: receiverUpiId,
        amount: amount,
        nonce: _uuid.v4(),
        signedAt: now,
        fundingSource: fundingSource,
        remarks: remarks,
      );

      final ciphertext = await _crypto.encryptToWireFormat(instruction.toJson());
      final packetHash = HybridCryptoService.sha256HexOfUtf8(ciphertext);

      final canonical = MeshPacket.canonicalPayload(
        version: 1,
        txId: txId,
        keyId: cert.keyId,
        fundingSource: fundingSource,
        createdAt: now,
        expiresAt: expiresAt,
        maxHops: RelayDefaults.maxHops,
        packetHash: packetHash,
      );
      final signature = await _native.signCanonical(canonical);

      final packet = MeshPacket(
        version: 1,
        txId: txId,
        keyId: cert.keyId,
        fundingSource: fundingSource,
        createdAt: now,
        expiresAt: expiresAt,
        maxHops: RelayDefaults.maxHops,
        hopCount: 0,
        ciphertext: ciphertext,
        signature: signature,
        direction: PacketDirection.sent,
        route: DeliveryRoute.internet,
        status: PacketStatus.pending,
        localAmount: amount,
        localCounterparty: receiverUpiId,
        localRemarks: remarks,
      );

      await _native.savePacket(packet);
      await _emitPackets();
      return Result.success(packet);
    } on AppFailure catch (e) {
      return Result.failure(e);
    } catch (e) {
      return Result.failure(AppFailure(FailureType.unknown, 'Failed to create packet: $e', cause: e));
    }
  }

  @override
  Future<FaceToFaceClaim> createFaceToFaceClaim({
    required MeshPacket packet,
    required String receiverUpiId,
    required double amount,
  }) async {
    final packetHash = HybridCryptoService.sha256HexOfUtf8(packet.ciphertext);
    final amtStr = amount.toStringAsFixed(2);
    final canonical = FaceToFaceClaim.canonicalFor(
      txId: packet.txId,
      packetHash: packetHash,
      receiverUpiId: receiverUpiId,
      amount: amtStr,
      expiresAt: packet.expiresAt,
    );
    final sig = await _native.signCanonical(canonical);
    return FaceToFaceClaim(
      txId: packet.txId,
      packetHash: packetHash,
      receiverUpiId: receiverUpiId,
      amount: amtStr,
      expiresAt: packet.expiresAt,
      claimSignature: sig,
    );
  }

  bool verifyFaceToFaceHandover({
    required MeshPacket packet,
    required SignedKeyCert cert,
    required FaceToFaceClaim claim,
  }) {
    if (!_crypto.verifyKeyCert(cert)) return false;
    if (cert.keyId != packet.keyId) return false;
    if (claim.txId != packet.txId) return false;
    final packetHash = HybridCryptoService.sha256HexOfUtf8(packet.ciphertext);
    if (claim.packetHash != packetHash) return false;
    final canonicalPacket = MeshPacket.canonicalPayload(
      version: packet.version,
      txId: packet.txId,
      keyId: packet.keyId,
      fundingSource: packet.fundingSource,
      createdAt: packet.createdAt,
      expiresAt: packet.expiresAt,
      maxHops: packet.maxHops,
      packetHash: packetHash,
    );
    if (!_crypto.verifyEcP256Signature(canonicalPacket, packet.signature, cert.publicKeyBase64)) {
      return false;
    }
    return _crypto.verifyEcP256Signature(
      claim.canonicalPayload,
      claim.claimSignature,
      cert.publicKeyBase64,
    );
  }

  @override
  Future<List<MeshPacket>> getAllPackets() => _native.getAllPackets();

  @override
  Stream<List<MeshPacket>> watchAllPackets() async* {
    yield await getAllPackets();
    yield* _packetsController.stream;
  }

  @override
  Future<Result<BridgeIngestResult>> uploadPacket(
    MeshPacket packet, {
    DeliveryRoute route = DeliveryRoute.internet,
  }) async {
    try {
      final cfg = await _native.getConfig();
      final nodeId = (cfg['nodeId'] as String?) ?? 'flutter-client';
      final result = await _remote.ingestPacket(
        packet,
        bridgeNodeId: nodeId,
        route: route.name,
      );
      if (result.receipt != null) {
        if (!_crypto.verifySignedReceipt(result.receipt!)) {
          return Result.failure(const AppFailure(
            FailureType.securityKeyMismatch,
            'Server receipt signature verification failed.',
          ));
        }
        final status = result.isSettled ? 'SETTLED' : 'REJECTED';
        await _native.updatePacket(
          txId: packet.txId,
          route: route.name,
          status: status,
          lastError: result.reason,
          receiptJson: jsonEncode(result.receipt!.toJson()),
        );
        await _emitPackets();
      } else if (result.isInvalid) {
        await _native.updatePacket(
          txId: packet.txId,
          route: route.name,
          status: 'REJECTED',
          lastError: result.reason,
        );
        await _emitPackets();
      }
      return Result.success(result);
    } catch (e) {
      return Result.failure(await _dioClient.mapError(e));
    }
  }

  @override
  Future<Result<bool>> sendViaSms(MeshPacket packet, String gatewayPhone) async {
    if (packet.fundingSource != FundingSource.offlineWallet) {
      return Result.failure(const AppFailure(
        FailureType.unknown,
        'Only OFFLINE_WALLET packets can be sent over SMS.',
      ));
    }
    final encoded = SmsWireCodec.encodePacket(packet);
    final ok = await _native.sendMultipartSms(
      phone: gatewayPhone,
      text: encoded,
      txId: packet.txId,
    );
    if (ok) {
      await _native.updatePacket(txId: packet.txId, route: DeliveryRoute.sms.name);
      await _emitPackets();
      return Result.success(true);
    }
    return Result.failure(const AppFailure(
      FailureType.permissionDenied,
      'Could not send SMS. Check SMS permissions and gateway number.',
    ));
  }

  @override
  Future<void> pollPendingReceipts() async {
    final all = await getAllPackets();
    for (final p in all) {
      if (p.status == PacketStatus.pending && p.direction == PacketDirection.sent) {
        try {
          final res = await _remote.fetchReceipt(p.txId);
          if (res?.receipt != null && _crypto.verifySignedReceipt(res!.receipt!)) {
            await _native.updatePacket(
              txId: p.txId,
              status: res.isSettled ? 'SETTLED' : 'REJECTED',
              lastError: res.reason,
              receiptJson: jsonEncode(res.receipt!.toJson()),
            );
          }
        } catch (_) {}
      }
    }
    await _emitPackets();
  }

  @override
  Future<void> uploadAllPending() async {
    await _native.triggerUploadAndRelay();
    await pollPendingReceipts();
  }
}
