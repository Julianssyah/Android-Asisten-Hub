import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/services/finance_pdf_export_service.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/finance_providers.dart';

/// Optional override for widget tests to avoid platform rasterizer threads.
final pdfPreviewBuilderProvider =
    Provider<Widget Function(BuildContext, Uint8List, String)?>((ref) => null);

Future<void> showPdfExportPreviewSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const PdfExportPreviewSheet(),
  );
}

class PdfExportPreviewSheet extends ConsumerStatefulWidget {
  const PdfExportPreviewSheet({super.key});

  @override
  ConsumerState<PdfExportPreviewSheet> createState() =>
      _PdfExportPreviewSheetState();
}

class _PdfExportPreviewSheetState extends ConsumerState<PdfExportPreviewSheet> {
  PdfReportBundle? _bundle;
  String? _errorMessage;
  bool _isGenerating = true;
  bool _isActionBusy = false;
  String? _statusMessage;
  bool _statusIsWarning = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadReport());
  }

  Future<void> _loadReport() async {
    setState(() {
      _isGenerating = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    final strings = ref.read(appStringsProvider);
    try {
      final service = ref.read(financePdfExportServiceProvider);
      final repo = ref.read(financeRepositoryProvider);
      final filter = ref.read(financeFilterProvider);
      final cachedAccounts = ref.read(accountsSnapshotProvider).value;

      final bundle = await service.generateReport(
        repo: repo,
        filter: filter,
        strings: strings,
        cachedAccounts: cachedAccounts,
      );
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _isGenerating = false;
      });
    } on StateError {
      if (!mounted) return;
      setState(() {
        _errorMessage = strings.exportPdfIncompleteError;
        _isGenerating = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            '${strings.exportPdfGenerateError} (${strings.friendlyApiError(err)})';
        _isGenerating = false;
      });
    }
  }

  Future<void> _handleSaveToFolder() async {
    final bundle = _bundle;
    if (bundle == null || _isActionBusy) return;
    final strings = ref.read(appStringsProvider);
    setState(() {
      _isActionBusy = true;
      _statusMessage = null;
    });

    try {
      final result = await ref
          .read(financePdfExportServiceProvider)
          .savePdfToUserFolder(
            fileName: bundle.fileName,
            bytes: bundle.bytes,
            dialogTitle: strings.savePdfDialogTitle,
          );
      if (!mounted) return;

      switch (result.status) {
        case PdfSaveStatus.saved:
          setState(() {
            _statusMessage = strings.savePdfSuccessMsg(result.savedLocation);
            _statusIsWarning = false;
          });
        case PdfSaveStatus.cancelled:
          setState(() {
            _statusMessage = strings.savePdfCancelledMsg;
            _statusIsWarning = true;
          });
        case PdfSaveStatus.permissionDenied:
          setState(() {
            _statusMessage = strings.savePdfPermissionDeniedMsg;
            _statusIsWarning = true;
          });
        case PdfSaveStatus.failed:
          setState(() {
            _statusMessage =
                result.errorMessage ?? strings.exportPdfGenerateError;
            _statusIsWarning = true;
          });
      }
    } finally {
      if (mounted) {
        setState(() => _isActionBusy = false);
      }
    }
  }

  Future<void> _handleShare() async {
    final bundle = _bundle;
    if (bundle == null || _isActionBusy) return;
    final strings = ref.read(appStringsProvider);
    setState(() {
      _isActionBusy = true;
      _statusMessage = null;
    });

    try {
      await ref
          .read(financePdfExportServiceProvider)
          .sharePdf(
            fileName: bundle.fileName,
            bytes: bundle.bytes,
            subject: '${strings.pdfReportTitle} (${bundle.periodLabel})',
            text: bundle.fileName,
          );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = strings.sharePdfFailedMsg;
        _statusIsWarning = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isActionBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final customPreview = ref.watch(pdfPreviewBuilderProvider);
    final height = MediaQuery.sizeOf(context).height * 0.86;
    final bundle = _bundle;

    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SheetHeader(
              title: strings.exportPdfSheetTitle,
              onClose: () => Navigator.of(context).pop(),
              closeTooltip: strings.closeButton,
            ),
            const SizedBox(height: 10),
            if (bundle != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.highlight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.highlightBorder),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.fileText,
                      size: 16,
                      color: AppColors.primaryPressed,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            bundle.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryPressed,
                                ),
                          ),
                          Text(
                            strings.pdfPreviewMetaLabel(
                              bundle.accountsCount,
                              bundle.transactionsCount,
                            ),
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _statusIsWarning
                      ? AppColors.warningSurface
                      : AppColors.incomeSurface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _statusMessage!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _statusIsWarning
                        ? AppColors.warning
                        : AppColors.income,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: _isGenerating
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          Text(
                            strings.exportPdfPreparing,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    )
                  : _errorMessage != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SheetErrorBanner(message: _errorMessage!),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            key: const Key('pdf_retry_generate_button'),
                            onPressed: _loadReport,
                            icon: const Icon(LucideIcons.refreshCw, size: 16),
                            label: Text(strings.retryButton),
                          ),
                        ],
                      ),
                    )
                  : bundle == null
                  ? const SizedBox.shrink()
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(12),
                          color: AppColors.background,
                        ),
                        child: customPreview != null
                            ? customPreview(
                                context,
                                bundle.bytes,
                                bundle.fileName,
                              )
                            : PdfPreview(
                                key: const Key('pdf_live_preview'),
                                build: (_) async => bundle.bytes,
                                initialPageFormat: PdfPageFormat.a4,
                                pdfFileName: bundle.fileName,
                                useActions: false,
                                allowPrinting: false,
                                allowSharing: false,
                                canChangePageFormat: false,
                                canChangeOrientation: false,
                                canDebug: false,
                                scrollViewDecoration: const BoxDecoration(
                                  color: AppColors.background,
                                ),
                              ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('pdf_save_to_folder_button'),
                    onPressed:
                        bundle != null && !_isGenerating && !_isActionBusy
                        ? _handleSaveToFolder
                        : null,
                    icon: const Icon(LucideIcons.folderDown, size: 16),
                    label: Text(strings.savePdfToFolderButton),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('pdf_share_button'),
                    onPressed:
                        bundle != null && !_isGenerating && !_isActionBusy
                        ? _handleShare
                        : null,
                    icon: const Icon(LucideIcons.share2, size: 16),
                    label: Text(strings.sharePdfButton),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
