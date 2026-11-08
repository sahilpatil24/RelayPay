import 'dart:convert';
import 'dart:typed_data';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/mesh_packet.dart';
import '../crypto/hybrid_crypto_service.dart';

/// A MeshPacket's JSON can exceed a single BLE write (MTU-limited), so this
/// defines a small framing protocol on top of the raw byte writes:
///
///   META frame:     [0x00][utf8 json: {packetId,totalChunks,totalBytes,sha256}]
///   CHUNK frame:     [0x01][uint32 BE chunk index][chunk bytes]
///   COMPLETE frame:  [0x02][utf8 packetId]
///
/// Sender writes META, then every CHUNK in order, then COMPLETE, over the
/// transfer characteristic. Receiver reassembles by chunk index, verifies
/// SHA-256 against the META header once all chunks + COMPLETE are in, and
/// only then treats the packet as valid — this is what catches the
/// "packet corruption" edge case (a dropped/garbled BLE write) before it
/// ever reaches local storage.
///
/// Receiver replies on the ack characteristic (notify) with:
///   ACK frame:  [0x10][utf8 packetId]   — checksum verified, stored
///   NACK frame: [0x11][utf8 packetId]   — checksum mismatch, discarded
class BleFrame {
  static const int typeMeta = 0x00;
  static const int typeChunk = 0x01;
  static const int typeComplete = 0x02;
  static const int typeAck = 0x10;
  static const int typeNack = 0x11;

  static Uint8List buildMeta({
    required String packetId,
    required int totalChunks,
    required int totalBytes,
    required String sha256Hex,
  }) {
    final json = jsonEncode({
      'packetId': packetId,
      'totalChunks': totalChunks,
      'totalBytes': totalBytes,
      'sha256': sha256Hex,
    });
    return Uint8List.fromList([typeMeta, ...utf8.encode(json)]);
  }

  static Uint8List buildChunk(int index, Uint8List data) {
    final indexBytes = ByteData(4)..setUint32(0, index, Endian.big);
    return Uint8List.fromList([typeChunk, ...indexBytes.buffer.asUint8List(), ...data]);
  }

  static Uint8List buildComplete(String packetId) =>
      Uint8List.fromList([typeComplete, ...utf8.encode(packetId)]);

  static Uint8List buildAck(String packetId) => Uint8List.fromList([typeAck, ...utf8.encode(packetId)]);
  static Uint8List buildNack(String packetId) => Uint8List.fromList([typeNack, ...utf8.encode(packetId)]);

  /// Splits a MeshPacket's wire JSON into META + ordered CHUNK frames + COMPLETE,
  /// ready to be written to the transfer characteristic one at a time.
  static List<Uint8List> framesFor(MeshPacket packet) {
    final payloadBytes = Uint8List.fromList(utf8.encode(jsonEncode(packet.toWireJson())));
    final checksum = HybridCryptoService.sha256Of(payloadBytes);
    final checksumHex = checksum.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

    final chunkSize = BleProtocolConstants.chunkPayloadSize;
    final chunks = <Uint8List>[];
    for (var offset = 0; offset < payloadBytes.length; offset += chunkSize) {
      final end = (offset + chunkSize < payloadBytes.length) ? offset + chunkSize : payloadBytes.length;
      chunks.add(payloadBytes.sublist(offset, end));
    }
    if (chunks.isEmpty) chunks.add(Uint8List(0));

    final frames = <Uint8List>[
      buildMeta(
        packetId: packet.packetId,
        totalChunks: chunks.length,
        totalBytes: payloadBytes.length,
        sha256Hex: checksumHex,
      ),
    ];
    for (var i = 0; i < chunks.length; i++) {
      frames.add(buildChunk(i, chunks[i]));
    }
    frames.add(buildComplete(packet.packetId));
    return frames;
  }
}

/// Receiver-side reassembly state machine for one in-flight transfer.
class BleFrameReassembler {
  String? packetId;
  int? totalChunks;
  int? totalBytes;
  String? expectedSha256Hex;
  final Map<int, Uint8List> _chunks = {};

  bool get hasMeta => packetId != null;

  void reset() {
    packetId = null;
    totalChunks = null;
    totalBytes = null;
    expectedSha256Hex = null;
    _chunks.clear();
  }

  /// Feeds one incoming frame. Returns a reassembled+verified [MeshPacket] once
  /// COMPLETE arrives and the checksum matches; returns null while still
  /// accumulating. Throws [FormatException] if the checksum fails (caller
  /// should send a NACK and call [reset]).
  MeshPacket? handleFrame(Uint8List frame) {
    if (frame.isEmpty) return null;
    final type = frame[0];
    final body = frame.sublist(1);

    switch (type) {
      case BleFrame.typeMeta:
        final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
        packetId = json['packetId'] as String;
        totalChunks = json['totalChunks'] as int;
        totalBytes = json['totalBytes'] as int;
        expectedSha256Hex = json['sha256'] as String;
        _chunks.clear();
        return null;

      case BleFrame.typeChunk:
        if (!hasMeta) return null; // out-of-order chunk before META — drop
        final index = ByteData.sublistView(body, 0, 4).getUint32(0, Endian.big);
        final data = body.sublist(4);
        _chunks[index] = data;
        return null;

      case BleFrame.typeComplete:
        if (!hasMeta) return null;
        if (_chunks.length != totalChunks) {
          // Incomplete transfer (dropped chunk mid-stream) — treat as corruption.
          throw const FormatException('Chunk count mismatch — transfer incomplete or corrupted.');
        }
        final assembled = BytesBuilder();
        for (var i = 0; i < totalChunks!; i++) {
          final chunk = _chunks[i];
          if (chunk == null) {
            throw const FormatException('Missing chunk in sequence — transfer corrupted.');
          }
          assembled.add(chunk);
        }
        final bytes = assembled.toBytes();
        final actualHash = HybridCryptoService.sha256Of(bytes).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
        if (actualHash != expectedSha256Hex) {
          throw const FormatException('Checksum mismatch — transfer corrupted.');
        }
        final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        final result = MeshPacket.fromWireJson(json, status: PacketStatus.received);
        reset();
        return result;

      default:
        return null;
    }
  }
}
