import 'dart:convert';
import 'dart:typed_data';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/receipt_scan_model.dart';

/// Data boundary for AI Receipt scanning, server rate-limit checks, and saving
/// reviewed receipts to `/api/v1/transactions`.
abstract class ReceiptRepository {
  Future<AiRateLimitLockState> fetchRateLimitStatus();

  Future<ReceiptScanResult> scanReceipt({
    required Uint8List imageBytes,
    String mimeType = ImageCompressionConstants.outputMime,
  });

  Future<void> saveScannedReceiptTransaction({
    required String merchant,
    required String category,
    required int amount,
    required String accountId,
    required String transactionDateIso,
    required List<ReceiptItemDraft> items,
    int extraFee = 0,
    int discountAmount = 0,
    String? note,
  });
}

class ApiReceiptRepository implements ReceiptRepository {
  const ApiReceiptRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<AiRateLimitLockState> fetchRateLimitStatus() async {
    final data = await _apiClient.get(ApiEndpoints.scanReceipt);
    if (data is! Map<String, dynamic>) {
      return AiRateLimitLockState.unlocked;
    }
    return AiRateLimitLockState.fromStatusJson(data);
  }

  @override
  Future<ReceiptScanResult> scanReceipt({
    required Uint8List imageBytes,
    String mimeType = ImageCompressionConstants.outputMime,
  }) async {
    if (imageBytes.isEmpty) {
      throw const AppApiException(
        statusCode: 400,
        errorCode: 'INVALID_INPUT',
        message: 'Data gambar kosong.',
      );
    }
    if (imageBytes.lengthInBytes >
        ImageCompressionConstants.maxServerPayloadBytes) {
      throw const AppApiException(
        statusCode: 413,
        errorCode: 'PAYLOAD_TOO_LARGE',
        message: 'Ukuran gambar melebihi batas maksimal 1,5 MB.',
      );
    }

    final encoded = base64Encode(imageBytes);
    final data = await _apiClient.post(
      ApiEndpoints.scanReceipt,
      data: <String, dynamic>{'imageBase64': encoded, 'mimeType': mimeType},
    );

    if (data is! Map<String, dynamic>) {
      throw const AppApiException(
        errorCode: 'INVALID_RESPONSE',
        message: 'Format respons hasil scan struk tidak valid.',
      );
    }

    return ReceiptScanResult.fromJson(data);
  }

  @override
  Future<void> saveScannedReceiptTransaction({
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
    final trimmedNote = note?.trim();
    final effectiveNote = (trimmedNote != null && trimmedNote.isNotEmpty)
        ? trimmedNote
        : null;

    await _apiClient.post(
      ApiEndpoints.transactions,
      data: <String, dynamic>{
        'type': TransactionType.expense.value,
        'title': merchant.trim(),
        'category': category,
        'amount': amount,
        'account_id': accountId,
        'transaction_date': transactionDateIso,
        'source_method': 'receipt_scan',
        'items': items
            .map((item) => item.toTransactionItemJson())
            .toList(growable: false),
        if (extraFee > 0) 'extra_fee': extraFee,
        if (discountAmount > 0) 'discount_amount': discountAmount,
        'note': ?effectiveNote,
      },
    );
  }
}
