import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';

enum AuthFailureCode {
  invalidCredentials,
  emailNotConfirmed,
  invalidApiKey,
  rateLimited,
  networkError,
  notConfigured,
  sessionExpired,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, {this.diagnosticCode});

  final AuthFailureCode code;

  /// Non-secret status/error code for troubleshooting unexpected failures.
  final String? diagnosticCode;

  @override
  String toString() => 'AuthFailure($code, diagnosticCode: $diagnosticCode)';
}

class AuthUserSnapshot {
  const AuthUserSnapshot({required this.id, this.email});

  final String id;
  final String? email;
}

/// Abstract authentication contract so presentation & routing can be tested
/// deterministically without hitting live Supabase servers.
abstract class AuthService {
  bool get isConfigured;
  AuthUserSnapshot? get currentUser;
  Stream<AuthUserSnapshot?> get authStateChanges;

  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Production Supabase implementation using `supabase_flutter`.
class SupabaseAuthService implements AuthService {
  const SupabaseAuthService();

  SupabaseClient? get _client => SupabaseConfig.clientOrNull;

  @override
  bool get isConfigured => _client != null;

  @override
  AuthUserSnapshot? get currentUser {
    final session = _client?.auth.currentSession;
    final user = session?.user ?? _client?.auth.currentUser;
    if (session == null || user == null || session.isExpired) {
      return null;
    }
    return AuthUserSnapshot(id: user.id, email: user.email);
  }

  @override
  Stream<AuthUserSnapshot?> get authStateChanges {
    final client = _client;
    if (client == null) {
      return const Stream<AuthUserSnapshot?>.empty();
    }
    return client.auth.onAuthStateChange.map((authState) {
      final session = authState.session;
      final user = session?.user;
      if (session == null || user == null) {
        return null;
      }
      return AuthUserSnapshot(id: user.id, email: user.email);
    });
  }

  @override
  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      throw const AuthFailure(AuthFailureCode.notConfigured);
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user ?? response.session?.user;
      if (user == null) {
        throw const AuthFailure(AuthFailureCode.unknown);
      }
      return AuthUserSnapshot(id: user.id, email: user.email);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (err) {
      final msg = err.message.toLowerCase();
      final code = (err.code ?? err.statusCode ?? '').toLowerCase();

      if (msg.contains('email not confirmed') ||
          code == 'email_not_confirmed') {
        throw AuthFailure(
          AuthFailureCode.emailNotConfirmed,
          diagnosticCode: err.statusCode,
        );
      }
      if (msg.contains('invalid login credentials') ||
          msg.contains('invalid_credentials') ||
          code == 'invalid_credentials') {
        throw AuthFailure(
          AuthFailureCode.invalidCredentials,
          diagnosticCode: err.statusCode,
        );
      }
      if (msg.contains('invalid api key') ||
          msg.contains('no api key') ||
          msg.contains('apikey')) {
        throw AuthFailure(
          AuthFailureCode.invalidApiKey,
          diagnosticCode: err.statusCode,
        );
      }
      if (err.statusCode == '429' ||
          msg.contains('rate limit') ||
          msg.contains('too many requests') ||
          code == 'over_request_rate_limit') {
        throw AuthFailure(
          AuthFailureCode.rateLimited,
          diagnosticCode: err.statusCode,
        );
      }
      if (msg.contains('network') ||
          msg.contains('socket') ||
          msg.contains('timeout') ||
          msg.contains('failed host lookup') ||
          msg.contains('clientexception')) {
        throw AuthFailure(
          AuthFailureCode.networkError,
          diagnosticCode: err.statusCode,
        );
      }
      throw AuthFailure(
        AuthFailureCode.unknown,
        diagnosticCode:
            err.code ?? err.statusCode ?? err.runtimeType.toString(),
      );
    } on SocketException {
      throw const AuthFailure(AuthFailureCode.networkError);
    } on TimeoutException {
      throw const AuthFailure(AuthFailureCode.networkError);
    } on TlsException {
      throw const AuthFailure(AuthFailureCode.networkError);
    } on HttpException {
      throw const AuthFailure(AuthFailureCode.networkError);
    } catch (err) {
      final typeName = err.runtimeType.toString();
      final lower = err.toString().toLowerCase();
      if (typeName.contains('ClientException') ||
          lower.contains('socket') ||
          lower.contains('failed host lookup') ||
          lower.contains('connection')) {
        throw AuthFailure(
          AuthFailureCode.networkError,
          diagnosticCode: typeName,
        );
      }
      throw AuthFailure(AuthFailureCode.unknown, diagnosticCode: typeName);
    }
  }

  @override
  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    await client.auth.signOut();
  }
}
