import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../features/pos/domain/pos_entities.dart';
import '../../features/pos/presentation/thermal_receipt_widget.dart';
import '../design_system/design_system.dart';
import 'hardware_services.dart';

class AndroidThermalPrinterService implements ReceiptPrinterService {
  @override
  bool get isSimulated => false;

  @override
  Future<ThermalPrintOutcome> printReceipt(
    BuildContext context, {
    required InvoiceReceiptData receipt,
    required String formattedReceiptText,
  }) async {
    final result = await showModalBottomSheet<ThermalPrintOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AndroidBluetoothPrintSheet(
        receipt: receipt,
        formattedText: formattedReceiptText,
      ),
    );
    return result ?? const ThermalPrintOutcome(printed: false);
  }
}

class _AndroidBluetoothPrintSheet extends StatefulWidget {
  const _AndroidBluetoothPrintSheet({
    required this.receipt,
    required this.formattedText,
  });

  final InvoiceReceiptData receipt;
  final String formattedText;

  @override
  State<_AndroidBluetoothPrintSheet> createState() =>
      _AndroidBluetoothPrintSheetState();
}

class _AndroidBluetoothPrintSheetState
    extends State<_AndroidBluetoothPrintSheet> {
  bool _loading = true;
  bool _printing = false;
  bool _btEnabled = false;
  bool _permissionGranted = false;
  List<BluetoothInfo> _devices = const [];
  String? _selectedMac;
  PaperSize _paperSize = PaperSize.mm58;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  Future<void> _loadDevices() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final perm = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      final paired = enabled && perm
          ? await PrintBluetoothThermal.pairedBluetooths
          : <BluetoothInfo>[];

      if (mounted) {
        setState(() {
          _permissionGranted = perm;
          _btEnabled = enabled;
          _devices = paired;
          _selectedMac = paired.isNotEmpty ? paired.first.macAdress : null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal memeriksa Bluetooth printer: $e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _printNow() async {
    if (_selectedMac == null) return;
    setState(() {
      _printing = true;
      _error = null;
    });

    try {
      final connected = await PrintBluetoothThermal.connect(
        macPrinterAddress: _selectedMac!,
      );
      if (!connected) {
        if (mounted) {
          Navigator.of(context).pop(
            const ThermalPrintOutcome(
              printed: false,
              failed: true,
              message:
                  'Gagal tersambung ke printer Bluetooth. Gunakan tombol Bagikan Nota (WA) atau Unduh PDF.',
            ),
          );
        }
        return;
      }

      final profile = await CapabilityProfile.load();
      final generator = Generator(_paperSize, profile);
      final bytes = <int>[];
      final r = widget.receipt;

      bytes.addAll(generator.reset());
      try {
        final logoData = await rootBundle.load('assets/images/thermal_logo_mono.png');
        final decoded = img.decodePng(logoData.buffer.asUint8List());
        if (decoded != null) {
          final targetWidth = _paperSize == PaperSize.mm58 ? 240 : 320;
          final resized = decoded.width > targetWidth
              ? img.copyResize(decoded, width: targetWidth)
              : decoded;
          bytes.addAll(generator.imageRaster(resized, align: PosAlign.center));
        }
      } catch (_) {
        // Fallback safely to text header if printer/firmware skips raster graphics.
      }
      bytes.addAll(
        generator.text(
          'CV MADI JAYA',
          styles: const PosStyles(
            align: PosAlign.center,
            bold: true,
            width: PosTextSize.size2,
            height: PosTextSize.size1,
          ),
        ),
      );
      bytes.addAll(
        generator.text(
          'Distribusi Snack - Leles, Garut',
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
      final lineWidth = _paperSize == PaperSize.mm58 ? 32 : 48;
      final kasir = r.vehicleCode.isNotEmpty
          ? '${r.cashierName} (${r.vehicleCode})'
          : r.cashierName;
      bytes.addAll(generator.hr());
      bytes.addAll(generator.text('No   : ${r.invoiceNo}'));
      bytes.addAll(generator.text('Tgl  : ${formatThermalDateTime(r.createdAt)}'));
      bytes.addAll(generator.text('Kasir: $kasir'));
      bytes.addAll(generator.text('Toko : ${r.storeName} (${r.storeCode})'));
      bytes.addAll(generator.hr());

      for (final item in r.items) {
        bytes.addAll(
          generator.text(
            item.productName,
            styles: const PosStyles(bold: true),
          ),
        );
        bytes.addAll(
          generator.text(
            padThermalPair(
              '${formatThermalItemQty(item)} x ${formatNumberId(item.sellPricePak)}',
              formatNumberId(item.subtotal),
              width: lineWidth,
            ),
          ),
        );
      }

      if (r.bsItems.isNotEmpty) {
        bytes.addAll(generator.hr());
        bytes.addAll(
          generator.text('Retur BS:', styles: const PosStyles(bold: true)),
        );
        for (final bs in r.bsItems) {
          bytes.addAll(
            generator.text(
              padThermalPair(
                '${bs.categoryName} (${bs.qtyPak} Pak)',
                '-${formatNumberId(bs.subtotalValue)}',
                width: lineWidth,
              ),
            ),
          );
        }
      }

      bytes.addAll(generator.hr());
      bytes.addAll(
        generator.text(
          padThermalPair('Subtotal', formatNumberId(r.grossTotal), width: lineWidth),
        ),
      );
      if (r.bsDeductionTotal > 0) {
        bytes.addAll(
          generator.text(
            padThermalPair(
              'Potongan BS',
              '-${formatNumberId(r.bsDeductionTotal)}',
              width: lineWidth,
            ),
          ),
        );
      }
      if (r.depositUsed > 0) {
        bytes.addAll(
          generator.text(
            padThermalPair(
              'Pakai Deposit',
              '-${formatNumberId(r.depositUsed)}',
              width: lineWidth,
            ),
          ),
        );
      }
      bytes.addAll(generator.hr(ch: '='));
      bytes.addAll(
        generator.text(
          padThermalPair(
            'TOTAL TAGIHAN',
            formatNumberId(r.netPayable),
            width: lineWidth,
          ),
          styles: const PosStyles(bold: true),
        ),
      );
      final payLabel = switch (r.paymentMethod) {
        'cash' => 'Tunai',
        'bank_transfer' => 'Transfer',
        _ => 'Piutang',
      };
      final payVal = r.paymentMethod == 'cash' && r.cashReceived > 0
          ? formatNumberId(r.cashReceived)
          : formatNumberId(r.paidAmount);
      bytes.addAll(
        generator.text(padThermalPair(payLabel, payVal, width: lineWidth)),
      );
      if (r.changeAmount > 0) {
        bytes.addAll(
          generator.text(
            padThermalPair('Kembalian', formatNumberId(r.changeAmount), width: lineWidth),
          ),
        );
      }
      if (r.revisionCashRefund > 0) {
        bytes.addAll(
          generator.text(
            padThermalPair(
              'Kembali Revisi',
              formatNumberId(r.revisionCashRefund),
              width: lineWidth,
            ),
          ),
        );
      }
      if (r.remainingDebt > 0) {
        bytes.addAll(
          generator.text(
            padThermalPair(
              'Sisa Piutang',
              formatNumberId(r.remainingDebt),
              width: lineWidth,
            ),
          ),
        );
        if (r.dueDate != null) {
          bytes.addAll(
            generator.text('Jatuh Tempo: ${formatThermalDateOnly(r.dueDate)}'),
          );
        }
      }
      final isPaid = r.paymentStatus == 'paid' && r.remainingDebt == 0;
      bytes.addAll(
        generator.text(
          'Status: ${isPaid ? "LUNAS" : "BELUM LUNAS"}',
          styles: const PosStyles(bold: true),
        ),
      );
      bytes.addAll(generator.hr());
      bytes.addAll(
        generator.text(
          'Terima kasih atas pesanan Anda',
          styles: const PosStyles(align: PosAlign.center, bold: true),
        ),
      );
      bytes.addAll(
        generator.text(
          'Simpan nota ini sebagai bukti transaksi yang sah.',
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
      bytes.addAll(generator.feed(2));
      bytes.addAll(generator.cut());

      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (mounted) {
        Navigator.of(context).pop(
          ok
              ? const ThermalPrintOutcome(
                  printed: true,
                  message: 'Nota berhasil dicetak ke printer termal Bluetooth.',
                )
              : const ThermalPrintOutcome(
                  printed: false,
                  failed: true,
                  message:
                      'Printer tidak merespons saat mengirim data. Gunakan Bagikan Nota (WA) / Unduh PDF.',
                ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(
          ThermalPrintOutcome(
            printed: false,
            failed: true,
            message: 'Gagal mencetak ($e). Gunakan cadangan Bagikan Nota (WA).',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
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
            Row(
              children: [
                const Icon(Icons.print, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Printer Termal Bluetooth',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _loadDevices,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: AppLoadingView(message: 'Mencari printer terpasang...'),
              )
            else if (!_permissionGranted || !_btEnabled)
              AppCard(
                backgroundColor: AppColors.warningBg,
                borderColor: AppColors.warning.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      !_permissionGranted
                          ? 'Izin Bluetooth belum diberikan pada perangkat.'
                          : 'Bluetooth HP dalam keadaan mati.',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.warning,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nyalakan Bluetooth & pasangkan printer termal di Pengaturan Android, atau gunakan tombol Bagikan Nota (WA) / Unduh PDF sebagai cadangan.',
                      style: AppTypography.metadata(
                        context,
                        color: AppColors.warning,
                      ),
                    ),
                  ],
                ),
              )
            else if (_devices.isEmpty)
              const EmptyStateView(
                icon: Icons.bluetooth_searching,
                title: 'Belum Ada Printer Terpasang',
                description:
                    'Pasangkan (Pair) printer termal Bluetooth di pengaturan HP Anda terlebih dahulu, lalu tekan Segarkan.',
              )
            else ...[
              Text('Pilih Ukuran Kertas', style: AppTypography.metadata(context)),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<PaperSize>(
                  segments: const [
                    ButtonSegment(value: PaperSize.mm58, label: Text('58 mm')),
                    ButtonSegment(value: PaperSize.mm80, label: Text('80 mm')),
                  ],
                  selected: {_paperSize},
                  onSelectionChanged: (s) =>
                      setState(() => _paperSize = s.first),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Pilih Printer Bluetooth',
                style: AppTypography.metadata(context),
              ),
              const SizedBox(height: 6),
              for (final d in _devices) ...[
                AppCard(
                  onTap: () => setState(() => _selectedMac = d.macAdress),
                  borderColor: _selectedMac == d.macAdress
                      ? AppColors.primary
                      : AppColors.border,
                  backgroundColor: _selectedMac == d.macAdress
                      ? AppColors.primaryContainer.withValues(alpha: 0.5)
                      : AppColors.surface,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.print_outlined,
                        color: _selectedMac == d.macAdress
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.name,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              d.macAdress,
                              style: AppTypography.metadata(context),
                            ),
                          ],
                        ),
                      ),
                      if (_selectedMac == d.macAdress)
                        const Icon(Icons.check_circle, color: AppColors.primary),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ],
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Cetak Sekarang',
                icon: Icons.print,
                isLoading: _printing,
                onPressed: _selectedMac != null ? _printNow : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

ReceiptPrinterService createPlatformReceiptPrinter() =>
    AndroidThermalPrinterService();
