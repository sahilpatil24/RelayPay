import 'dart:convert';
import '../../local/hive_boxes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../domain/entities/mesh_packet.dart';

class PacketLocalDataSource {
  Future<void> save(MeshPacket packet) async {
    await HiveBoxes.packets.put(packet.packetId, jsonEncode(packet.toStorageJson()));
  }

  bool exists(String packetId) => HiveBoxes.packets.containsKey(packetId);

  MeshPacket? getById(String packetId) {
    final raw = HiveBoxes.packets.get(packetId) as String?;
    if (raw == null) return null;
    return _safeDecode(raw);
  }

  List<MeshPacket> getAll() {
    return HiveBoxes.packets.values
        .cast<String>()
        .map(_safeDecode)
        .whereType<MeshPacket>()
        .toList()
      ..sort((a, b) => b.localCreatedAt.compareTo(a.localCreatedAt));
  }

  List<MeshPacket> getByStatuses(List<PacketStatus> statuses) {
    return getAll().where((p) => statuses.contains(p.status)).toList();
  }

  MeshPacket? _safeDecode(String raw) {
    try {
      return MeshPacket.fromStorageJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Corrupted local record (e.g. interrupted write during app kill) —
      // skip it rather than crashing the whole list.
      return null;
    }
  }

  Stream<List<MeshPacket>> watchAll() async* {
    yield getAll();
    await for (final _ in HiveBoxes.packets.watch()) {
      yield getAll();
    }
  }
}
