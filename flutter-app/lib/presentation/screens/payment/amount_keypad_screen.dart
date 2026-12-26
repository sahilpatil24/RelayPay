import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/offline_wallet_provider.dart';
import '../../widgets/relay_components.dart';
import 'review_screen.dart';

class AmountKeypadScreen extends ConsumerStatefulWidget {
  final String receiverUpiId;
  final String receiverName;

  const AmountKeypadScreen({
    super.key,
    required this.receiverUpiId,
    required this.receiverName,
  });

  @override
  ConsumerState<AmountKeypadScreen> createState() => _AmountKeypadScreenState();
}

class _AmountKeypadScreenState extends ConsumerState<AmountKeypadScreen> {
  String _amountText = '0';
  FundingSource _source = FundingSource.offlineWallet;
  final _remarksController = TextEditingController();

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountText) ?? 0.0;

  void _onKey(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (key == '⌫') {
        _amountText = _amountText.length <= 1 ? '0' : _amountText.substring(0, _amountText.length - 1);
      } else if (key == '.') {
        if (!_amountText.contains('.')) _amountText = '$_amountText.';
      } else {
        if (_amountText == '0') {
          _amountText = key;
        } else if (_amountText.contains('.') && _amountText.split('.')[1].length >= 2) {
          return;
        } else if (_amountText.length < 8) {
          _amountText = '$_amountText$key';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final offlineAvailable = ref.watch(availableOfflineSpendProvider);
    final overspent = _source == FundingSource.offlineWallet && _amount > offlineAvailable + 0.0001;
    final canProceed = _amount > 0 && !overspent;

    return Scaffold(
      appBar: AppBar(title: Text('Pay ${widget.receiverName}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: [
              const SimulatedMoneyBanner(),
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<FundingSource>(
                segments: const [
                  ButtonSegment(value: FundingSource.offlineWallet, label: Text('Offline Wallet'), icon: Icon(Icons.lock_outline)),
                  ButtonSegment(value: FundingSource.onlineBalance, label: Text('Online Only'), icon: Icon(Icons.wifi)),
                ],
                selected: {_source},
                onSelectionChanged: (s) => setState(() => _source = s.first),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_source == FundingSource.offlineWallet)
                Text(
                  'Available Offline Wallet: ₹${offlineAvailable.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: overspent ? c.danger : c.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              const Spacer(),
              Text(
                '₹$_amountText',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 44,
                      color: overspent ? c.danger : c.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              if (overspent)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Exceeds locked Offline Wallet balance — overspending blocked.',
                    style: TextStyle(color: c.danger, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _remarksController,
                decoration: const InputDecoration(hintText: 'Add a note (optional)'),
              ),
              const Spacer(),
              _NumericKeypad(onKey: _onKey),
              const SizedBox(height: AppSpacing.md),
              RelayButton(
                label: 'Review Payment',
                onPressed: canProceed
                    ? () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ReviewScreen(
                              receiverUpiId: widget.receiverUpiId,
                              receiverName: widget.receiverName,
                              amount: _amount,
                              fundingSource: _source,
                              remarks: _remarksController.text.trim().isEmpty
                                  ? null
                                  : _remarksController.text.trim(),
                            ),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  final void Function(String) onKey;
  const _NumericKeypad({required this.onKey});

  @override
  Widget build(BuildContext context) {
    const keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', '⌫'],
    ];
    return Column(
      children: keys
          .map(
            (row) => Row(
              children: row
                  .map(
                    (k) => Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => onKey(k),
                        child: Container(
                          height: 54,
                          alignment: Alignment.center,
                          child: Text(
                            k,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          )
          .toList(),
    );
  }
}
