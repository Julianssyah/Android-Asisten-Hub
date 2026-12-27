import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/receipt_scan_model.dart';
import '../../../../data/services/receipt_image_service.dart';
import '../../../../shared/widgets/sheet_helpers.dart';
import '../../providers/receipt_scan_providers.dart';
import 'receipt_review_sheet.dart';

/// Orchestrates the 2-step AI receipt flow:
/// 1) Camera/Gallery capture + server OCR ([ReceiptScanSheet])
/// 2) Mandatory user review & confirmation ([ReceiptReviewSheet])
Future<bool> showReceiptScanFlow(BuildContext context) async {
  final scanResult = await showModalBottomSheet<ReceiptScanResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => const ReceiptScanSheet(),
  );
  if (scanResult == null || !context.mounted) return false;

  return showReceiptReviewSheet(context, scanResult: scanResult);
}

class ReceiptScanSheet extends ConsumerStatefulWidget {
  const ReceiptScanSheet({super.key});

  @override
  ConsumerState<ReceiptScanSheet> createState() => _ReceiptScanSheetState();
}

class _ReceiptScanSheetState extends ConsumerState<ReceiptScanSheet> {
  bool _isScanning = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(aiRateLimitProvider.notifier).syncWithServer();
      }
    });
  }

  Future<void> _pickAndScan(ReceiptImageSource source) async {
    if (_isScanning) return;
    final lockState = ref.read(aiRateLimitProvider);
    if (lockState.isActiveAt(DateTime.now().toUtc())) return;

    final strings = ref.read(appStringsProvider);
    setState(() {
      _isScanning = true;
      _errorMessage = null;
    });

    try {
      final picked = await ref
          .read(receiptImageServiceProvider)
          .pickAndCompress(source);
      if (!mounted) return;
      if (picked == null) {
        setState(() => _isScanning = false);
        return;
      }

      final result = await ref
          .read(receiptRepositoryProvider)
          .scanReceipt(imageBytes: picked.bytes, mimeType: picked.mimeType);
      if (!mounted) return;

      Navigator.of(context).pop(result);
    } on AppApiException catch (err) {
      if (err.isRateLimited) {
        await ref
            .read(aiRateLimitProvider.notifier)
            .applyRateLimitException(err);
      }
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = strings.friendlyApiError(err);
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _errorMessage = strings.friendlyApiError(err);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final lockState = ref.watch(aiRateLimitProvider);
    final nowUtc = DateTime.now().toUtc();
    final isLocked = lockState.isActiveAt(nowUtc);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SheetHeader(
              title: strings.scanReceiptTitle,
              subtitle: strings.scanReceiptSubtitle,
              onClose: () => Navigator.of(context).pop(null),
              closeTooltip: strings.closeButton,
            ),
            const SizedBox(height: 12),
            if (isLocked) ...<Widget>[
              Container(
                key: const Key('scan_rate_limit_banner'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warningSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      LucideIcons.lock,
                      size: 20,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            strings.scanLockedTitle,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.scanLockedCountdownLabel(
                              lockState.formattedCountdownAt(nowUtc),
                              lockState.unlockWibLabel(
                                localeCode: strings.language.code,
                              ),
                            ),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_errorMessage != null) ...<Widget>[
              SheetErrorBanner(message: _errorMessage!),
              const SizedBox(height: 12),
            ],
            if (_isScanning)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: <Widget>[
                      const CircularProgressIndicator(),
                      const SizedBox(height: 14),
                      Text(
                        strings.scanProcessingLabel,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...<Widget>[
              FilledButton.icon(
                key: const Key('scan_camera_button'),
                onPressed: isLocked
                    ? null
                    : () => _pickAndScan(ReceiptImageSource.camera),
                icon: Icon(
                  isLocked ? LucideIcons.lock : LucideIcons.camera,
                  size: 18,
                ),
                label: Text(strings.scanFromCameraLabel),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('scan_gallery_button'),
                onPressed: isLocked
                    ? null
                    : () => _pickAndScan(ReceiptImageSource.gallery),
                icon: Icon(
                  isLocked ? LucideIcons.lock : LucideIcons.image,
                  size: 18,
                ),
                label: Text(strings.scanFromGalleryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
