import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/env_config.dart';
import '../config/supabase_config.dart';

/// Typed API/domain exception preserving backend error codes from both
/// `/api/v1/*` (`INSUFFICIENT_BALANCE`, `AI_RATE_LIMIT`, etc.) and
/// PostgreSQL RPCs (`SALDO_TIDAK_CUKUP`, `AKUN_TIDAK_VALID`, etc.).
class AppApiException implements Exception {
  const AppApiException({
    required this.errorCode,
    required this.message,
    this.statusCode,
    this.extra = const <String, dynamic>{},
  });

  final String errorCode;
  final String message;
  final int? statusCode;
  final Map<String, dynamic> extra;

  bool get isUnauthorized =>
      statusCode == 401 ||
      errorCode == 'UNAUTHORIZED' ||
      errorCode == 'TIDAK_TERAUTENTIKASI';

  bool get isRateLimited => statusCode == 429 || errorCode == 'AI_RATE_LIMIT';

  bool get isInsufficientBalance =>
      errorCode == 'INSUFFICIENT_BALANCE' || errorCode == 'SALDO_TIDAK_CUKUP';

  @override
  String toString() =>
      'AppApiException(statusCode: $statusCode, errorCode: $errorCode)';
}

/// Callback returning the current Supabase JWT access token if logged in.
typedef AccessTokenReader = String? Function();

/// HTTP client for Unified API (`/api/v1/*`) on Vercel Serverless Functions.
///
/// Automatically attaches `Authorization: Bearer <jwt>` without logging tokens
/// or sensitive financial payloads.
class ApiClient {
  ApiClient({
    required EnvConfig envConfig,
    AccessTokenReader? accessTokenReader,
    this._onUnauthorized,
    Dio? dio,
  }) : _envConfig = envConfig,
       _accessTokenReader = accessTokenReader ?? _defaultAccessTokenReader,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: envConfig.vercelApiUrl,
               connectTimeout: const Duration(seconds: 20),
               receiveTimeout: const Duration(seconds: 60),
               sendTimeout: const Duration(seconds: 45),
               headers: const <String, dynamic>{
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _accessTokenReader();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  final EnvConfig _envConfig;
  final AccessTokenReader _accessTokenReader;
  final VoidCallback? _onUnauthorized;
  final Dio _dio;

  static String? _defaultAccessTokenReader() {
    return SupabaseConfig.clientOrNull?.auth.currentSession?.accessToken;
  }

  void _ensureApiConfigured() {
    if (!_envConfig.isApiConfigured) {
      throw const AppApiException(
        errorCode: 'API_NOT_CONFIGURED',
        message: 'VERCEL_API_URL belum dikonfigurasi.',
      );
    }
  }

  Future<dynamic> _execute(Future<Response<dynamic>> Function() request) async {
    _ensureApiConfigured();
    try {
      final response = await request();
      return unwrapEnvelope(response.data, statusCode: response.statusCode);
    } on DioException catch (err) {
      final mapped = mapDioException(err);
      if (mapped.isUnauthorized) _onUnauthorized?.call();
      throw mapped;
    } on AppApiException catch (err) {
      if (err.isUnauthorized) _onUnauthorized?.call();
      rethrow;
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) {
    return _execute(
      () => _dio.get<dynamic>(path, queryParameters: queryParameters),
    );
  }

  Future<dynamic> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _execute(
      () => _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
      ),
    );
  }

  Future<dynamic> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) {
    return _execute(
      () => _dio.patch<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
      ),
    );
  }

  Future<dynamic> delete(String path, {Map<String, dynamic>? queryParameters}) {
    return _execute(
      () => _dio.delete<dynamic>(path, queryParameters: queryParameters),
    );
  }

  /// Unwraps `{ ok: true, data: ... }` or throws [AppApiException] when
  /// `{ ok: false, error, message }` is returned.
  static dynamic unwrapEnvelope(dynamic rawBody, {int? statusCode}) {
    if (rawBody is Map<String, dynamic>) {
      if (rawBody['ok'] == true) {
        return rawBody['data'];
      }
      if (rawBody['ok'] == false || rawBody.containsKey('error')) {
        final extra = Map<String, dynamic>.from(rawBody)
          ..remove('ok')
          ..remove('error')
          ..remove('message');
        throw AppApiException(
          statusCode: statusCode,
          errorCode: (rawBody['error'] as String?) ?? 'UNKNOWN_ERROR',
          message:
              (rawBody['message'] as String?) ??
              'Permintaan gagal diproses oleh server.',
          extra: extra,
        );
      }
    }
    return rawBody;
  }

  static AppApiException mapDioException(DioException err) {
    final statusCode = err.response?.statusCode;
    final body = err.response?.data;

    if (body is Map<String, dynamic>) {
      final extra = Map<String, dynamic>.from(body)
        ..remove('ok')
        ..remove('error')
        ..remove('message');
      final errorCode =
          (body['error'] as String?) ?? _statusFallbackCode(statusCode);
      final message =
          (body['message'] as String?) ?? _statusFallbackMessage(statusCode);
      return AppApiException(
        statusCode: statusCode,
        errorCode: errorCode,
        message: message,
        extra: extra,
      );
    }

    switch (err.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const AppApiException(
          errorCode: 'NETWORK_TIMEOUT',
          message: 'Koneksi ke server habis waktu. Silakan coba lagi.',
        );
      case DioExceptionType.connectionError:
        return const AppApiException(
          errorCode: 'NETWORK_OFFLINE',
          message: 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        );
      default:
        return AppApiException(
          statusCode: statusCode,
          errorCode: _statusFallbackCode(statusCode),
          message: _statusFallbackMessage(statusCode),
        );
    }
  }

  static String _statusFallbackCode(int? statusCode) {
    return switch (statusCode) {
      400 => 'INVALID_INPUT',
      401 => 'UNAUTHORIZED',
      403 => 'FORBIDDEN',
      404 => 'NOT_FOUND',
      409 => 'CONFLICT',
      413 => 'PAYLOAD_TOO_LARGE',
      429 => 'AI_RATE_LIMIT',
      _ =>
        statusCode != null && statusCode >= 500
            ? 'INTERNAL_SERVER_ERROR'
            : 'NETWORK_ERROR',
    };
  }

  static String _statusFallbackMessage(int? statusCode) {
    return switch (statusCode) {
      401 => 'Sesi login tidak valid atau kedaluwarsa. Silakan login ulang.',
      403 => 'Akses ditolak oleh server.',
      413 => 'Ukuran file melebihi batas server.',
      429 => 'Batas permintaan tercapai. Silakan tunggu sebentar.',
      _ =>
        statusCode != null && statusCode >= 500
            ? 'Terjadi gangguan pada server. Silakan coba lagi.'
            : 'Gagal berkomunikasi dengan server.',
    };
  }
}
