import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../shell/app_session_provider.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Keluar dari Aplikasi?',
      description:
          'Data offline yang sudah tersimpan di HP tetap aman. Anda dapat masuk kembali menggunakan akun Bos atau Kru.',
      confirmLabel: 'Keluar',
      isDangerous: true,
    );
    if (confirmed) {
      await ref.read(loginControllerProvider.notifier).logout();
    }
  }

  void _openWarehousePurchase(BuildContext context, AppShellState state) {
    if (state.openTrip == null) {
      showModalBottomSheet<void>(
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
                const SheetHeader(
                  title: 'Belum Ada Perjalanan Aktif',
                  subtitle:
                      'Buat perjalanan terlebih dahulu di tab Beranda sebelum mencatat pembelian gudang.',
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Tutup',
                        variant: AppButtonVariant.secondary,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Ke Beranda',
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          context.go(AppRoutes.home);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }

    showModalBottomSheet<void>(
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
              const SheetHeader(
                title: 'Pembelian Gudang',
                subtitle: 'Pilih cara pencatatan pembelian dari gudang pemasok:',
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Pindai Foto Nota (OCR)',
                icon: Icons.document_scanner_outlined,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.push(AppRoutes.ocrPurchase);
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: 'Input Pembelian Manual',
                icon: Icons.edit_note,
                variant: AppButtonVariant.secondary,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  context.push(AppRoutes.warehousePurchase);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(appSessionProvider);

    return sessionAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat informasi perangkat: $err',
        onRetry: () => ref.read(appSessionProvider.notifier).refresh(),
      ),
      data: (state) {
        final shortDeviceId = state.session.deviceId.length > 8
            ? state.session.deviceId.substring(0, 8)
            : state.session.deviceId;

        return ResponsiveContent(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              84,
            ),
            children: [
              ResponsiveGrid(
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.person_outline,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.session.userName ?? 'Pengguna Aktif',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  StatusPill(
                                    label: state.isBos
                                        ? 'Peran: Bos (Pengelola)'
                                        : 'Peran: Kru (Lapangan)',
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Keluar Akun',
                          icon: Icons.logout,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => _confirmLogout(context, ref),
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status Perangkat',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _InfoRow(
                          label: 'ID Perangkat',
                          value: shortDeviceId,
                        ),
                        const Divider(height: 18),
                        _InfoRow(
                          label: 'Peran Perangkat',
                          value: state.isPrimaryWriter
                              ? 'HP Utama Pencatat'
                              : 'Mode Lihat (Read-Only)',
                        ),
                        const Divider(height: 18),
                        _InfoRow(
                          label: 'Antrean Kirim',
                          value: state.health.pendingSyncCount == 0
                              ? 'Semua Tersinkron'
                              : '${state.health.pendingSyncCount} data menunggu',
                        ),
                        if (!kReleaseMode) ...[
                          const Divider(height: 18),
                          _InfoRow(
                            label: 'Lingkungan',
                            value: state.health.isWebMode
                                ? 'Pratinjau Web'
                                : 'Android Offline',
                          ),
                          const Divider(height: 18),
                          _InfoRow(
                            label: 'Basis Data Lokal',
                            value: '${state.health.tableCount} tabel siap',
                          ),
                          const Divider(height: 18),
                          Text(
                            'Status Pencatat',
                            style: AppTypography.metadata(context),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: true,
                                  label: Text(
                                    'HP Utama',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  icon: Icon(Icons.smartphone, size: 18),
                                ),
                                ButtonSegment(
                                  value: false,
                                  label: Text(
                                    'Mode Lihat',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  icon: Icon(Icons.visibility_outlined, size: 18),
                                ),
                              ],
                              selected: {state.isPrimaryWriter},
                              onSelectionChanged: (selected) {
                                ref
                                    .read(appSessionProvider.notifier)
                                    .setPreviewPrimaryWriter(selected.first);
                              },
                            ),
                          ),
                          const Divider(height: 18),
                          Text(
                            'Status Koneksi (Simulasi)',
                            style: AppTypography.metadata(context),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: true,
                                  label: Text(
                                    'Online',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  icon: Icon(Icons.wifi, size: 18),
                                ),
                                ButtonSegment(
                                  value: false,
                                  label: Text(
                                    'Offline',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  icon: Icon(Icons.wifi_off, size: 18),
                                ),
                              ],
                              selected: {state.isOnline},
                              onSelectionChanged: (selected) {
                                ref
                                    .read(appSessionProvider.notifier)
                                    .setPreviewOnlineStatus(selected.first);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isBos) ...[
                AppCard(
                  onTap: () => context.push(AppRoutes.masterData),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.category_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Data Master (Khusus Bos)',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Kelola Produk Snack, Kategori BS, Armada Mobil, dan Gudang Pemasok.',
                              style: AppTypography.metadata(context),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Menu Operasional Lainnya',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _MenuCapabilityRow(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Buku Kas & Biaya Jalan',
                      subtitle:
                          'Hitung kas wajib setor & catat pengeluaran perjalanan',
                      onTap: () => context.push(AppRoutes.cashbook),
                    ),
                    const Divider(height: 20),
                    _MenuCapabilityRow(
                      icon: Icons.sync_outlined,
                      title: 'Status Kirim & HP Utama',
                      subtitle: 'Antrean sinkronisasi & serah terima HP Utama',
                      onTap: () => context.push(AppRoutes.syncDevice),
                    ),
                    if (state.isBos) ...[
                      const Divider(height: 20),
                      _MenuCapabilityRow(
                        icon: Icons.receipt_outlined,
                        title: 'Pembelian Gudang (Manual / OCR)',
                        subtitle:
                            'Input manual atau pindai foto nota dengan verifikasi warna',
                        onTap: () => _openWarehousePurchase(context, state),
                      ),
                      const Divider(height: 20),
                      _MenuCapabilityRow(
                        icon: Icons.menu_book_outlined,
                        title: 'Kamus Alias & Evaluasi OCR',
                        subtitle:
                            'Padanan nama barang per gudang & simulasi A/B/C',
                        onTap: () => context.push(AppRoutes.ocrAliases),
                      ),
                      const Divider(height: 20),
                      _MenuCapabilityRow(
                        icon: Icons.fact_check_outlined,
                        title: 'Rekonsiliasi, Laba, Komisi & Tutup Trip',
                        subtitle:
                            'Hitung kas wajib setor, komisi & kunci perjalanan',
                        onTap: () => context.push(AppRoutes.tripClosing),
                      ),
                      const Divider(height: 20),
                      _MenuCapabilityRow(
                        icon: Icons.backup_outlined,
                        title: 'Cadangkan & Pulihkan Data',
                        subtitle: 'Salinan basis data lokal & pemulihan',
                        onTap: () => context.push(AppRoutes.backupRestore),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: AppTypography.metadata(context))),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: AppTypography.tabular,
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuCapabilityRow extends StatelessWidget {
  const _MenuCapabilityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.metadata(context)),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
