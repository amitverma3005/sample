import 'package:equatable/equatable.dart';

/// Base sealed class representing all domain-level failures across the app.
///
/// Data sources and repositories translate raw exceptions (such as `DioException`,
/// `FormatException`, `WebSocketChannelException`, or platform permission errors)
/// into one of these typed failures so presentation BLoCs never couple to HTTP
/// or plugin internals.
sealed class AppFailure extends Equatable {
  const AppFailure({
    required this.message,
    this.code,
    this.isRetryable = true,
  });

  final String message;
  final String? code;
  final bool isRetryable;

  @override
  List<Object?> get props => [message, code, isRetryable];
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message =
        'No network connection. Check your connection and try again.',
    super.code = 'NETWORK_UNAVAILABLE',
    super.isRetryable = true,
  });
}

final class TimeoutFailure extends AppFailure {
  const TimeoutFailure({
    super.message = 'The request timed out before the server responded.',
    super.code = 'REQUEST_TIMEOUT',
    super.isRetryable = true,
  });
}

final class UnauthorizedFailure extends AppFailure {
  const UnauthorizedFailure({
    super.message = 'Session expired or invalid API credentials (HTTP 401).',
    super.code = 'UNAUTHORIZED',
    super.isRetryable = false,
  });
}

final class NotFoundFailure extends AppFailure {
  const NotFoundFailure({
    super.message = 'Requested resource was not found on the server (HTTP 404).',
    super.code = 'NOT_FOUND',
    super.isRetryable = false,
  });
}

final class ServerFailure extends AppFailure {
  const ServerFailure({
    required super.message,
    this.statusCode,
    super.code = 'SERVER_ERROR',
    super.isRetryable = true,
  });

  final int? statusCode;

  @override
  List<Object?> get props => [message, code, isRetryable, statusCode];
}

final class ParseFailure extends AppFailure {
  const ParseFailure({
    super.message = 'Received an unexpected or malformed payload from the server.',
    super.code = 'PARSE_ERROR',
    super.isRetryable = false,
  });
}

final class PaymentFailure extends AppFailure {
  const PaymentFailure({
    required super.message,
    required this.reason,
    super.code,
    super.isRetryable = true,
  });

  final PaymentFailureReason reason;

  @override
  List<Object?> get props => [message, code, isRetryable, reason];
}

enum PaymentFailureReason {
  cardDeclined,
  insufficientFunds,
  authenticationFailed,
  networkError,
  cancelled,
  unknown,
}

final class LocationFailure extends AppFailure {
  const LocationFailure({
    required super.message,
    super.code = 'LOCATION_ERROR',
    super.isRetryable = true,
  });
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({
    super.message = 'An unexpected error occurred.',
    super.code = 'UNKNOWN_ERROR',
    super.isRetryable = true,
  });
}
