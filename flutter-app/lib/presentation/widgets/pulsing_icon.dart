import 'package:flutter/material.dart';

/// A gently pulsing icon in an expanding/fading ring — the visual language
/// for "actively scanning, not stuck" used on both the sender's peer-search
/// screen and the receiver's waiting screen. Self-contained so it can drop
/// into any screen without that screen needing its own AnimationController.
class PulsingIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;

  const PulsingIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });

  @override
  State<PulsingIcon> createState() => _PulsingIconState();
}

class _PulsingIconState extends State<PulsingIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ringSize = widget.size * 2.6;
    return SizedBox(
      width: ringSize,
      height: ringSize,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              _ring(_controller.value),
              _ring((_controller.value + 0.5) % 1.0),
              Icon(widget.icon, color: widget.color, size: widget.size),
            ],
          );
        },
      ),
    );
  }

  // Two rings offset by half a cycle so a new one starts expanding just as
  // the other fades out — a continuous "pulse," not a single blink.
  Widget _ring(double t) {
    final ringSize = widget.size * 2.6;
    final scale = 0.3 + (t * 0.7);
    final opacity = (1.0 - t).clamp(0.0, 1.0);
    return Opacity(
      opacity: opacity * 0.5,
      child: Container(
        width: ringSize * scale,
        height: ringSize * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: widget.color, width: 2),
        ),
      ),
    );
  }
}