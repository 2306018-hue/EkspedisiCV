import 'package:flutter/material.dart';

import '../../../core/design_system/design_system.dart';
import 'ocr_scanner_service.dart';

class _PresetReceipt {
  const _PresetReceipt({
    required this.title,
    required this.subtitle,
    required this.photoName,
    required this.rawText,
  });

  final String title;
  final String subtitle;
  final String photoName;
  final String rawText;
}

const List<_PresetReceipt> _presets = [
  _PresetReceipt(
    title: 'Nota Pabrik Keripik Jaya (Singkatan + Typo)',
    subtitle: 'Campuran alias gudang, typo tulisan tangan, & baris non-barang',
    photoName: 'web-sim://nota_keripik_jaya_01.jpg',
    rawText: '''NOTA PENJUALAN PABRIK KERIPIK JAYA
BSRG PDS 100G 3 Bal 3500
Makaroni Bantet Keju 100 2 Bal 3200
KRP KCA ORI 4 Bal 2800
TOTAL BELANJA TERIMA KASIH''',
  ),
  _PresetReceipt(
    title: 'Nota Gudang Snack Makmur (Typo Berat)',
    subtitle: 'Menguji pita Hijau, Kuning, dan Merah + penghapusan baris footer',
    photoName: 'web-sim://nota_snack_makmur_02.jpg',
    rawText: '''GDG SNACK MAKMUR - GARUT
KCG ATM GRH 5 Bal 3000
Keripik Kaca Orignal 80 2 Bal 2800
Biskut Klpa Rnyh 1 Bal 8000
ONGKIR TRUK 50000''',
  ),
  _PresetReceipt(
    title: 'Nota Distributor Biskuit (Nama Lengkap & Dus)',
    subtitle: 'Menguji satuan Dus, nama mirip, dan normalisasi spasi',
    photoName: 'web-sim://nota_biskuit_03.jpg',
    rawText: '''WFR CKLT MINI 2 Dus 7500
Biskuit Kelapa Renyah   3 Bal 8000
Basreng   Pedas   100g 1 Bal 3500''',
  ),
];

class WebOcrScannerService implements OcrScannerService {
  @override
  Future<OcrScanResult?> scanWarehouseReceipt(BuildContext context) async {
    return showModalBottomSheet<OcrScanResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const _WebOcrSimulatorSheet(),
    );
  }
}

class _WebOcrSimulatorSheet extends StatefulWidget {
  const _WebOcrSimulatorSheet();

  @override
  State<_WebOcrSimulatorSheet> createState() => _WebOcrSimulatorSheetState();
}

class _WebOcrSimulatorSheetState extends State<_WebOcrSimulatorSheet> {
  final _textCtrl = TextEditingController(text: _presets.first.rawText);
  String _photoPath = _presets.first.photoName;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        bottomInset + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.document_scanner_outlined,
                    color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Simulator Pindai Nota Gudang (Chrome)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pilih contoh hasil pembacaan ML Kit atau tempel teks nota Anda sendiri:',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final preset in _presets) ...[
              AppCard(
                padding: const EdgeInsets.all(10),
                borderColor: _photoPath == preset.photoName
                    ? AppColors.primary
                    : AppColors.border,
                backgroundColor: _photoPath == preset.photoName
                    ? AppColors.primaryContainer.withValues(alpha: 0.4)
                    : AppColors.surface,
                onTap: () => setState(() {
                  _photoPath = preset.photoName;
                  _textCtrl.text = preset.rawText;
                }),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preset.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(preset.subtitle, style: AppTypography.metadata(context)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            TextField(
              controller: _textCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Teks Mentah Hasil OCR',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Proses Pencocokan Barang',
              icon: Icons.auto_fix_high,
              onPressed: () {
                final text = _textCtrl.text.trim();
                if (text.isEmpty) return;
                Navigator.of(context).pop(
                  OcrScanResult(photoPath: _photoPath, rawText: text),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

OcrScannerService createPlatformOcrScanner() => WebOcrScannerService();
