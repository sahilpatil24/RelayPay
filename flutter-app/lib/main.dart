import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'data/local/hive_boxes.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/core_providers.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/home_shell.dart';
import 'presentation/screens/onboarding/onboarding_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveBoxes.init();
  runApp(const ProviderScope(child: RelayPayApp()));
}

class RelayPayApp extends ConsumerStatefulWidget {
  const RelayPayApp({super.key});

  @override
  ConsumerState<RelayPayApp> createState() => _RelayPayAppState();
}

class _RelayPayAppState extends ConsumerState<RelayPayApp> {
  StreamSubscription<bool>? _reconnectSub;

  @override
  void initState() {
    super.initState();

    final savedBaseUrl = HiveBoxes.settings.get('server_base_url') as String?;
    if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
      ref.read(dioClientProvider).setBaseUrl(savedBaseUrl);
      ref.read(nativeRelayBridgeProvider).setConfig(baseUrl: savedBaseUrl);
    }

    _reconnectSub = ref.read(connectivityServiceProvider).onConnectivityRestored.listen((_) {
      ref.read(packetRepositoryProvider).uploadAllPending();
    });

    ref.read(connectivityServiceProvider).isOnline.then((online) {
      if (online) {
        ref.read(packetRepositoryProvider).uploadAllPending();
      }
    });
  }

  @override
  void dispose() {
    _reconnectSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp(
      title: 'Relay Pay',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const _RootRouter(),
    );
  }
}

class _RootRouter extends ConsumerWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboardingDone = ref.watch(onboardingCompleteProvider);
    if (!onboardingDone) {
      return const OnboardingScreen();
    }

    final auth = ref.watch(authControllerProvider);
    if (auth.restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isLoggedIn) {
      return const LoginScreen();
    }

    // Ensure foreground service & offline keys are primed once logged in
    Future.microtask(() async {
      await ref.read(nativeRelayBridgeProvider).startForegroundService();
      await ref.read(packetRepositoryImplProvider).primePublicKeyAndCert();
    });

    return const HomeShell();
  }
}
