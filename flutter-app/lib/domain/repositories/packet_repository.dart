import '../../core/utils/result.dart';
import '../entities/mesh_packet.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/result.dart';
import '../entities/mesh_packet.dart';

abstract class PacketRepository {
  /// Builds a [MeshPacket] from a [PaymentInstruction]-derived plaintext JSON by
  /// hybrid-encrypting it against the backend's cached RSA public key, then
  /// persists it locally with status = pending.
  Future<Result<MeshPacket>> createEncryptedPacket({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    String? remarks,
  });

  /// Persists an inbound packet received over BLE. Rejects (returns
  /// [FailureType.duplicatePacket]) if [packetId] already exists locally —
  /// this is the client-side half of the duplicate-packet edge case; the
  /// server-side half is idempotency-by-ciphertext-hash on ingest.
  Future<Result<MeshPacket>> storeReceivedPacket(MeshPacket packet);

  Future<List<MeshPacket>> getAllPackets();

  Future<List<MeshPacket>> getPendingUploadPackets();

  Future<Result<MeshPacket>> updateStatus(String packetId, PacketStatus status, {String? error});

  /// Uploads one packet to POST /api/bridge/ingest and updates its local
  /// status based on the outcome (SETTLED → completed, DUPLICATE_DROPPED →
  /// completed [already settled elsewhere], INVALID → failed).
  Future<Result<BridgeIngestResult>> uploadPacket(MeshPacket packet);

  /// Uploads every locally-pending/received packet — called automatically
  /// whenever connectivity becomes available, and retried with backoff on
  /// failure up to [BleProtocolConstants.maxRetries].
  Future<void> uploadAllPending();

  Stream<List<MeshPacket>> watchAllPackets();
}
