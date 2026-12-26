import '../../core/constants/app_constants.dart';
import '../../core/utils/result.dart';
import '../../domain/entities/mesh_packet.dart';

abstract class PacketRepository {
  Future<Result<MeshPacket>> createSignedPacket({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    required FundingSource fundingSource,
    int? offlineLockExpiresAt,
    String? remarks,
  });

  Future<FaceToFaceClaim> createFaceToFaceClaim({
    required MeshPacket packet,
    required String receiverUpiId,
    required double amount,
  });

  Future<List<MeshPacket>> getAllPackets();
  Stream<List<MeshPacket>> watchAllPackets();
  Future<Result<BridgeIngestResult>> uploadPacket(MeshPacket packet, {DeliveryRoute route = DeliveryRoute.internet});
  Future<Result<bool>> sendViaSms(MeshPacket packet, String gatewayPhone);
  Future<void> pollPendingReceipts();
  Future<void> uploadAllPending();
}
