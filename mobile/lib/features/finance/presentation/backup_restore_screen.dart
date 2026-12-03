import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../cashbook/presentation/cashbook_providers.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../ocr/presentation/ocr_providers.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../stores/presentation/store_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_finance_repository.dart';
import '../domain/finance_entities.dart';
import 'finance_providers.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  BackupExportResult? _backup;
  RestoreResult? _restoreResult;
  final _restoreCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _restoreCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateBackup() async {
    setState(() => _busy = true);
    try {
      final res = await ref.read(financeRepositoryProvider).exportBackupJson();
      setState(() => _backup = res);
    } on FinanceValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyBackup() async {
    final b = _backup;
    if (b == null) return;
    await Clipboard.setData(ClipboardData(text: b.jsonString));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cadangan JSON (${b.totalRows} baris) disalin. Simpan file ini ke luar perangkat (mis. WhatsApp/Drive).',
          ),
        ),
      );
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      setState(() => _restoreCtrl.text = data!.text!);
    }
  }

  Future<void> _runRestore() async {
    final raw = _restoreCtrl.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.danger,
          content: Text('Tempel JSON cadangan terlebih dahulu.'),
        ),
      );
      return;
    }

    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Pulihkan Basis Data dari Cadangan?',
      description:
          'Sistem akan memvalidasi keutuhan struktur JSON terlebih dahulu. Jika valid, data operasional saat ini akan diganti dengan isi cadangan.',
      confirmLabel: 'Validasi & Pulihkan',
      isDangerous: true,
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _busy = true;
      _restoreResult = null;
    });
    try {
      final res =
          await ref.read(financeRepositoryProvider).restoreBackupJson(raw);
      setState(() => _restoreResult = res);

      // Refresh every active provider so UI immediately mirrors restored data.
      ref.invalidate(appSessionProvider);
      ref.invalidate(warehousesProvider);
      ref.invalidate(productsProvider);
      ref.invalidate(bsCategoriesProvider);
      ref.invalidate(vehiclesProvider);
      ref.invalidate(storesProvider);
      ref.invalidate(currentTripProvider);
      ref.invalidate(closedTripsProvider);
      ref.invalidate(fleetStockProvider);
      ref.invalidate(tripTransfersProvider);
      ref.invalidate(tripInvoicesProvider);
      ref.invalidate(allReceivablesProvider);
      ref.invalidate(bankTransfersProvider);
      ref.invalidate(tripCashSummaryProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(tripOcrDraftsProvider);
      ref.invalidate(warehouseAliasesProvider(null));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            content: Text(
              'Pemulihan berhasil: ${res.totalRowsRestored} baris dari ${res.restoredTables.length} tabel.',
            ),
          ),
        );
      }
    } on FinanceValidationException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text('Gagal memulihkan cadangan: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPrimary =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? false;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Cadangkan & Pulihkan Data')),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            44,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.warning),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Simpan file/teks cadangan di luar HP ini (misalnya Google Drive, WhatsApp Bos, atau laptop) agar data tetap aman jika HP hilang atau rusak.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1. Buat Cadangan (Backup)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Mengekspor seluruh data master, trip, stok, nota, piutang, log audit, kamus alias OCR, dan antrean kirim ke JSON terstruktur.',
                    style: AppTypography.metadata(context),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: 'Buat Cadangan JSON Sekarang',
                    icon: Icons.download_outlined,
                    isLoading: _busy,
                    onPressed: _generateBackup,
                  ),
                  if (_backup != null) ...[
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        StatusPill(
                          label: 'Skema v${_backup!.schemaVersion}',
                          tone: StatusTone.primary,
                          compact: true,
                        ),
                        Text(
                          'Total ${_backup!.totalRows} baris • ${_backup!.tableCounts.length} tabel',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTypography.tabular,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppButton(
                      label: 'Salin JSON Cadangan ke Clipboard',
                      icon: Icons.copy,
                      variant: AppButtonVariant.secondary,
                      onPressed: _copyBackup,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '2. Pulihkan Cadangan (Restore)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tempel teks JSON cadangan. Sistem memvalidasi kelengkapan tabel & integritas data sebelum menimpa basis data saat ini.',
                    style: AppTypography.metadata(context),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.paste, size: 18),
                        label: const Text('Tempel Clipboard'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _restoreCtrl.text =
                                '{"app":"madi_jaya_ops","schema_version":3,"tables":{"users":[]}}';
                          });
                        },
                        icon: const Icon(Icons.bug_report_outlined, size: 18),
                        label: const Text('Uji JSON Tidak Lengkap'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: _restoreCtrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'JSON Cadangan',
                      hintText: '{"app": "madi_jaya_ops", ...}',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: isPrimary
                        ? 'Validasi & Pulihkan Data'
                        : 'Mode Lihat (Terkunci)',
                    icon: isPrimary ? Icons.restore : Icons.lock_outline,
                    variant: AppButtonVariant.danger,
                    isLoading: _busy,
                    onPressed: isPrimary ? _runRestore : null,
                  ),
                ],
              ),
            ),
            if (_restoreResult != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.check_circle, color: AppColors.success),
                        const SizedBox(width: 8),
                        Text(
                          'Ringkasan Hasil Pemulihan',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Berhasil memulihkan ${_restoreResult!.totalRowsRestored} baris dari ${_restoreResult!.restoredTables.length} tabel.',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (_restoreResult!.skippedTables.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Tabel dilewati (tidak ada di file): ${_restoreResult!.skippedTables.join(", ")}',
                        style: AppTypography.metadata(context),
                      ),
                    ],
                    for (final w in _restoreResult!.warnings) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Catatan: $w',
                        style: AppTypography.metadata(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
