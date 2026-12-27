import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_locale.dart';

/// Compact or full-width segmented selector for switching between
/// Indonesian (`id`) and English (`en`) locally.
class LanguageSelectorControl extends ConsumerWidget {
  const LanguageSelectorControl({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentLanguage = ref.watch(appLocaleProvider);

    return SegmentedButton<AppLanguage>(
      showSelectedIcon: !compact,
      segments: AppLanguage.values
          .map(
            (lang) => ButtonSegment<AppLanguage>(
              value: lang,
              label: Text(
                compact ? lang.code.toUpperCase() : lang.nativeLabel,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      selected: <AppLanguage>{currentLanguage},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) {
          ref.read(appLocaleProvider.notifier).setLanguage(selection.first);
        }
      },
    );
  }
}
