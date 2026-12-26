import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/local/hive_boxes.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/relay_components.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _slides = [
    (
      icon: Icons.bolt_rounded,
      title: 'Pay Even With Zero Signal',
      body: 'Relay Pay automatically routes payments over Internet, falls back to multipart SMS via a Gateway phone, or relays across nearby BLE devices.',
    ),
    (
      icon: Icons.verified_user_rounded,
      title: 'Hardware-Signed & Private',
      body: 'Every packet is encrypted for the bank and signed once with your Android Keystore ECDSA P-256 key. No UPI IDs or amounts travel in cleartext.',
    ),
    (
      icon: Icons.science_outlined,
      title: 'Simulated Money Environment',
      body: 'Relay Pay is a simulated payment network for resilience testing and demos. No real bank accounts or real money are involved.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await HiveBoxes.settings.put('onboarding_done', true);
    ref.read(onboardingCompleteProvider.notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.relayColors;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            children: [
              const SimulatedMoneyBanner(),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) {
                    final s = _slides[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 44,
                          backgroundColor: c.primary.withValues(alpha: 0.12),
                          child: Icon(s.icon, size: 44, color: c.primary),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        Text(s.title, style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        Text(s.body, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _page == i ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _page == i ? c.primary : c.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              RelayButton(
                label: _page == _slides.length - 1 ? 'Get Started' : 'Continue',
                onPressed: () {
                  if (_page == _slides.length - 1) {
                    _finish();
                  } else {
                    _controller.nextPage(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
