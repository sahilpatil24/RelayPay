import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/connectivity_service.dart';
import '../../core/network/dio_client.dart';
import '../../core/permissions/permission_service.dart';
import '../../data/crypto/hybrid_crypto_service.dart';
import '../../data/datasources/local/auth_local_datasource.dart';
import '../../data/datasources/remote/auth_remote_datasource.dart';
import '../../data/datasources/remote/bridge_remote_datasource.dart';
import '../../data/datasources/remote/ledger_remote_datasource.dart';
import '../../data/datasources/remote/user_remote_datasource.dart';
import '../../data/native/native_relay_bridge.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/ledger_repository_impl.dart';
import '../../data/repositories/packet_repository_impl.dart';
import '../../data/repositories/user_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/ledger_repository.dart';
import '../../domain/repositories/packet_repository.dart';
import '../../domain/repositories/user_repository.dart';

final dioClientProvider = Provider<DioClient>((ref) => DioClient());
final connectivityServiceProvider = Provider<ConnectivityService>((ref) => ConnectivityService());
final permissionServiceProvider = Provider<PermissionService>((ref) => PermissionService());
final cryptoServiceProvider = Provider<HybridCryptoService>((ref) => HybridCryptoService());
final nativeRelayBridgeProvider = Provider<NativeRelayBridge>((ref) => NativeRelayBridge());

final authRemoteDataSourceProvider =
    Provider((ref) => AuthRemoteDataSource(ref.watch(dioClientProvider)));
final authLocalDataSourceProvider = Provider((ref) => AuthLocalDataSource());
final userRemoteDataSourceProvider =
    Provider((ref) => UserRemoteDataSource(ref.watch(dioClientProvider)));
final bridgeRemoteDataSourceProvider =
    Provider((ref) => BridgeRemoteDataSource(ref.watch(dioClientProvider)));
final ledgerRemoteDataSourceProvider =
    Provider((ref) => LedgerRemoteDataSource(ref.watch(dioClientProvider)));

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepositoryImpl(
      ref.watch(authRemoteDataSourceProvider),
      ref.watch(authLocalDataSourceProvider),
      ref.watch(dioClientProvider),
    ));

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepositoryImpl(ref.watch(userRemoteDataSourceProvider), ref.watch(dioClientProvider)),
);

final packetRepositoryImplProvider = Provider<PacketRepositoryImpl>((ref) {
  final repo = PacketRepositoryImpl(
    ref.watch(bridgeRemoteDataSourceProvider),
    ref.watch(authRemoteDataSourceProvider),
    ref.watch(cryptoServiceProvider),
    ref.watch(dioClientProvider),
    ref.watch(nativeRelayBridgeProvider),
  );
  ref.onDispose(() => repo.dispose());
  return repo;
});

final packetRepositoryProvider =
    Provider<PacketRepository>((ref) => ref.watch(packetRepositoryImplProvider));

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) => LedgerRepositoryImpl(
      ref.watch(ledgerRemoteDataSourceProvider),
      ref.watch(authRepositoryProvider),
      ref.watch(dioClientProvider),
    ));
