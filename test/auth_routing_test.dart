import 'dart:async';

import 'package:asisten_pribadi/core/routing/app_router.dart';
import 'package:asisten_pribadi/data/services/auth_service.dart';
import 'package:asisten_pribadi/features/auth/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthService implements AuthService {
  _FakeAuthService({AuthUserSnapshot? initialUser})
    : _currentUser = initialUser;

  final StreamController<AuthUserSnapshot?> _controller =
      StreamController<AuthUserSnapshot?>.broadcast();

  AuthUserSnapshot? _currentUser;
  int signInCalls = 0;
  int signOutCalls = 0;
  Completer<AuthUserSnapshot>? pendingSignIn;
  AuthFailureCode? nextFailure;

  @override
  bool get isConfigured => true;

  @override
  AuthUserSnapshot? get currentUser => _currentUser;

  @override
  Stream<AuthUserSnapshot?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUserSnapshot> signInWithPassword({
    required String email,
    required String password,
  }) async {
    signInCalls += 1;
    if (pendingSignIn != null) {
      final result = await pendingSignIn!.future;
      _currentUser = result;
      return result;
    }
    if (nextFailure != null) {
      throw AuthFailure(nextFailure!);
    }
    final user = AuthUserSnapshot(id: 'user-1', email: email);
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    signOutCalls += 1;
    _currentUser = null;
    _controller.add(null);
  }

  void emitExternalSessionChange(AuthUserSnapshot? user) {
    _currentUser = user;
    _controller.add(user);
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  group('resolveAuthRedirect', () {
    test('redirects unauthenticated users from private routes to /login', () {
      expect(
        resolveAuthRedirect(
          isAuthenticated: false,
          matchedLocation: AppRoutes.dashboard,
        ),
        AppRoutes.login,
      );
      expect(
        resolveAuthRedirect(
          isAuthenticated: false,
          matchedLocation: AppRoutes.finance,
        ),
        AppRoutes.login,
      );
      expect(
        resolveAuthRedirect(
          isAuthenticated: false,
          matchedLocation: AppRoutes.settings,
        ),
        AppRoutes.login,
      );
      expect(
        resolveAuthRedirect(
          isAuthenticated: false,
          matchedLocation: AppRoutes.login,
        ),
        isNull,
      );
    });

    test('redirects authenticated users away from /login to /dashboard', () {
      expect(
        resolveAuthRedirect(
          isAuthenticated: true,
          matchedLocation: AppRoutes.login,
        ),
        AppRoutes.dashboard,
      );
      expect(
        resolveAuthRedirect(
          isAuthenticated: true,
          matchedLocation: AppRoutes.dashboard,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          isAuthenticated: true,
          matchedLocation: AppRoutes.settings,
        ),
        isNull,
      );
    });
  });

  group('AuthController', () {
    test('restores existing session on build', () async {
      final service = _FakeAuthService(
        initialUser: const AuthUserSnapshot(
          id: 'u-1',
          email: 'owner@example.com',
        ),
      );
      addTearDown(service.dispose);

      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final state = container.read(authControllerProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.user?.email, 'owner@example.com');
    });

    test('prevents double submit while sign-in is in flight', () async {
      final service = _FakeAuthService()
        ..pendingSignIn = Completer<AuthUserSnapshot>();
      addTearDown(service.dispose);

      final container = ProviderContainer(
        overrides: [authServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final controller = container.read(authControllerProvider.notifier);
      final first = controller.signIn(
        email: 'owner@example.com',
        password: 'password123',
      );
      final second = await controller.signIn(
        email: 'owner@example.com',
        password: 'password123',
      );

      expect(second, isFalse);
      expect(service.signInCalls, 1);

      service.pendingSignIn!.complete(
        const AuthUserSnapshot(id: 'u-1', email: 'owner@example.com'),
      );
      expect(await first, isTrue);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
    });

    test(
      'maps invalid credentials and clears session on expiry & signOut',
      () async {
        final service = _FakeAuthService()
          ..nextFailure = AuthFailureCode.invalidCredentials;
        addTearDown(service.dispose);

        final container = ProviderContainer(
          overrides: [authServiceProvider.overrideWithValue(service)],
        );
        addTearDown(container.dispose);

        final controller = container.read(authControllerProvider.notifier);
        final ok = await controller.signIn(
          email: 'owner@example.com',
          password: 'wrong-password',
        );
        expect(ok, isFalse);
        expect(
          container.read(authControllerProvider).failureCode,
          AuthFailureCode.invalidCredentials,
        );

        service.nextFailure = null;
        expect(
          await controller.signIn(
            email: 'owner@example.com',
            password: 'correct-password',
          ),
          isTrue,
        );

        service.emitExternalSessionChange(null);
        await Future<void>.delayed(Duration.zero);
        final expiredState = container.read(authControllerProvider);
        expect(expiredState.isAuthenticated, isFalse);
        expect(expiredState.sessionExpiredNotice, isTrue);

        expect(await controller.signOut(), isTrue);
        expect(service.signOutCalls, 1);
      },
    );
  });
}
