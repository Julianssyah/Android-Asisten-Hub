import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_wib_formatter.dart';
import '../../core/utils/period_range.dart';
import '../../features/finance/providers/finance_providers.dart';
import '../models/account_balance_model.dart';
import '../models/accounts_snapshot.dart';
import '../models/ledger_page_model.dart';
import '../models/transaction_model.dart';
import '../repositories/finance_repository.dart';

enum PdfSaveStatus { saved, cancelled, permissionDenied, failed }

class PdfSaveResult {
  const PdfSaveResult({
    required this.status,
    this.savedLocation,
    this.errorMessage,
  });

  final PdfSaveStatus status;
  final String? savedLocation;
  final String? errorMessage;
}

class PdfReportBundle {
  const PdfReportBundle({
    required this.fileName,
    required this.periodLabel,
    required this.bytes,
    required this.accountsCount,
    required this.transactionsCount,
  });

  final String fileName;
  final String periodLabel;
  final Uint8List bytes;
  final int accountsCount;
  final int transactionsCount;
}

class CompleteLedgerData {
  const CompleteLedgerData({
    required this.accountsSnapshot,
    required this.transactions,
    required this.summary,
    required this.realBalance,
  });

  final AccountsSnapshot accountsSnapshot;
  final List<TransactionModel> transactions;
  final PeriodSummary summary;
  final int realBalance;
}

abstract class FinancePdfExportService {
  Future<PdfReportBundle> generateReport({
    required FinanceRepository repo,
    required FinanceFilterState filter,
    required AppStrings strings,
    AccountsSnapshot? cachedAccounts,
    DateTime? nowWib,
  });

  Future<Uint8List> buildReportPdfBytes({
    required CompleteLedgerData data,
    required FinanceFilterState filter,
    required String periodLabel,
    required AppStrings strings,
    required DateTime generatedAtWib,
  });

  Future<PdfSaveResult> savePdfToUserFolder({
    required String fileName,
    required Uint8List bytes,
    required String dialogTitle,
  });

  Future<void> sharePdf({
    required String fileName,
    required Uint8List bytes,
    required String subject,
    required String text,
  });
}

class PluginFinancePdfExportService implements FinancePdfExportService {
  PluginFinancePdfExportService({
    this.storagePermissionRequester,
    this.fileSaver,
    this.sharer,
  });

  static const MethodChannel _storageChannel = MethodChannel(
    'com.example.asisten_pribadi/storage',
  );
  static const int _exportPageSize = 100;

  @visibleForTesting
  final Future<bool> Function()? storagePermissionRequester;
  @visibleForTesting
  final Future<Uri?> Function({
    required String fileName,
    required Uint8List bytes,
    required String dialogTitle,
  })?
  fileSaver;
  @visibleForTesting
  final Future<void> Function(ShareParams params)? sharer;

  /// Builds baseline PDF filename `Laporan-Keuangan-[Periode].pdf`.
  static String buildReportFileName(String periodText) {
    final normalized = periodText
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9_\-]+'), '-')
        .replaceAll(RegExp(r'-{2,}'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    final slug = normalized.isEmpty ? 'Periode' : normalized;
    return 'Laporan-Keuangan-$slug.pdf';
  }

  static String formatPeriodDisplay(
    FinanceFilterState filter,
    AppStrings strings,
    DateTime nowWib,
  ) {
    if (filter.period == FilterPeriod.custom &&
        filter.customStart != null &&
        filter.customEnd != null) {
      final start = DateWibFormatter.formatDate(
        filter.customStart!,
        localeCode: strings.language.code,
      );
      final end = DateWibFormatter.formatDate(
        filter.customEnd!,
        localeCode: strings.language.code,
      );
      return '$start - $end';
    }
    if (filter.period == FilterPeriod.month) {
      return '${strings.periodLabel(filter.period)} (${DateWibFormatter.currentPeriodMonth(clock: nowWib.toUtc())})';
    }
    return strings.periodLabel(filter.period);
  }

  /// Fetches all paginated ledger items and fails if any page fails or count
  /// does not match `totalCount`.
  static Future<CompleteLedgerData> fetchCompleteLedgerData({
    required FinanceRepository repo,
    required FinanceFilterState filter,
    AccountsSnapshot? cachedAccounts,
    DateTime? clockWib,
  }) async {
    final range = resolvePeriodRange(
      filter.period,
      customStart: filter.customStart,
      customEndInclusive: filter.customEnd,
      clock: clockWib?.toUtc(),
    );

    final accountsSnapshot = cachedAccounts ?? await repo.fetchAccounts();
    final collected = <TransactionModel>[];
    var offset = 0;
    int? expectedTotal;
    PeriodSummary? summary;
    int? realBalance;

    while (true) {
      final page = await repo.fetchLedger(
        startIso: range.startInclusiveIso,
        endIso: range.endExclusiveIso,
        type: filter.type,
        accountId: filter.accountId,
        limit: _exportPageSize,
        offset: offset,
      );

      expectedTotal ??= page.totalCount;
      summary ??= page.summary;
      realBalance ??= page.realBalance;

      if (page.items.isNotEmpty) {
        collected.addAll(page.items);
      }

      if (!page.hasMore ||
          collected.length >= expectedTotal ||
          page.items.isEmpty) {
        break;
      }
      offset += page.items.length;
    }

    if (expectedTotal > 0 && collected.length < expectedTotal) {
      throw StateError(
        'Incomplete ledger dataset: expected $expectedTotal rows, fetched ${collected.length}.',
      );
    }

    return CompleteLedgerData(
      accountsSnapshot: accountsSnapshot,
      transactions: collected,
      summary: summary,
      realBalance: realBalance,
    );
  }

  @override
  Future<PdfReportBundle> generateReport({
    required FinanceRepository repo,
    required FinanceFilterState filter,
    required AppStrings strings,
    AccountsSnapshot? cachedAccounts,
    DateTime? nowWib,
  }) async {
    final generatedAt = nowWib ?? DateWibFormatter.nowWib();
    final completeData = await fetchCompleteLedgerData(
      repo: repo,
      filter: filter,
      cachedAccounts: cachedAccounts,
      clockWib: generatedAt,
    );
    final periodLabel = formatPeriodDisplay(filter, strings, generatedAt);
    final bytes = await buildReportPdfBytes(
      data: completeData,
      filter: filter,
      periodLabel: periodLabel,
      strings: strings,
      generatedAtWib: generatedAt,
    );
    return PdfReportBundle(
      fileName: buildReportFileName(periodLabel),
      periodLabel: periodLabel,
      bytes: bytes,
      accountsCount: completeData.accountsSnapshot.accounts.length,
      transactionsCount: completeData.transactions.length,
    );
  }

  Future<pw.MemoryImage?> _loadLogoImage() async {
    try {
      final data = await rootBundle.load('assets/images/logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List> buildReportPdfBytes({
    required CompleteLedgerData data,
    required FinanceFilterState filter,
    required String periodLabel,
    required AppStrings strings,
    required DateTime generatedAtWib,
  }) async {
    final doc = pw.Document();
    final logoImage = await _loadLogoImage();
    final localeCode = strings.language.code;

    const skyPrimary = PdfColor.fromInt(0xFF0EA5E9);
    const skyDark = PdfColor.fromInt(0xFF0284C7);
    const skySoft = PdfColor.fromInt(0xFFE0F2FE);
    const skyBorder = PdfColor.fromInt(0xFFBAE6FD);
    const slate900 = PdfColor.fromInt(0xFF0F172A);
    const slate600 = PdfColor.fromInt(0xFF475569);
    const slate100 = PdfColor.fromInt(0xFFF1F5F9);
    const white = PdfColors.white;

    final accountsById = <String, AccountBalanceModel>{
      for (final acc in data.accountsSnapshot.accounts) acc.id: acc,
    };

    final filterParts = <String>[periodLabel];
    if (filter.accountId != null) {
      final accName = accountsById[filter.accountId]?.name ?? filter.accountId!;
      filterParts.add(accName);
    }
    if (filter.type != null) {
      filterParts.add(_transactionTypeShortLabel(filter.type!, strings));
    }

    final accountRows = data.accountsSnapshot.accounts
        .map(
          (acc) => <String>[
            acc.name,
            strings.accountKindLabel(acc.kind),
            CurrencyFormatter.format(acc.balance),
          ],
        )
        .toList(growable: false);

    final txRows = data.transactions
        .map((tx) {
          final accName = accountsById[tx.accountId]?.name ?? tx.accountId;
          final targetName = tx.toAccountId != null
              ? (accountsById[tx.toAccountId]?.name ?? tx.toAccountId!)
              : null;
          final accDisplay = targetName != null
              ? '$accName -> $targetName'
              : accName;
          final titleWithNote = (tx.note != null && tx.note!.trim().isNotEmpty)
              ? '${tx.title}\n(${tx.note!.trim()})'
              : tx.title;
          final signed = tx.signedDeltaFor(filter.accountId);
          final amountText =
              tx.type == TransactionType.internalTransfer &&
                  filter.accountId == null
              ? CurrencyFormatter.format(tx.amount)
              : CurrencyFormatter.formatSigned(signed);

          return <String>[
            '${DateWibFormatter.formatWibDateTime(tx.transactionDateWib, localeCode: localeCode)} WIB',
            titleWithNote,
            accDisplay,
            tx.category.isNotEmpty
                ? tx.category
                : _transactionTypeShortLabel(tx.type, strings),
            amountText,
          ];
        })
        .toList(growable: false);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
        header: (context) => _buildHeader(
          logoImage: logoImage,
          strings: strings,
          filterSummary: filterParts.join(' | '),
          generatedAtWib: generatedAtWib,
          localeCode: localeCode,
          skyPrimary: skyPrimary,
          skyDark: skyDark,
          slate900: slate900,
          slate600: slate600,
        ),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: skyBorder, width: 0.75),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                strings.pdfSummaryCountNote(data.transactions.length),
                style: const pw.TextStyle(fontSize: 8.5, color: slate600),
              ),
              pw.Text(
                strings.pdfPageOfLabel(context.pageNumber, context.pagesCount),
                style: const pw.TextStyle(fontSize: 8.5, color: slate600),
              ),
            ],
          ),
        ),
        build: (context) => <pw.Widget>[
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: skySoft,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: skyBorder, width: 1),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Text(
                  strings.pdfTotalBalanceLabel,
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: skyDark,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  CurrencyFormatter.format(data.accountsSnapshot.totalBalance),
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: slate900,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Row(
                  children: <pw.Widget>[
                    pw.Expanded(
                      child: _metricBox(
                        label: strings.pdfIncomeLabel,
                        value: CurrencyFormatter.format(data.summary.income),
                        color: const PdfColor.fromInt(0xFF059669),
                        white: white,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _metricBox(
                        label: strings.pdfExpenseLabel,
                        value: CurrencyFormatter.format(data.summary.expense),
                        color: const PdfColor.fromInt(0xFFDC2626),
                        white: white,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: _metricBox(
                        label: strings.pdfAdjustmentLabel,
                        value: CurrencyFormatter.formatSigned(
                          data.summary.adjustment,
                        ),
                        color: skyDark,
                        white: white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            strings.pdfAccountsSectionTitle,
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: slate900,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: <String>[
              strings.pdfColAccountName,
              strings.pdfColAccountKind,
              strings.pdfColBalance,
            ],
            data: accountRows,
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: white,
            ),
            headerDecoration: const pw.BoxDecoration(color: skyDark),
            cellStyle: const pw.TextStyle(fontSize: 9, color: slate900),
            oddRowDecoration: const pw.BoxDecoration(color: slate100),
            border: pw.TableBorder.all(color: skyBorder, width: 0.5),
            cellAlignments: const <int, pw.Alignment>{
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerRight,
            },
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 5,
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            strings.pdfTransactionsSectionTitle,
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: slate900,
            ),
          ),
          pw.SizedBox(height: 6),
          if (txRows.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: skyBorder),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                strings.pdfNoTransactionsText,
                style: const pw.TextStyle(fontSize: 9.5, color: slate600),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: <String>[
                strings.pdfColDateWib,
                strings.pdfColTitle,
                strings.pdfColAccountName,
                strings.pdfColCategory,
                strings.pdfColAmount,
              ],
              data: txRows,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: white,
              ),
              headerDecoration: const pw.BoxDecoration(color: skyPrimary),
              cellStyle: const pw.TextStyle(fontSize: 8.5, color: slate900),
              oddRowDecoration: const pw.BoxDecoration(color: slate100),
              border: pw.TableBorder.all(color: skyBorder, width: 0.5),
              columnWidths: const <int, pw.TableColumnWidth>{
                0: pw.FlexColumnWidth(1.6),
                1: pw.FlexColumnWidth(2.4),
                2: pw.FlexColumnWidth(1.5),
                3: pw.FlexColumnWidth(1.4),
                4: pw.FlexColumnWidth(1.4),
              },
              cellAlignments: const <int, pw.Alignment>{
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
              },
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildHeader({
    required pw.MemoryImage? logoImage,
    required AppStrings strings,
    required String filterSummary,
    required DateTime generatedAtWib,
    required String localeCode,
    required PdfColor skyPrimary,
    required PdfColor skyDark,
    required PdfColor slate900,
    required PdfColor slate600,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: skyPrimary, width: 1.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: <pw.Widget>[
          if (logoImage != null) ...<pw.Widget>[
            pw.Image(logoImage, height: 32, fit: pw.BoxFit.contain),
            pw.SizedBox(width: 12),
          ] else ...<pw.Widget>[
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: skyDark,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Text(
                'ASISTEN HUB',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
            ),
            pw.SizedBox(width: 10),
          ],
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Text(
                  strings.pdfReportTitle,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: slate900,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  '${strings.pdfFilterLabel}: $filterSummary',
                  style: pw.TextStyle(fontSize: 8.5, color: slate600),
                ),
                pw.Text(
                  '${strings.pdfGeneratedAtLabel}: ${DateWibFormatter.formatWibDateTime(generatedAtWib, localeCode: localeCode)} WIB',
                  style: pw.TextStyle(fontSize: 8.5, color: slate600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _metricBox({
    required String label,
    required String value,
    required PdfColor color,
    required PdfColor white,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: white,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            label,
            style: const pw.TextStyle(
              fontSize: 8,
              color: PdfColor.fromInt(0xFF475569),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _transactionTypeShortLabel(TransactionType type, AppStrings strings) {
    return switch (type) {
      TransactionType.income => strings.pdfIncomeLabel,
      TransactionType.expense => strings.pdfExpenseLabel,
      TransactionType.adjustment => strings.pdfAdjustmentLabel,
      TransactionType.internalTransfer => 'Transfer',
      _ => type.value,
    };
  }

  Future<bool> _ensureStoragePermissionOnDemand() async {
    final requester = storagePermissionRequester;
    if (requester != null) return requester();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final granted = await _storageChannel.invokeMethod<bool>(
        'ensureStoragePermission',
      );
      return granted ?? true;
    } on MissingPluginException {
      return true;
    }
  }

  @override
  Future<PdfSaveResult> savePdfToUserFolder({
    required String fileName,
    required Uint8List bytes,
    required String dialogTitle,
  }) async {
    try {
      final permitted = await _ensureStoragePermissionOnDemand();
      if (!permitted) {
        return const PdfSaveResult(status: PdfSaveStatus.permissionDenied);
      }

      final saver = fileSaver;
      final Uri? savedUri = saver != null
          ? await saver(
              fileName: fileName,
              bytes: bytes,
              dialogTitle: dialogTitle,
            )
          : await FilePicker.saveFile(
              dialogTitle: dialogTitle,
              fileName: fileName,
              bytes: bytes,
              mimeType: 'application/pdf',
            );

      if (savedUri == null) {
        return const PdfSaveResult(status: PdfSaveStatus.cancelled);
      }
      return PdfSaveResult(
        status: PdfSaveStatus.saved,
        savedLocation: savedUri.toString(),
      );
    } catch (err) {
      return PdfSaveResult(
        status: PdfSaveStatus.failed,
        errorMessage: err.toString(),
      );
    }
  }

  @override
  Future<void> sharePdf({
    required String fileName,
    required Uint8List bytes,
    required String subject,
    required String text,
  }) async {
    final params = ShareParams(
      files: <XFile>[
        XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName),
      ],
      fileNameOverrides: <String>[fileName],
      subject: subject,
      text: text,
    );
    final fn = sharer;
    if (fn != null) {
      await fn(params);
      return;
    }
    await SharePlus.instance.share(params);
  }
}
