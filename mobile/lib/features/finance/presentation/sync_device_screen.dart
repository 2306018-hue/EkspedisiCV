import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_finance_repository.dart';
import '../domain/finance_entities.dart';
import 'finance_providers.dart';

class SyncDeviceScreen extends ConsumerStatefulWidget {
  const SyncDeviceScreen({super.key});

  @override
  ConsumerState<SyncDeviceScreen> createState() => _SyncDeviceScreenState();
}

class _SyncDeviceScreenState extends ConsumerState<SyncDeviceScreen> {
  bool _processing = false;

  Future<void> _runSync() async {
    setState(() => _processing = true);
    try {
      final result = await ref.read(financeRepositoryProvider).processSyncQueue();
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(appSessionProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                result.failedCount > 0 ? AppColors.warning : null,
            content: Text(result.message),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.danger, content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _testDuplicateRetry(SyncQueueEntry entry) async {
    setState(() => _processing = true);
    try {
      final result = await ref
          .read(financeRepositoryProvider)
          .simulateDuplicateRetry(entry.id);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                result.failedCount > 0 ? AppColors.warning : AppColors.success,
            content: Text(result.message),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _openHandoverSheet(HandoverStatusInfo info) async {
    final takingOver = !info.isPrimaryWriter;
    final unsentCount = info.pendingSyncCount + info.failedSyncCount;

    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _HandoverReasonSheet(
        takingOver: takingOver,
        unsentCount: unsentCount,
        deviceId: info.deviceId,
      ),
    );
    if (reason == null || !mounted) return;

    try {
      await ref.read(financeRepositoryProvider).handoverPrimaryDevice(
            makeThisDevicePrimary: takingOver,
            reason: reason,
          );
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(appSessionProvider);
      ref.invalidate(currentTripProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              takingOver
                  ? 'Perangkat ini sekarang menjadi HP Utama Pencatat.'
                  : 'Perangkat ini dialihkan ke Mode Lihat.',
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(syncQueueProvider);
    final handoverAsync = ref.watch(handoverStatusProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Status Kirim & HP Utama')),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            44,
          ),
          children: [
            handoverAsync.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat status perangkat: $err',
                onRetry: () => ref.invalidate(handoverStatusProvider),
              ),
              data: (info) {
                final shortDev = info.deviceId.length > 10
                    ? info.deviceId.substring(0, 10)
                    : info.deviceId;
                return AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            label: info.isPrimaryWriter
                                ? 'HP Utama Pencatat'
                                : 'Mode Lihat (Terkunci)',
                            tone: info.isPrimaryWriter
                                ? StatusTone.success
                                : StatusTone.warning,
                            icon: info.isPrimaryWriter
                                ? Icons.verified_user_outlined
                                : Icons.visibility_outlined,
                          ),
                          StatusPill(
                            label: info.isOnline ? 'Online' : 'Offline',
                            tone: info.isOnline
                                ? StatusTone.primary
                                : StatusTone.danger,
                            icon: info.isOnline ? Icons.wifi : Icons.wifi_off,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'ID Perangkat: $shortDev',
                        style: AppTypography.metadata(context),
                      ),
                      if (info.openTripCode != null)
                        Text(
                          'Trip Berjalan: ${info.openTripCode} • Pencatat Terdaftar: ${info.openTripPrimaryDeviceId == info.deviceId ? "Perangkat Ini" : (info.openTripPrimaryDeviceId ?? "-")}',
                          style: AppTypography.metadata(context),
                        ),
                      if (info.isBos) ...[
                        const Divider(height: 20),
                        Text(
                          'Serah Terima HP Utama (Khusus Bos)',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Hanya 1 perangkat aktif yang boleh mencatat transaksi per perjalanan agar tidak terjadi penjualan ganda saat offline.',
                          style: AppTypography.metadata(context),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: info.isPrimaryWriter
                              ? 'Serahkan Status HP Utama'
                              : 'Jadikan HP Ini sebagai HP Utama',
                          icon: Icons.swap_horiz,
                          variant: info.isPrimaryWriter
                              ? AppButtonVariant.secondary
                              : AppButtonVariant.primary,
                          onPressed: () => _openHandoverSheet(info),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.md),
            queueAsync.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat antrean sinkronisasi: $err',
                onRetry: () => ref.invalidate(syncQueueProvider),
              ),
              data: (items) {
                final pendingCount = items
                    .where((i) => i.status == 'pending' || i.status == 'syncing')
                    .length;
                final failedCount =
                    items.where((i) => i.status == 'failed').length;
                final syncedCount =
                    items.where((i) => i.status == 'synced').length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Antrean Sinkronisasi Data',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _CountStat(
                                label: 'Menunggu',
                                count: pendingCount,
                                color: AppColors.warning,
                              ),
                              _CountStat(
                                label: 'Gagal',
                                count: failedCount,
                                color: AppColors.danger,
                              ),
                              _CountStat(
                                label: 'Terkirim',
                                count: syncedCount,
                                color: AppColors.success,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppButton(
                            label: 'Kirim Antrean Sekarang',
                            icon: Icons.cloud_upload_outlined,
                            isLoading: _processing,
                            onPressed: _runSync,
                          ),
                          if (items.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xs),
                            AppButton(
                              label: 'Uji Kirim Ulang (Anti-Duplikat)',
                              icon: Icons.replay_outlined,
                              variant: AppButtonVariant.secondary,
                              onPressed: _processing
                                  ? null
                                  : () => _testDuplicateRetry(items.first),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (items.isEmpty)
                      const EmptyStateView(
                        icon: Icons.cloud_done_outlined,
                        title: 'Antrean Kosong',
                        description:
                            'Setiap nota toko, pelunasan piutang, pindah mobil, atau biaya jalan baru akan tercatat aman di antrean ini.',
                      )
                    else
                      for (final item in items) ...[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.entityLabel,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  StatusPill(
                                    label: switch (item.status) {
                                      'synced' => 'Terkirim',
                                      'failed' => 'Gagal',
                                      _ => 'Menunggu Sinyal',
                                    },
                                    tone: switch (item.status) {
                                      'synced' => StatusTone.success,
                                      'failed' => StatusTone.danger,
                                      _ => StatusTone.warning,
                                    },
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Kode Unik: ${item.shortUuid} • Percobaan: ${item.retryCount}x',
                                style: AppTypography.metadata(context),
                              ),
                              Text(
                                'Dibuat: ${item.createdAt.substring(0, 16).replaceAll("T", " ")}',
                                style: AppTypography.metadata(context),
                              ),
                              if (item.lastError != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  item.lastError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.danger,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CountStat extends StatelessWidget {
  const _CountStat({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: AppTypography.tabular,
          ),
        ),
        Text(label, style: AppTypography.metadata(context)),
      ],
    );
  }
}

class _HandoverReasonSheet extends StatefulWidget {
  const _HandoverReasonSheet({
    required this.takingOver,
    required this.unsentCount,
    required this.deviceId,
  });

  final bool takingOver;
  final int unsentCount;
  final String deviceId;

  @override
  State<_HandoverReasonSheet> createState() => _HandoverReasonSheetState();
}

class _HandoverReasonSheetState extends State<_HandoverReasonSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.lg + bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.takingOver
                  ? 'Ambil Alih Sebagai HP Utama?'
                  : 'Serahkan Status HP Utama?',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            if (widget.unsentCount > 0) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'PERINGATAN: Masih ada ${widget.unsentCount} data di perangkat ini yang belum terkirim ke server. Pastikan data sudah disinkronkan atau dicadangkan terlebih dahulu!',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
            Text(
              widget.takingOver
                  ? 'Perangkat sebelumnya wajib dipastikan berhenti mencatat transaksi agar tidak terjadi penjualan ganda.'
                  : 'Setelah diserahkan, perangkat ini berubah menjadi Mode Lihat (hanya baca) sampai diambil alih kembali.',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in const [
                  'HP utama sebelumnya baterai habis / rusak',
                  'Pergantian shift pencatat konvoi',
                  'Pindah pencatatan ke perangkat Bos',
                ])
                  ActionChip(
                    label: Text(r, style: const TextStyle(fontSize: 12)),
                    onPressed: () => setState(() => _ctrl.text = r),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _ctrl,
              decoration: const InputDecoration(
                labelText: 'Alasan Serah Terima (Wajib)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: widget.takingOver
                  ? 'Aktifkan sebagai HP Utama'
                  : 'Alihkan ke Mode Lihat',
              variant: !widget.takingOver
                  ? AppButtonVariant.danger
                  : AppButtonVariant.primary,
              onPressed: () {
                if (_ctrl.text.trim().isEmpty) {
                  setState(() => _error = 'Alasan serah terima wajib diisi.');
                  return;
                }
                Navigator.of(context).pop(_ctrl.text.trim());
              },
            ),
          ],
        ),
      ),
    );
  }
}
