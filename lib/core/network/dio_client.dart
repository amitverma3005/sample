import 'package:dio/dio.dart';

import '../../app/config/app_config.dart';
import '../error/app_failure.dart';
import 'demo_backend/demo_backend.dart';

/// Centralized REST API client backed by [Dio].
///
/// Responsibilities:
/// - Resolves base URL dynamically from [AppConfig] vs [DemoBackend].
/// - Attaches `Authorization` headers when API keys are configured.
/// - Implements bounded exponential retry for transient GET failures.
/// - Translates low-level [DioException] and parsing errors into typed
///   domain [AppFailure] values.
class DioClient {
  DioClient({
    required this._config,
    required this._demoBackend,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 3),
               receiveTimeout: const Duration(seconds: 3),
               sendTimeout: const Duration(seconds: 3),
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = effectiveBaseUrl;
          if (!_config.useDemoMode && _config.apiKey.isNotEmpty) {
            final token = _config.apiKey.startsWith('Bearer ')
                ? _config.apiKey
                : 'Bearer ${_config.apiKey}';
            options.headers['Authorization'] = token;
          }
          handler.next(options);
        },
      ),
    );
  }

  final AppConfig _config;
  final DemoBackend _demoBackend;
  final Dio _dio;

  String get effectiveBaseUrl =>
      _config.useDemoMode || _config.restBaseUrl.isEmpty
      ? _demoBackend.restBaseUrl
      : _config.restBaseUrl;

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    int maxRetries = 1,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return await _dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
        );
      } on DioException catch (error) {
        final canRetry =
            attempt < maxRetries &&
            (error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.receiveTimeout ||
                error.response?.statusCode == 503);
        if (!canRetry) {
          rethrow;
        }
        attempt++;
        await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
      }
    }
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? headers,
  }) {
    return _dio.post<dynamic>(
      path,
      data: data,
      options: headers != null ? Options(headers: headers) : null,
    );
  }

  Future<Response<dynamic>> patch(String path, {Object? data}) {
    return _dio.patch<dynamic>(path, data: data);
  }

  /// Maps raw [DioException] or format errors to domain [AppFailure].
  static AppFailure mapError(Object error) {
    if (error is AppFailure) return error;
    if (error is FormatException || error is TypeError) {
      return const ParseFailure();
    }
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          return const TimeoutFailure();
        case DioExceptionType.connectionError:
          return const NetworkFailure();
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          final serverMessage = _extractErrorMessage(error.response?.data);
          if (status == 401 || status == 403) {
            return UnauthorizedFailure(
              message:
                  serverMessage ??
                  'Unauthorized request (HTTP $status). Check your API token.',
            );
          }
          if (status == 404) {
            return NotFoundFailure(
              message: serverMessage ?? 'Endpoint not found (HTTP 404).',
            );
          }
          if (status == 402) {
            final declineCode = _extractErrorCode(error.response?.data);
            return PaymentFailure(
              message: serverMessage ?? 'Payment could not be authorized.',
              code: declineCode,
              reason: declineCode == 'insufficient_funds'
                  ? PaymentFailureReason.insufficientFunds
                  : PaymentFailureReason.cardDeclined,
            );
          }
          return ServerFailure(
            statusCode: status,
            message:
                serverMessage ?? 'Server returned HTTP ${status ?? 'error'}.',
          );
        case DioExceptionType.cancel:
          return const UnknownFailure(
            message: 'Request was cancelled.',
            code: 'REQUEST_CANCELLED',
          );
        case DioExceptionType.badCertificate:
        case DioExceptionType.unknown:
          return NetworkFailure(
            message:
                error.message ?? 'Network communication error. Please retry.',
          );
      }
    }
    return UnknownFailure(message: error.toString());
  }

  static String? _extractErrorMessage(dynamic body) {
    if (body is Map<String, dynamic>) {
      final err = body['error'];
      if (err is Map<String, dynamic> && err['message'] is String) {
        return err['message'] as String;
      }
      if (body['message'] is String) return body['message'] as String;
    }
    return null;
  }

  static String? _extractErrorCode(dynamic body) {
    if (body is Map<String, dynamic>) {
      final err = body['error'];
      if (err is Map<String, dynamic>) {
        return (err['decline_code'] ?? err['code']) as String?;
      }
    }
    return null;
  }
}
