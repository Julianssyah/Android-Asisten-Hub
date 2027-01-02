import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/l10n/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/receipt_scan_model.dart';
import '../../../data/repositories/receipt_repository.dart';
import '../../../data/services/receipt_image_service.dart';
import 'finance_providers.dart';

final receiptRepositoryProvider = Provider<ReceiptRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiReceiptRepository(apiClient);
});

final receiptImageServiceProvider = Provider<ReceiptImageService>((ref) {
  return DeviceReceiptImageService();
});

/// Manages the AI Scan Struk cooldown lock (`SharedPreferences` persistence +
/// live 1-second UI countdown + backend lock status sync).
class AiRateLimitNotifier extends Notifier<AiRateLimitLockState> {
  Timer? _countdownTimer;

  @override
  AiRateLimitLockState build() {
    ref.onDispose(() {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    });

    final prefs = ref.watch(sharedPreferencesProvider);
    final storedUnlock = prefs?.getString(StorageKeys.scanUnlockAt);
    if (storedUnlock == null || storedUnlock.trim().isEmpty) {
      return AiRateLimitLockState.unlocked;
    }

    final restored = AiRateLimitLockState.fromStoredUnlockAt(storedUnlock);
    if (!restored.locked) {
      prefs?.remove(StorageKeys.scanUnlockAt);
      return AiRateLimitLockState.unlocked;
    }

    _scheduleTicker();
    return restored;
  }

  void _scheduleTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!ref.mounted) return;
      final nowUtc = DateTime.now().toUtc();
      final remaining = state.remainingSecondsAt(nowUtc);
      if (remaining <= 0) {
        clearLocalLock();
      } else {
        state = AiRateLimitLockState(
          locked: true,
          limitType: state.limitType,
          unlockAtIso: state.unlockAtIso,
          unlockAtUtc: state.unlockAtUtc,
          retryAfterSeconds: remaining,
          message: state.message,
        );
      }
    });
  }

  Future<void> clearLocalLock() async {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    state = AiRateLimitLockState.unlocked;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.remove(StorageKeys.scanUnlockAt);
  }

  Future<void> applyLockState(AiRateLimitLockState lock) async {
    if (!lock.isActiveAt(DateTime.now().toUtc())) {
      await clearLocalLock();
      return;
    }
    state = lock;
    _scheduleTicker();
    final prefs = ref.read(sharedPreferencesProvider);
    if (lock.unlockAtIso != null) {
      await prefs?.setString(StorageKeys.scanUnlockAt, lock.unlockAtIso!);
    }
  }

  Future<void> applyRateLimitException(AppApiException err) {
    return applyLockState(AiRateLimitLockState.fromApiException(err));
  }

  /// Fetches backend authoritative lock status (`GET /api/v1/scan-receipt`).
  /// Clears expired/non-existent local locks if server confirms unlocked.
  Future<void> syncWithServer() async {
    try {
      final serverLock = await ref
          .read(receiptRepositoryProvider)
          .fetchRateLimitStatus();
      if (!ref.mounted) return;
      if (serverLock.isActiveAt(DateTime.now().toUtc())) {
        await applyLockState(serverLock);
      } else {
        await clearLocalLock();
      }
    } catch (_) {
      // Non-blocking: preserve local lock countdown if network fails temporarily.
    }
  }
}

final aiRateLimitProvider =
    NotifierProvider<AiRateLimitNotifier, AiRateLimitLockState>(
      AiRateLimitNotifier.new,
    );

class ReceiptScanActions {
  const ReceiptScanActions(this._ref);

  final Ref _ref;

  Future<void> saveScannedReceipt({
    required String merchant,
    required String category,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    required List<ReceiptItemDraft> items,
    int extraFee = 0,
    int discountAmount = 0,
    String? note,
  }) async {
    await _ref
        .read(receiptRepositoryProvider)
        .saveScannedReceiptTransaction(
          merchant: merchant,
          category: category,
          amount: amount,
          accountId: accountId,
          transactionDateIso: transactionDateIso,
          items: items,
          extraFee: extraFee,
          discountAmount: discountAmount,
          note: note,
        );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }
}

final receiptScanActionsProvider = Provider<ReceiptScanActions>(
  ReceiptScanActions.new,
);
