import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/mesh_packet.dart';
import '../../providers/core_providers.dart';
import '../../widgets/relay_components.dart';
import '../mesh/mesh_radar_screen.dart';
import '../payment/amount_keypad_screen.dart';

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  bool _handled = false;
  final _manualController = TextEditingController();

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  void _handlePayload(String raw) {
    if (_handled) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    // 1. Face-to-Face Handover JSON: {"packet":..., "cert":..., "claim":...}
    if (trimmed.startsWith('{')) {
      try {
        final obj = jsonDecode(trimmed) as Map<String, dynamic>;
        if (obj.containsKey('packet') && obj.containsKey('cert') && obj.containsKey('claim')) {
          _handled = true;
          final packet = MeshPacket.fromWireJson(
            obj['packet'] as Map<String, dynamic>,
            direction: PacketDirection.received,
            route: DeliveryRoute.ble,
          );
          final cert = SignedKeyCert.fromJson(obj['cert'] as Map<String, dynamic>);
          final claim = FaceToFaceClaim.fromJson(obj['claim'] as Map<String, dynamic>);
          final verified = ref.read(packetRepositoryImplProvider).verifyFaceToFaceHandover(
                packet: packet,
                cert: cert,
                claim: claim,
              );
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => FaceToFacePromiseScreen(
                packet: packet,
                claim: claim,
                verified: verified,
              ),
            ),
          );
          return;
        }
      } catch (_) {}
    }

    // 2. Payee UPI QR (either raw "bob@demo" or "upi://pay?pa=bob@demo")
    var upiId = trimmed;
    if (trimmed.startsWith('upi://')) {
      final uri = Uri.tryParse(trimmed);
      upiId = uri?.queryParameters['pa'] ?? trimmed;
    }
    _handled = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => AmountKeypadScreen(receiverUpiId: upiId, receiverName: upiId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR')),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: MobileScanner(
              onDetect: (capture) {
                for (final barcode in capture.barcodes) {
                  final val = barcode.rawValue;
                  if (val != null) {
                    _handlePayload(val);
                    break;
                  }
                }
              },
            ),
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Or enter UPI ID / paste handover JSON', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _manualController,
                    decoration: const InputDecoration(hintText: 'e.g. bob@demo'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RelayButton(
                    label: 'Continue',
                    onPressed: () => _handlePayload(_manualController.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
