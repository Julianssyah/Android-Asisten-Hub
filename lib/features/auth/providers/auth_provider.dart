import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/auth_service.dart';

class AuthControllerState {
  const AuthControllerState({
    required this.user,
    this.isSubmitting = false,
    this.failureCode,
    this.failureDiagnosticCode,
    this.sessionExpiredNotice = false,
  });

  final AuthUserSnapshot? user;
  final bool isSubmitting;
  final AuthFailureCode? failureCode;
  final String? failureDiagnosticCode;
  final bool sessionExpiredNotice;

  bool get isAuthenticated => user != null;

  AuthControllerState copyWith({
    AuthUserSnapshot? user,
    bool clearUser = false,
    bool? isSubmitting,
    AuthFailureCode? failureCode,
    String? failureDiagnosticCode,
    bool clearFailure = false,
    bool? sessionExpiredNotice,
  }) {
    return AuthControllerState(
      user: clearUser ? null : (user ?? this.user),
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
      failureDiagnosticCode: clearFailure
          ? null
          : (failureDiagnosticCode ?? this.failureDiagnosticCode),
      sessionExpiredNotice: sessionExpiredNotice ?? this.sessionExpiredNotice,
    );
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  return const SupabaseAuthService();
});

class AuthController extends Notifier<AuthControllerState> {
  StreamSubscription<AuthUserSnapshot?>? _subscription;

  @override
  AuthControllerState build() {
    final service = ref.watch(authServiceProvider);
    _subscription?.cancel();
    _subscription = service.authStateChanges.listen(_onAuthUserChanged);
    ref.onDispose(() {
      _subscription?.cancel();
    });

    return AuthControllerState(user: service.currentUser);
  }

  void _onAuthUserChanged(AuthUserSnapshot? nextUser) {
    final wasAuthenticated = state.isAuthenticated;
    if (nextUser == null) {
      state = state.copyWith(
        clearUser: true,
        isSubmitting: false,
        sessionExpiredNotice: wasAuthenticated && !state.isSubmitting,
      );
      return;
    }

    state = state.copyWith(
      user: nextUser,
      isSubmitting: false,
      clearFailure: true,
      sessionExpiredNotice: false,
    );
  }

  Future<bool> signIn({required String email, required String password}) async {
    if (state.isSubmitting) return false;

    state = state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      sessionExpiredNotice: false,
    );

    try {
      final service = ref.read(authServiceProvider);
      final user = await service.signInWithPassword(
        email: email,
        password: password,
      );
      state = AuthControllerState(user: user);
      return true;
    } on AuthFailure catch (failure) {
      state = state.copyWith(
        isSubmitting: false,
        failureCode: failure.code,
        failureDiagnosticCode: failure.diagnosticCode,
      );
      return false;
    } catch (err) {
      state = state.copyWith(
        isSubmitting: false,
        failureCode: AuthFailureCode.unknown,
        failureDiagnosticCode: err.runtimeType.toString(),
      );
      return false;
    }
  }

  Future<bool> signOut() async {
    if (state.isSubmitting) return false;

    state = state.copyWith(
      isSubmitting: true,
      clearFailure: true,
      sessionExpiredNotice: false,
    );

    try {
      final service = ref.read(authServiceProvider);
      await service.signOut();
      state = const AuthControllerState(user: null);
      return true;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        failureCode: AuthFailureCode.unknown,
      );
      return false;
    }
  }

  void markSessionExpired() {
    state = const AuthControllerState(
      user: null,
      failureCode: AuthFailureCode.sessionExpired,
      sessionExpiredNotice: true,
    );
  }

  void clearFeedback() {
    if (state.failureCode != null || state.sessionExpiredNotice) {
      state = state.copyWith(clearFailure: true, sessionExpiredNotice: false);
    }
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthControllerState>(AuthController.new);
