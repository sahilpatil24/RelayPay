/// A minimal Result/Either type so repositories and use cases never throw
/// across layer boundaries. Keeps the domain layer free of try/catch at the
/// call site — callers pattern-match with `when`.
sealed class Result<T> {
  const Result();

  factory Result.success(T data) = Success<T>;
  factory Result.failure(AppFailure failure) = Failure<T>;

  R when<R>({
    required R Function(T data) success,
    required R Function(AppFailure failure) failure,
  }) {
    final self = this;
    if (self is Success<T>) return success(self.data);
    if (self is Failure<T>) return failure(self.failure);
    throw StateError('Unreachable');
  }

  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;
}

class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends Result<T> {
  final AppFailure failure;
  const Failure(this.failure);
}

/// Failure taxonomy mapped directly to the edge cases this app must survive.
enum FailureType {
  noInternet,
  bluetoothOff,
  permissionDenied,
  deviceDisconnected,
  connectionTimeout,
  packetCorrupted,
  unsupportedMtu,
  duplicatePacket,
  uploadFailed,
  invalidCredentials,
  conflict,
  notFound,
  serverError,
  securityKeyMismatch,
  insufficientOfflineBalance,
  expired,
  unknown,
}

class AppFailure implements Exception {
  final FailureType type;
  final String message;
  final Object? cause;

  const AppFailure(this.type, this.message, {this.cause});

  @override
  String toString() => 'AppFailure(${type.name}): $message';
}
