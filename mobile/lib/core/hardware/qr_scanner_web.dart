import 'package:flutter/material.dart';

import '../../features/pos/presentation/pos_qr_simulator_sheet.dart';
import 'hardware_services.dart';

class WebQrScannerService implements QrScannerService {
  @override
  bool get isSimulated => true;

  @override
  Future<String?> scanStoreQr(BuildContext context) {
    return PosQrSimulatorSheet.show(context);
  }
}

QrScannerService createPlatformQrScanner() => WebQrScannerService();
