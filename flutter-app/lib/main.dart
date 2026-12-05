import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'data/local/hive_boxes.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/core_providers.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveBoxes.init();
  runApp(const ProviderScope(child: UpiMeshApp()));
}

class UpiMeshApp extends ConsumerStatefulWidget {
  const UpiMeshApp({super.key});

  @override
  ConsumerState<UpiMeshApp> createState() => _UpiMeshAppState();
}

class _UpiMeshAppState extends ConsumerState<UpiMeshApp> {
  StreamSubscription<bool>? _reconnectSub;

  @override
  void initState() {
    super.initState();

    // Apply any previously-saved server address (see the login screen's
    // Settings icon) before anything else fires a network call.
    final savedBaseUrl = HiveBoxes.settings.get('server_base_url') as String?;
    if (savedBaseUrl != null && savedBaseUrl.isNotEmpty) {
      ref.read(dioClientProvider).setBaseUrl(savedBaseUrl);
    }

    // Auto-upload pending packets the moment connectivity comes back —
    // set up once, independent of which screen is visible.
    _reconnectSub = ref.read(connectivityServiceProvider).onConnectivityRestored.listen((_) {
      ref.read(packetRepositoryProvider).uploadAllPending();
    });

    // Also trigger immediately on startup if the device is already online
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
    return MaterialApp(
      title: 'UPI Offline Mesh',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _RootRouter(),
    );
  }
}

class _RootRouter extends ConsumerWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);

    if (auth.restoring) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isLoggedIn) {
      return const LoginScreen();
    }
    return const HomeShell();
  }
}
