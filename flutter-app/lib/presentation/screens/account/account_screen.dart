import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/ledger_transaction.dart';
import '../../providers/auth_provider.dart';
import '../../providers/ledger_provider.dart';

/// My Account — balance and real settled-transaction history for the
/// logged-in user, gated behind re-entering their password. This is
/// different from the History tab: History shows local BLE/upload packet
/// STATUS (pending/sent/failed); this shows the actual bank LEDGER (money
/// that has genuinely settled, pulled from the backend).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _passwordController = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountLedgerControllerProvider);
    final user = ref.watch(authControllerProvider).session?.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Account'),
        actions: [
          if (state.lockState == AccountLockState.unlocked)
            IconButton(
              icon: const Icon(Icons.lock_outline_rounded),
              tooltip: 'Lock',
              onPressed: () {
                ref.read(accountLedgerControllerProvider.notifier).lock();
                _passwordController.clear();
              },
            ),
        ],
      ),
      body: SafeArea(
        child: switch (state.lockState) {
          AccountLockState.locked => _buildLocked(context, state, user?.name),
          AccountLockState.verifying => const Center(child: CircularProgressIndicator()),
          AccountLockState.unlocked => _buildUnlocked(context, state, user?.upiId),
        },
      ),
    );
  }

  Widget _buildLocked(BuildContext context, AccountLedgerState state, String? userName) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: const Icon(Icons.lock_outline_rounded, color: AppColors.primary, size: 26),
            ),
            const SizedBox(height: 20),
            Text('Confirm your password', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'For your security, re-enter your password to view balance and transaction history.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _passwordController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (state.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(state.errorMessage!, style: const TextStyle(color: AppColors.danger, fontSize: 13)),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(onPressed: _submit, child: const Text('Unlock')),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    if (_passwordController.text.isEmpty) return;
    ref.read(accountLedgerControllerProvider.notifier).unlock(_passwordController.text);
  }

  Widget _buildUnlocked(BuildContext context, AccountLedgerState state, String? myUpiId) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Current balance', style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 6),
                Text(
                  '₹${state.balance?.toStringAsFixed(2) ?? '—'}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 32),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('Transaction history', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        if (state.transactions.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('No settled transactions yet.')),
          )
        else
          ...state.transactions.map((tx) => _TransactionTile(transaction: tx, myUpiId: myUpiId)),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final LedgerTransaction transaction;
  final String? myUpiId;

  const _TransactionTile({required this.transaction, required this.myUpiId});

  @override
  Widget build(BuildContext context) {
    final isSent = myUpiId != null && transaction.isSentBy(myUpiId!);
    final counterparty = isSent ? transaction.receiverUpiId : transaction.senderUpiId;
    final color = isSent ? AppColors.danger : AppColors.success;
    final sign = isSent ? '−' : '+';
    final dateLabel = DateFormat('MMM d, h:mm a').format(transaction.settledAt.toLocal());

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
          child: Icon(
            isSent ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            color: color,
            size: 18,
          ),
        ),
        title: Text(isSent ? 'Sent to $counterparty' : 'Received from $counterparty'),
        subtitle: Text(
          transaction.remarks != null && transaction.remarks!.isNotEmpty
              ? '$dateLabel · ${transaction.remarks}'
              : dateLabel,
        ),
        trailing: Text(
          '$sign₹${transaction.amount.toStringAsFixed(2)}',
          style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
  }
}
