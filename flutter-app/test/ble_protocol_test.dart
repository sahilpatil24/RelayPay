import 'package:flutter_test/flutter_test.dart';
import 'package:upi_mesh_app/core/constants/app_constants.dart';
import 'package:upi_mesh_app/data/ble/ble_protocol.dart';
import 'package:upi_mesh_app/domain/entities/mesh_packet.dart';

void main() {
  test('BLE frames fit the negotiated ATT write size', () {
    final packet = MeshPacket(
      packetId: 'packet-id-1234567890',
      ttl: 5,
      createdAt: 1730000000000,
      ciphertext: List.filled(600, 'x').join(),
      localCreatedAt: 1730000000000,
    );

    final frames = BleFrame.framesFor(packet);
    const maxWriteBytes = BleProtocolConstants.minimumTransferMtu -
        BleProtocolConstants.attWriteOverhead;

    expect(frames, isNotEmpty);
    expect(frames.every((frame) => frame.length <= maxWriteBytes), isTrue);
  });
}
