import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/app_user.dart';
import '../../../domain/repositories/ble_transport.dart';
import '../../providers/auth_provider.dart';
import '../../providers/payment_provider.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  final AppUser receiver;
  const PaymentScreen({super.key, required this.receiver});

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _remarksController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(paymentControllerProvider);
    final sender = ref.watch(authControllerProvider).session?.user;

    ref.listen(paymentControllerProvider, (previous, next) {
      if (next.step == PaymentStep.error && next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!), backgroundColor: AppColors.danger),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Send payment')),
      body: SafeArea(
        child: switch (state.step) {
          PaymentStep.idle || PaymentStep.error => _buildForm(sender),
          // PaymentStep.checkingPermissions || PaymentStep.creatingPacket => _buildLoading('Preparing encrypted packet…'),
          // PaymentStep.scanning => _buildPeerList(state),
          // PaymentStep.connecting => _buildLoading('Connecting to device…'),
          // PaymentStep.sending => _buildLoading('Sending encrypted packet…'),
          // PaymentStep.success => _buildSuccess(),
          // // TODO: Handle this case.
          // PaymentStep.uploadingDirectly => throw UnimplementedError(),
          PaymentStep.checkingPermissions || PaymentStep.creatingPacket => _buildLoading('Preparing encrypted packet…'),
          PaymentStep.uploadingDirectly => _buildLoading('You\'re online — sending straight to the bank…'),
          PaymentStep.scanning => _buildPeerList(state),
          PaymentStep.connecting => _buildLoading('Connecting to device…'),
          PaymentStep.sending => _buildLoading('Sending encrypted packet…'),
          PaymentStep.success => _buildSuccess(),

        },
      ),
    );
  }

  Widget _buildForm(AppUser? sender) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.primary.withOpacity(0.12),
                      child: Text(
                        widget.receiver.name.isNotEmpty ? widget.receiver.name[0].toUpperCase() : '?',
                        style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.receiver.name, style: Theme.of(context).textTheme.titleMedium),
                          Text(widget.receiver.upiId, style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)', prefixIcon: Icon(Icons.currency_rupee_rounded)),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Enter an amount';
                final parsed = double.tryParse(v);
                if (parsed == null || parsed <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _remarksController,
              decoration: const InputDecoration(labelText: 'Remarks (optional)', prefixIcon: Icon(Icons.notes_rounded)),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: sender == null
                    ? null
                    : () {
                        if (!_formKey.currentState!.validate()) return;
                        ref.read(paymentControllerProvider.notifier).startPayment(
                              senderUpiId: sender.upiId,
                              receiverUpiId: widget.receiver.upiId,
                              amount: double.parse(_amountController.text),
                              remarks: _remarksController.text.trim().isEmpty ? null : _remarksController.text.trim(),
                            );
                      },
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading(String label) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildPeerList(PaymentState state) {
    return Column(
      children: [
        const SizedBox(height: 12),
        const Icon(Icons.bluetooth_searching_rounded, size: 40, color: AppColors.primary),
        const SizedBox(height: 8),
        Text('Searching for ${widget.receiver.name}\'s device…', style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 16),
        Expanded(
          child: state.discoveredPeers.isEmpty
              ? const Center(child: Text('No nearby devices found yet.'))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: state.discoveredPeers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final peer = state.discoveredPeers[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.smartphone_rounded, color: AppColors.primary),
                        title: Text(peer.name?.isNotEmpty == true ? peer.name! : peer.deviceId),
                        subtitle: Text('Signal: ${peer.rssi} dBm'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => ref.read(paymentControllerProvider.notifier).sendToPeer(peer),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton(
            onPressed: () => ref.read(paymentControllerProvider.notifier).reset(),
            child: const Text('Cancel'),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccess() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 56),
            const SizedBox(height: 16),
            Text('Packet sent', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              // 'Your encrypted payment packet was delivered over Bluetooth. '
              // 'It will reach the bank once any device holding it gets internet access.',
              'Your encrypted payment packet was delivered to the bank.. '
              'The payment will be/is processed.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
