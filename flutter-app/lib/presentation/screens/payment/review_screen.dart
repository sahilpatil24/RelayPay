import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/payment_provider.dart';
import '../../widgets/relay_components.dart';
import 'delivery_tracker_screen.dart';

class ReviewScreen extends ConsumerWidget {
  final String receiverUpiId;
  final String receiverName;
  final double amount;
  final FundingSource fundingSource;
  final String? remarks;

  const ReviewScreen({
    super.key,
    required this.receiverUpiId,
    required this.receiverName,
    required this.amount,
    required this.fundingSource,
    this.remarks,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).session?.user;
    final c = context.relayColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Review Payment')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SimulatedMoneyBanner(),
              const SizedBox(height: AppSpacing.lg),
              RelayCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('To', style: Theme.of(context).textTheme.bodyMedium),
                    Text('$receiverName ($receiverUpiId)', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Amount (Simulated)', style: Theme.of(context).textTheme.bodyMedium),
                    Text(
                      '₹${amount.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontSize: 36,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    const Divider(height: AppSpacing.xxl),
                    _Row('Funding Source', fundingSource == FundingSource.offlineWallet ? 'Offline Wallet' : 'Online Balance'),
                    _Row(
                      'Allowed Routes',
                      fundingSource == FundingSource.offlineWallet
                          ? 'Internet → Multipart SMS → BLE Mesh'
                          : 'Internet Only',
                    ),
                    _Row('Signing', 'Android Keystore ECDSA P-256'),
                    _Row('Encryption', 'RSA-OAEP-256 + AES-256-GCM'),
                    if (remarks != null) _Row('Remarks', remarks!),
                  ],
                ),
              ),
              const Spacer(),
              RelayButton(
                label: 'Confirm & Sign Packet',
                icon: Icons.lock_outline,
                onPressed: user == null
                    ? null
                    : () {
                        ref.read(paymentControllerProvider.notifier).startPayment(
                              senderUpiId: user.upiId,
                              receiverUpiId: receiverUpiId,
                              amount: amount,
                              fundingSource: fundingSource,
                              remarks: remarks,
                            );
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => const DeliveryTrackerScreen()),
                        );
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Flexible(child: Text(value, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
