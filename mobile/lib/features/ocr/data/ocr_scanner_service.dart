import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ocr_scanner_web.dart'
    if (dart.library.io) 'ocr_scanner_mlkit.dart' as impl;

class OcrScanResult {
  const OcrScanResult({
    required this.photoPath,
    required this.rawText,
  });

  final String photoPath;
  final String rawText;
}

/// Platform-safe wrapper: uses ML Kit v2 on Android and realistic simulator on Chrome Web.
abstract interface class OcrScannerService {
  Future<OcrScanResult?> scanWarehouseReceipt(BuildContext context);
}

final ocrScannerServiceProvider = Provider<OcrScannerService>((ref) {
  return impl.createPlatformOcrScanner();
});
