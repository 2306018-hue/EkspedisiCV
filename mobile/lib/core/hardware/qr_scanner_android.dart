import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../features/pos/presentation/pos_qr_simulator_sheet.dart';
import '../design_system/design_system.dart';
import 'hardware_services.dart';

class AndroidQrScannerService implements QrScannerService {
  @override
  bool get isSimulated => false;

  @override
  Future<String?> scanStoreQr(BuildContext context) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const _AndroidQrScannerPage(),
      ),
    );
    if (result == '__OPEN_PICKER__' && context.mounted) {
      return PosQrSimulatorSheet.show(context);
    }
    return result;
  }
}

class _AndroidQrScannerPage extends StatefulWidget {
  const _AndroidQrScannerPage();

  @override
  State<_AndroidQrScannerPage> createState() => _AndroidQrScannerPageState();
}

class _AndroidQrScannerPageState extends State<_AndroidQrScannerPage> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handled = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text(
          'Pindai Kartu QR Toko',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Senter',
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (ctx, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      size: 48,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Kamera tidak tersedia (${error.errorCode.name}).\nGunakan daftar pilih toko atau input kode manual.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.brandAmber, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.lg,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Arahkan kotak ke stiker QR resmi CV Madi Jaya di toko.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Pilih dari Daftar / Ketik Token QR',
                    variant: AppButtonVariant.secondary,
                    icon: Icons.storefront_outlined,
                    onPressed: () =>
                        Navigator.of(context).pop('__OPEN_PICKER__'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

QrScannerService createPlatformQrScanner() => AndroidQrScannerService();
