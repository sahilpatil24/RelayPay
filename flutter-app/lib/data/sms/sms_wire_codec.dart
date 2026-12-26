import '../../core/constants/app_constants.dart';
import '../../domain/entities/mesh_packet.dart';

/// ':'-delimited SMS codec matching native Kotlin SmsCodec.
class SmsWireCodec {
  static const String packetPrefix = 'RP1';
  static const String receiptPrefix = 'RPR1';

  static String encodePacket(MeshPacket packet) => [
        packetPrefix,
        packet.version,
        packet.txId,
        packet.keyId,
        packet.fundingSource.wireValue,
        packet.createdAt,
        packet.expiresAt,
        packet.maxHops,
        packet.hopCount,
        packet.ciphertext,
        packet.signature,
      ].join(':');

  static MeshPacket? decodePacket(String body) {
    final parts = body.trim().split(':');
    if (parts.length != 11 || parts[0] != packetPrefix) return null;
    try {
      return MeshPacket(
        version: int.parse(parts[1]),
        txId: parts[2],
        keyId: parts[3],
        fundingSource: FundingSource.fromWire(parts[4]),
        createdAt: int.parse(parts[5]),
        expiresAt: int.parse(parts[6]),
        maxHops: int.parse(parts[7]),
        hopCount: int.parse(parts[8]),
        ciphertext: parts[9],
        signature: parts[10],
        direction: PacketDirection.relayed,
        route: DeliveryRoute.sms,
        status: PacketStatus.pending,
      );
    } catch (_) {
      return null;
    }
  }

  static SignedReceipt? decodeReceipt(String body) {
    final parts = body.trim().split(':');
    if (parts.length != 8 || parts[0] != receiptPrefix) return null;
    try {
      return SignedReceipt(
        version: int.parse(parts[1]),
        txId: parts[2],
        packetHash: parts[3],
        status: parts[4],
        reasonCode: parts[5].isEmpty ? null : parts[5],
        settledAt: int.parse(parts[6]),
        receiptSignature: parts[7],
      );
    } catch (_) {
      return null;
    }
  }
}
