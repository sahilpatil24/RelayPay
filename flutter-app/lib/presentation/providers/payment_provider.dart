import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/entities/mesh_packet.dart';
import 'core_providers.dart';
import 'offline_wallet_provider.dart';

enum DeliveryStage {
  idle,
  creatingPacket,
  internetUploading,
  smsSending,
  smsSentBleActive,
  bleRelaying,
  settled,
  rejected,
  error,
}

class PaymentState {
  final DeliveryStage stage;
  final String? errorMessage;
  final MeshPacket? packet;
  final bool smsSent;
  final int blePeersRelayed;

  const PaymentState({
    this.stage = DeliveryStage.idle,
    this.errorMessage,
    this.packet,
    this.smsSent = false,
    this.blePeersRelayed = 0,
  });

  PaymentState copyWith({
    DeliveryStage? stage,
    String? errorMessage,
    MeshPacket? packet,
    bool? smsSent,
    int? blePeersRelayed,
    bool clearError = false,
  }) =>
      PaymentState(
        stage: stage ?? this.stage,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        packet: packet ?? this.packet,
        smsSent: smsSent ?? this.smsSent,
        blePeersRelayed: blePeersRelayed ?? this.blePeersRelayed,
      );
}

class PaymentController extends StateNotifier<PaymentState> {
  final Ref _ref;
  StreamSubscription<Map<String, dynamic>>? _eventSub;

  PaymentController(this._ref) : super(const PaymentState()) {
    _eventSub = _ref.read(nativeRelayBridgeProvider).events.listen(_onNativeEvent);
  }

  void _onNativeEvent(Map<String, dynamic> event) {
    final pkt = state.packet;
    if (pkt == null) return;
    if (event['txId'] != pkt.txId) return;

    final type = event['type'] as String?;
    if (type == 'receipt_received') {
      final status = event['status'] as String?;
      state = state.copyWith(
        stage: status == 'SETTLED' ? DeliveryStage.settled : DeliveryStage.rejected,
        errorMessage: status == 'SETTLED' ? null : 'Rejected by bank',
      );
      _ref.read(offlineWalletProvider.notifier).refresh();
    } else if (type == 'ble_relayed') {
      state = state.copyWith(blePeersRelayed: state.blePeersRelayed + 1);
    } else if (type == 'sms_sent_ack') {
      state = state.copyWith(smsSent: true, stage: DeliveryStage.smsSentBleActive);
    }
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }

  void reset() => state = const PaymentState();

  Future<void> startPayment({
    required String senderUpiId,
    required String receiverUpiId,
    required double amount,
    required FundingSource fundingSource,
    String? remarks,
  }) async {
    state = const PaymentState(stage: DeliveryStage.creatingPacket);

    int? lockExpiresAt;
    if (fundingSource == FundingSource.offlineWallet) {
      final available = _ref.read(availableOfflineSpendProvider);
      if (amount > available + 0.0001) {
        state = state.copyWith(
          stage: DeliveryStage.error,
          errorMessage: 'Insufficient Offline Wallet balance (available: ₹${available.toStringAsFixed(2)}).',
        );
        return;
      }
      lockExpiresAt = _ref.read(offlineWalletProvider).valueOrNull?.offlineLockExpiresAt;
    }

    final repo = _ref.read(packetRepositoryImplProvider);
    final createRes = await repo.createSignedPacket(
      senderUpiId: senderUpiId,
      receiverUpiId: receiverUpiId,
      amount: amount,
      fundingSource: fundingSource,
      offlineLockExpiresAt: lockExpiresAt,
      remarks: remarks,
    );

    final packet = createRes.when(
      success: (p) => p,
      failure: (f) {
        state = state.copyWith(stage: DeliveryStage.error, errorMessage: f.message);
        return null;
      },
    );
    if (packet == null) return;

    state = state.copyWith(packet: packet);

    // 1. Internet delivery
    final isOnline = await _ref.read(connectivityServiceProvider).isOnline;
    if (isOnline) {
      state = state.copyWith(stage: DeliveryStage.internetUploading);
      final uploadRes = await repo.uploadPacket(packet, route: DeliveryRoute.internet);
      final handled = uploadRes.when(
        success: (res) {
          if (res.isSettled) {
            state = state.copyWith(stage: DeliveryStage.settled);
          } else {
            state = state.copyWith(
              stage: DeliveryStage.rejected,
              errorMessage: res.reason ?? 'Rejected by bank',
            );
          }
          _ref.read(offlineWalletProvider.notifier).refresh();
          return true;
        },
        failure: (_) => false,
      );
      if (handled) return;
    }

    // ONLINE_BALANCE packets go by internet only
    if (fundingSource == FundingSource.onlineBalance) {
      state = state.copyWith(
        stage: DeliveryStage.error,
        errorMessage: 'Online Balance payments require internet. Switch to Offline Wallet for SMS/BLE fallback.',
      );
      return;
    }

    // 2. Cellular SMS fallback (same immutable packet)
    final native = _ref.read(nativeRelayBridgeProvider);
    final cfg = await native.getConfig();
    final gatewayPhone = (cfg['gatewayPhone'] as String?) ?? '';
    final cellular = await native.isCellularAvailable();

    if (cellular && gatewayPhone.isNotEmpty) {
      state = state.copyWith(stage: DeliveryStage.smsSending);
      final smsRes = await repo.sendViaSms(packet, gatewayPhone);
      smsRes.when(
        success: (_) {
          state = state.copyWith(stage: DeliveryStage.smsSentBleActive, smsSent: true);
        },
        failure: (_) {},
      );
    }

    // 3. Always start/keep BLE relay active until receipt arrives
    if (state.stage != DeliveryStage.smsSentBleActive) {
      state = state.copyWith(stage: DeliveryStage.bleRelaying);
    }
    await native.startForegroundService();
    await native.triggerUploadAndRelay();
  }
}

final paymentControllerProvider = StateNotifierProvider<PaymentController, PaymentState>(
  (ref) => PaymentController(ref),
);
