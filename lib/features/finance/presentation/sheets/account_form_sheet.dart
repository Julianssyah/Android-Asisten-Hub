import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/account_balance_model.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';

Future<bool> showAccountFormSheet(
  BuildContext context, {
  AccountBalanceModel? editing,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => AccountFormSheet(editing: editing),
  );
  return result == true;
}

class AccountFormSheet extends ConsumerStatefulWidget {
  const AccountFormSheet({super.key, this.editing});

  final AccountBalanceModel? editing;

  @override
  ConsumerState<AccountFormSheet> createState() => _AccountFormSheetState();
}

class _AccountFormSheetState extends ConsumerState<AccountFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final TextEditingController _openingController = TextEditingController(
    text: '0',
  );

  AccountKind _kind = AccountKind.cash;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.editing?.name ?? '');
    if (widget.editing != null) {
      _kind = widget.editing!.kind;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _openingController.dispose();
    super.dispose();
  }

  int? _parseOpeningBalance(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    return CurrencyFormatter.parseNonNegativeInput(trimmed);
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final strings = ref.read(appStringsProvider);
    final name = _nameController.text.trim();
    final opening = _parseOpeningBalance(_openingController.text);
    if (!_isEditing && (opening == null || opening < 0)) {
      setState(() => _errorMessage = strings.openingBalanceInvalidError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final actions = ref.read(financeActionsProvider);
      if (_isEditing) {
        await actions.renameAccount(id: widget.editing!.id, name: name);
      } else {
        await actions.createAccount(
          kind: _kind,
          name: name,
          openingBalance: opening ?? 0,
        );
      }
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

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SheetHeader(
                title: _isEditing
                    ? strings.renameAccountLabel
                    : strings.addAccountLabel,
                onClose: () => Navigator.of(context).pop(false),
                closeTooltip: strings.closeButton,
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...<Widget>[
                SheetErrorBanner(message: _errorMessage!),
                const SizedBox(height: 12),
              ],
              if (!_isEditing) ...<Widget>[
                Text(
                  strings.accountKindLabelTitle,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<AccountKind>(
                    showSelectedIcon: false,
                    segments: AccountKind.values
                        .map(
                          (kind) => ButtonSegment<AccountKind>(
                            value: kind,
                            label: Text(strings.accountKindLabel(kind)),
                          ),
                        )
                        .toList(growable: false),
                    selected: <AccountKind>{_kind},
                    onSelectionChanged: _isSubmitting
                        ? null
                        : (selection) {
                            if (selection.isNotEmpty) {
                              setState(() => _kind = selection.first);
                            }
                          },
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                key: const Key('account_form_name_field'),
                controller: _nameController,
                enabled: !_isSubmitting,
                maxLength: AppConstants.accountNameMaxLength,
                textInputAction: _isEditing
                    ? TextInputAction.done
                    : TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.accountNameLabel,
                  hintText: strings.accountNameHint,
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return strings.accountNameRequiredError;
                  }
                  if (trimmed.length > AppConstants.accountNameMaxLength) {
                    return strings.accountNameTooLongError;
                  }
                  return null;
                },
              ),
              if (!_isEditing) ...<Widget>[
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('account_form_opening_field'),
                  controller: _openingController,
                  enabled: !_isSubmitting,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    ThousandsSeparatorInputFormatter(),
                  ],
                  decoration: InputDecoration(
                    labelText: strings.openingBalanceLabel,
                    prefixText: 'Rp ',
                  ),
                  validator: (value) {
                    final parsed = _parseOpeningBalance(value ?? '');
                    if (parsed == null || parsed < 0) {
                      return strings.openingBalanceInvalidError;
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('account_form_submit_button'),
                onPressed: _isSubmitting ? null : _submit,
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
                    : Text(strings.saveButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
