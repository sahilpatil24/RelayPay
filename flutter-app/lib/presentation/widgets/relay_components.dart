import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../providers/payment_provider.dart';

class SimulatedMoneyBanner extends StatelessWidget {
  const SimulatedMoneyBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return Semantics(
      label: 'Simulated money environment notice',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: c.pendingAmber.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.pendingAmber.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.science_outlined, size: 18, color: c.pendingAmber),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Simulated Money — Demo network only, no real funds move.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RelayCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const RelayCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Card(
      child: Padding(padding: padding, child: child),
    );
    if (onTap == null) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      child: card,
    );
  }
}

class RelayButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outlined;

  const RelayButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: AppSpacing.sm)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );

    void handleTap() {
      HapticFeedback.lightImpact();
      onPressed?.call();
    }

    return SizedBox(
      width: double.infinity,
      child: outlined
          ? OutlinedButton(onPressed: loading || onPressed == null ? null : handleTap, child: child)
          : ElevatedButton(onPressed: loading || onPressed == null ? null : handleTap, child: child),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusPill({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class SkeletonLoader extends StatefulWidget {
  final double height;
  final double borderRadius;
  const SkeletonLoader({super.key, this.height = 72, this.borderRadius = 16});

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.75).animate(_ctrl),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: c.border,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: c.primary.withValues(alpha: 0.12),
              child: Icon(icon, size: 32, color: c.primary),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: AppSpacing.xl), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorStateView({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return EmptyStateView(
      icon: Icons.error_outline,
      title: 'Something went wrong',
      subtitle: message,
      action: onRetry == null
          ? null
          : RelayButton(label: 'Retry', icon: Icons.refresh, onPressed: onRetry),
    );
  }
}

/// Signature animated Internet -> SMS -> Mesh stage tracker.
class DeliveryTrackerWidget extends StatelessWidget {
  final DeliveryStage stage;
  final bool smsSent;
  final int blePeersRelayed;

  const DeliveryTrackerWidget({
    super.key,
    required this.stage,
    required this.smsSent,
    required this.blePeersRelayed,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final internetActive = stage == DeliveryStage.internetUploading || stage == DeliveryStage.settled;
    final internetDone = stage == DeliveryStage.settled;
    final smsActive = stage == DeliveryStage.smsSending || stage == DeliveryStage.smsSentBleActive || smsSent;
    final meshActive = stage == DeliveryStage.bleRelaying || stage == DeliveryStage.smsSentBleActive || blePeersRelayed > 0;

    return Semantics(
      label: 'Live delivery tracker: Internet, SMS, and BLE Mesh stages',
      child: RelayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Live Delivery Route', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                _StageNode(
                  icon: Icons.wifi_rounded,
                  label: 'Internet',
                  active: internetActive,
                  done: internetDone,
                  color: c.primary,
                ),
                _Connector(active: smsActive || meshActive, color: c.pendingAmber),
                _StageNode(
                  icon: Icons.sms_outlined,
                  label: smsSent ? 'SMS Sent' : 'SMS',
                  active: smsActive,
                  done: smsSent,
                  color: c.pendingAmber,
                ),
                _Connector(active: meshActive, color: c.meshTeal),
                _StageNode(
                  icon: Icons.bluetooth_searching_rounded,
                  label: blePeersRelayed > 0 ? 'Mesh ($blePeersRelayed)' : 'Mesh',
                  active: meshActive,
                  done: stage == DeliveryStage.settled && blePeersRelayed > 0,
                  color: c.meshTeal,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              _stageCaption(stage, smsSent, blePeersRelayed),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  String _stageCaption(DeliveryStage s, bool smsSent, int peers) {
    return switch (s) {
      DeliveryStage.creatingPacket => 'Encrypting & signing with Android Keystore...',
      DeliveryStage.internetUploading => 'Uploading directly to bank server...',
      DeliveryStage.smsSending => 'No internet — sending multipart SMS to gateway...',
      DeliveryStage.smsSentBleActive =>
        'SMS sent to gateway. Keeping BLE mesh active until signed receipt arrives...',
      DeliveryStage.bleRelaying =>
        'No signal — relaying over BLE to nearby devices ($peers relayed). Waiting for receipt...',
      DeliveryStage.settled => 'Verified bank-signed receipt received.',
      DeliveryStage.rejected => 'Bank-signed rejection receipt received.',
      DeliveryStage.error => 'Delivery paused — check permissions or connectivity.',
      DeliveryStage.idle => 'Ready to send.',
    };
  }
}

class _StageNode extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool done;
  final Color color;

  const _StageNode({
    required this.icon,
    required this.label,
    required this.active,
    required this.done,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    final bg = active ? color.withValues(alpha: 0.16) : c.border.withValues(alpha: 0.4);
    final fg = active ? color : c.textSecondary;
    return Expanded(
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: active ? color : c.border, width: active ? 2 : 1),
            ),
            child: Icon(done ? Icons.check_rounded : icon, color: fg),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  final bool active;
  final Color color;
  const _Connector({required this.active, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 24,
      height: 3,
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: active ? color : c.border,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
