import 'package:flutter/material.dart';

import '../../features/pos/domain/pos_entities.dart';
import '../design_system/design_system.dart';
import 'hardware_services.dart';

class WebThermalPrinterService implements ReceiptPrinterService {
  @override
  bool get isSimulated => true;

  @override
  Future<ThermalPrintOutcome> printReceipt(
    BuildContext context, {
    required InvoiceReceiptData receipt,
    required String formattedReceiptText,
  }) async {
    final result = await showModalBottomSheet<ThermalPrintOutcome>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Image.asset(
                    'assets/images/thermal_logo_mono.png',
                    height: 64,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Text(
                      'CV MADI JAYA (STRUK TERMAL)',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Cetak Printer Termal (Simulasi Web)',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Di perangkat Android, menu ini terhubung langsung ke printer Bluetooth ESC/POS (58mm/80mm). Mencetak ulang tidak pernah membuat transaksi baru.',
                style: AppTypography.metadata(ctx),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: receipt.printedAt == null
                    ? 'Simulasi Cetak Berhasil'
                    : 'Simulasi Cetak Ulang Berhasil',
                icon: Icons.print,
                onPressed: () => Navigator.of(ctx).pop(
                  const ThermalPrintOutcome(
                    printed: true,
                    message: 'Nota berhasil dicetak ke printer termal.',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: 'Simulasi Printer Gagal (Uji Cadangan WA)',
                icon: Icons.print_disabled_outlined,
                variant: AppButtonVariant.danger,
                onPressed: () => Navigator.of(ctx).pop(
                  const ThermalPrintOutcome(
                    printed: false,
                    failed: true,
                    message:
                        'Printer Bluetooth tidak merespons. Gunakan tombol Bagikan Nota (WA) atau Unduh PDF di bawah sebagai cadangan.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return result ?? const ThermalPrintOutcome(printed: false);
  }
}

ReceiptPrinterService createPlatformReceiptPrinter() =>
    WebThermalPrinterService();
