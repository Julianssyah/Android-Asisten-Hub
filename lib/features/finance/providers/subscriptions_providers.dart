import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/models/subscription_payment_model.dart';
import '../../../data/repositories/subscriptions_repository.dart';
import 'finance_providers.dart';

final subscriptionsRepositoryProvider = Provider<SubscriptionsRepository>((
  ref,
) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiSubscriptionsRepository(apiClient);
});

final subscriptionsOverviewProvider = FutureProvider<SubscriptionsSnapshot>((
  ref,
) async {
  ref.watch(ledgerRevisionProvider);
  final repo = ref.watch(subscriptionsRepositoryProvider);
  return repo.fetchSubscriptions(includePayments: true);
});

class SubscriptionsActions {
  const SubscriptionsActions(this._ref);

  final Ref _ref;

  SubscriptionsRepository get _repo =>
      _ref.read(subscriptionsRepositoryProvider);

  Future<void> createSubscription({
    required String name,
    required int amount,
    required String category,
    String? defaultAccountId,
    required BillingCycle billingCycle,
    required String nextDueDate,
    required int remindDaysBefore,
    required bool isActive,
    String? note,
  }) async {
    await _repo.createSubscription(
      name: name,
      amount: amount,
      category: category,
      defaultAccountId: defaultAccountId,
      billingCycle: billingCycle,
      nextDueDate: nextDueDate,
      remindDaysBefore: remindDaysBefore,
      isActive: isActive,
      note: note,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> updateSubscription({
    required String id,
    String? name,
    int? amount,
    String? category,
    String? defaultAccountId,
    bool clearDefaultAccount = false,
    BillingCycle? billingCycle,
    String? nextDueDate,
    int? remindDaysBefore,
    bool? isActive,
    String? note,
    bool clearNote = false,
  }) async {
    await _repo.updateSubscription(
      id: id,
      name: name,
      amount: amount,
      category: category,
      defaultAccountId: defaultAccountId,
      clearDefaultAccount: clearDefaultAccount,
      billingCycle: billingCycle,
      nextDueDate: nextDueDate,
      remindDaysBefore: remindDaysBefore,
      isActive: isActive,
      note: note,
      clearNote: clearNote,
    );
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }

  Future<void> deleteSubscription(String id) async {
    await _repo.deleteSubscription(id);
    _ref.read(ledgerRevisionProvider.notifier).bump();
  }
}

final subscriptionsActionsProvider = Provider<SubscriptionsActions>(
  SubscriptionsActions.new,
);
