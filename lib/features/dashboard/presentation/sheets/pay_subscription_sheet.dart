import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../data/models/subscription_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../../finance/providers/finance_providers.dart';
import '../../providers/dashboard_provider.dart';

Future<bool> showPaySubscriptionSheet(
  BuildContext context, {
  required SubscriptionModel subscription,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => PaySubscriptionSheet(subscription: subscription),
  );
  return result == true;
}

class PaySubscriptionSheet extends ConsumerStatefulWidget {
  const PaySubscriptionSheet({super.key, required this.subscription});

  final SubscriptionModel subscription;

  @override
  ConsumerState<PaySubscriptionSheet> createState() =>
      _PaySubscriptionSheetState();
}

class _PaySubscriptionSheetState extends ConsumerState<PaySubscriptionSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;

  String? _selectedAccountId;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: CurrencyFormatter.formatNumberOnly(widget.subscription.amount),
    );
    _selectedAccountId = widget.subscription.defaultAccountId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit(List<AccountBalanceModel> accounts) async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final amount = CurrencyFormatter.parsePositiveInput(_amountController.text);
    if (amount == null) {
      setState(() {
        _errorMessage = strings.txAmountInvalidError;
      });
      return;
    }

    final accountId = accounts.any((a) => a.id == _selectedAccountId)
        ? _selectedAccountId!
        : accounts.first.id;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(dashboardOverviewProvider.notifier)
          .paySubscription(
            subscriptionId: widget.subscription.id,
            accountId: accountId,
            paidAmount: amount,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = strings.friendlyApiError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final accountsAsync = ref.watch(accountBalancesProvider);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SheetHeader(
              title: strings.payBillSheetTitle,
              subtitle: widget.subscription.name,
              onClose: () => Navigator.of(context).pop(false),
              closeTooltip: strings.closeButton,
            ),
            const SizedBox(height: 12),
            accountsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SheetErrorBanner(message: strings.friendlyApiError(err)),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(accountBalancesProvider),
                    child: Text(strings.retryButton),
                  ),
                ],
              ),
              data: (accounts) {
                if (accounts.isEmpty) {
                  return SheetErrorBanner(message: strings.noAccountsAvailable);
                }

                final effectiveAccountId =
                    accounts.any((a) => a.id == _selectedAccountId)
                    ? _selectedAccountId!
                    : accounts.first.id;

                return Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (_errorMessage != null) ...<Widget>[
                        SheetErrorBanner(message: _errorMessage!),
                        const SizedBox(height: 12),
                      ],
                      AccountDropdownField(
                        label: strings.payFromAccountLabel,
                        accounts: accounts,
                        selectedAccountId: effectiveAccountId,
                        strings: strings,
                        enabled: !_isSubmitting,
                        onChanged: (val) =>
                            setState(() => _selectedAccountId = val),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('pay_bill_amount_field'),
                        controller: _amountController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          ThousandsSeparatorInputFormatter(),
                        ],
                        decoration: InputDecoration(
                          labelText: strings.paidAmountLabel,
                          prefixText: 'Rp ',
                        ),
                        validator: (value) {
                          final parsed = CurrencyFormatter.parsePositiveInput(
                            value ?? '',
                          );
                          if (parsed == null) {
                            return strings.txAmountInvalidError;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const Key('pay_bill_submit_button'),
                        onPressed: _isSubmitting
                            ? null
                            : () => _submit(accounts),
                        child: _isSubmitting
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(strings.savingButton),
                                ],
                              )
                            : Text(strings.confirmPayButton),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
