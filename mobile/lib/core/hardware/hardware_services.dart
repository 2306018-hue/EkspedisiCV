import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pos/domain/pos_entities.dart';
import 'qr_scanner_web.dart'
    if (dart.library.io) 'qr_scanner_android.dart' as qr_impl;
import 'thermal_printer_web.dart'
    if (dart.library.io) 'thermal_printer_android.dart' as printer_impl;

class ThermalPrintOutcome {
  const ThermalPrintOutcome({
    required this.printed,
    this.failed = false,
    this.message,
  });

  final bool printed;
  final bool failed;
  final String? message;
}

/// Hardware abstraction for store QR scanning (`mobile_scanner` on Android,
/// `PosQrSimulatorSheet` on Chrome Web Preview).
abstract interface class QrScannerService {
  bool get isSimulated;
  Future<String?> scanStoreQr(BuildContext context);
}

/// Hardware abstraction for Bluetooth ESC/POS thermal printing on Android,
/// with non-blocking preview/failure simulation on Chrome Web.
abstract interface class ReceiptPrinterService {
  bool get isSimulated;
  Future<ThermalPrintOutcome> printReceipt(
    BuildContext context, {
    required InvoiceReceiptData receipt,
    required String formattedReceiptText,
  });
}

final qrScannerServiceProvider = Provider<QrScannerService>((ref) {
  return qr_impl.createPlatformQrScanner();
});

final receiptPrinterServiceProvider = Provider<ReceiptPrinterService>((ref) {
  return printer_impl.createPlatformReceiptPrinter();
});
