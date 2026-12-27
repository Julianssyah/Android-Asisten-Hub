import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/api_client.dart';

enum ReceiptImageSource { camera, gallery }

class PickedReceiptImage {
  const PickedReceiptImage({required this.bytes, required this.mimeType});

  final Uint8List bytes;
  final String mimeType;
}

/// Abstracts native camera/gallery picking and device-side JPEG compression so
/// UI & provider tests can swap it cleanly without platform channel calls.
abstract class ReceiptImageService {
  Future<PickedReceiptImage?> pickAndCompress(ReceiptImageSource source);
}

class DeviceReceiptImageService implements ReceiptImageService {
  DeviceReceiptImageService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedReceiptImage?> pickAndCompress(ReceiptImageSource source) async {
    final picked = await _picker.pickImage(
      source: source == ReceiptImageSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: ImageCompressionConstants.maxWidth.toDouble(),
      imageQuality: 85,
    );
    if (picked == null) return null;

    final rawBytes = await picked.readAsBytes();
    if (rawBytes.isEmpty) {
      throw const AppApiException(
        statusCode: 400,
        errorCode: 'INVALID_INPUT',
        message: 'Gambar struk yang dipilih kosong atau rusak.',
      );
    }

    final compressed = await _compressToBudget(rawBytes);
    return PickedReceiptImage(
      bytes: compressed,
      mimeType: ImageCompressionConstants.outputMime,
    );
  }

  Future<Uint8List> _compressToBudget(Uint8List inputBytes) async {
    final attempts = <({int minWidth, int minHeight, int quality})>[
      (
        minWidth: ImageCompressionConstants.maxWidth,
        minHeight: 1600,
        quality: 75,
      ),
      (
        minWidth: ImageCompressionConstants.maxWidth,
        minHeight: 1400,
        quality: 60,
      ),
      (minWidth: 720, minHeight: 1280, quality: 45),
      (minWidth: 640, minHeight: 1136, quality: 35),
    ];

    Uint8List latest = inputBytes;
    for (final cfg in attempts) {
      final result = await FlutterImageCompress.compressWithList(
        inputBytes,
        minWidth: cfg.minWidth,
        minHeight: cfg.minHeight,
        quality: cfg.quality,
        format: CompressFormat.jpeg,
      );
      if (result.isNotEmpty) {
        latest = result;
        if (latest.lengthInBytes <=
            ImageCompressionConstants.maxServerPayloadBytes) {
          return latest;
        }
      }
    }

    if (latest.lengthInBytes >
        ImageCompressionConstants.maxServerPayloadBytes) {
      throw const AppApiException(
        statusCode: 413,
        errorCode: 'PAYLOAD_TOO_LARGE',
        message: 'Ukuran gambar tetap melebihi 1,5 MB setelah dikompresi.',
      );
    }
    return latest;
  }
}
