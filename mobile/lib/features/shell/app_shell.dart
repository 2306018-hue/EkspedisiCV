import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/design_system/design_system.dart';
import '../../core/router/app_router.dart';
import 'app_session_provider.dart';
import 'top_status_bar.dart';

/// Adaptive AppShell:
/// - Phones (<600dp): 5 Bottom Tabs + Bottom-Right Scan FAB + 1-row TopStatusBar
/// - Tablets (>=600dp): Left NavigationRail with prominent Scan button + TopStatusBar
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onCenterScanPressed(BuildContext context, AppShellState? shellState) {
    final isBos = shellState?.isBos ?? false;
    final isPrimaryWriter = shellState?.isPrimaryWriter ?? true;
    final tripPhase = shellState?.tripPhase ?? 'none';

    if (!isPrimaryWriter) {
      _showInfoSheet(
        context,
        icon: Icons.visibility_outlined,
        iconBg: AppColors.warningBg,
        iconColor: AppColors.warning,
        title: 'Perangkat dalam Mode Lihat',
        message:
            'Pencatatan penjualan, pindah mobil, dan transaksi lapangan terkunci pada HP Utama Pencatat agar tidak terjadi pencatatan ganda.',
        primaryLabel: 'Mengerti',
        onPrimary: (sheetCtx) => Navigator.of(sheetCtx).pop(),
      );
      return;
    }

    if (tripPhase == 'none') {
      _showInfoSheet(
        context,
        icon: Icons.qr_code_scanner,
        iconBg: AppColors.primaryContainer,
        iconColor: AppColors.primary,
        title: 'Perjalanan Belum Aktif',
        message: isBos
            ? 'Mulai perjalanan baru dari halaman Beranda terlebih dahulu sebelum melayani scan QR toko.'
            : 'Menunggu Bos membuka perjalanan aktif terlebih dahulu sebelum melayani toko lewat scan QR.',
        primaryLabel: isBos ? 'Ke Beranda' : 'Mengerti',
        onPrimary: (sheetCtx) {
          Navigator.of(sheetCtx).pop();
          if (isBos && navigationShell.currentIndex != 0) {
            navigationShell.goBranch(0);
          }
        },
        secondaryLabel: isBos ? 'Tutup' : null,
      );
      return;
    }

    if (tripPhase == 'prep' && isBos) {
      _showInfoSheet(
        context,
        icon: Icons.document_scanner_outlined,
        iconBg: AppColors.primaryContainer,
        iconColor: AppColors.primary,
        title: 'Persiapan Gudang',
        message:
            'Perjalanan masih dalam tahap persiapan. Pindai nota gudang dengan OCR atau gunakan input pembelian manual.',
        primaryLabel: 'Pindai Nota (OCR)',
        onPrimary: (sheetCtx) {
          Navigator.of(sheetCtx).pop();
          context.push(AppRoutes.ocrPurchase);
        },
        secondaryLabel: 'Input Manual',
        onSecondary: (sheetCtx) {
          Navigator.of(sheetCtx).pop();
          context.push(AppRoutes.warehousePurchase);
        },
      );
      return;
    }

    if (tripPhase == 'prep' && !isBos) {
      _showInfoSheet(
        context,
        icon: Icons.hourglass_top,
        iconBg: AppColors.warningBg,
        iconColor: AppColors.warning,
        title: 'Menunggu Perjalanan Dimulai',
        message:
            'Bos sedang menyiapkan muatan gudang. Layanan scan QR toko aktif setelah perjalanan dimulai.',
        primaryLabel: 'Mengerti',
        onPrimary: (sheetCtx) => Navigator.of(sheetCtx).pop(),
      );
      return;
    }

    context.push(AppRoutes.posVisit);
  }

  void _showInfoSheet(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String message,
    required String primaryLabel,
    required void Function(BuildContext sheetContext) onPrimary,
    String? secondaryLabel,
    void Function(BuildContext sheetContext)? onSecondary,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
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
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: iconColor),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(sheetContext).textTheme.titleMedium
                          ?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: AppTypography.metadata(sheetContext)),
              const SizedBox(height: AppSpacing.lg),
              if (secondaryLabel != null)
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: secondaryLabel,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => onSecondary != null
                            ? onSecondary(sheetContext)
                            : Navigator.of(sheetContext).pop(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: primaryLabel,
                        onPressed: () => onPrimary(sheetContext),
                      ),
                    ),
                  ],
                )
              else
                AppButton(
                  label: primaryLabel,
                  onPressed: () => onPrimary(sheetContext),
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
    final shellState = sessionAsync.value;
    final currentIndex = navigationShell.currentIndex;
    final isPrimaryWriter = shellState?.isPrimaryWriter ?? true;
    final isNavHidden = ref.watch(navHiddenProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= AppBreakpoints.tablet;

        final bodyContent = sessionAsync.when(
          loading: () => const AppLoadingView(
            message: 'Menyiapkan basis data lokal...',
          ),
          error: (error, _) => AppErrorView(
            message: 'Gagal memuat penyimpanan lokal: $error',
            onRetry: () => ref.read(appSessionProvider.notifier).refresh(),
          ),
          data: (state) => Column(
            children: [
              TopStatusBar(state: state),
              const Divider(height: 1),
              Expanded(
                child: Stack(
                  children: [
                    navigationShell,
                    if (isNavHidden)
                      Positioned(
                        right: isTablet ? null : 12,
                        left: isTablet ? 12 : null,
                        bottom: 12,
                        child: SafeArea(
                          top: false,
                          child: Material(
                            color: AppColors.primary,
                            elevation: 4,
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              onTap: () => ref
                                  .read(navHiddenProvider.notifier)
                                  .setHidden(false),
                              borderRadius: BorderRadius.circular(999),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isTablet
                                          ? Icons.keyboard_arrow_right
                                          : Icons.keyboard_arrow_up,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'Tampilkan Menu',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );

        if (isTablet) {
          return Scaffold(
            backgroundColor: AppColors.canvas,
            body: SafeArea(
              child: Row(
                children: [
                  if (!isNavHidden) ...[
                    _TabletNavigationRail(
                      selectedIndex: currentIndex,
                      isPrimaryWriter: isPrimaryWriter,
                      onSelectTab: (index) => navigationShell.goBranch(
                        index,
                        initialLocation: currentIndex == index,
                      ),
                      onScanPressed: () =>
                          _onCenterScanPressed(context, shellState),
                      onHideNav: () =>
                          ref.read(navHiddenProvider.notifier).setHidden(true),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(child: bodyContent),
                ],
              ),
            ),
          );
        }

        final showPhoneScanFab = !isNavHidden && currentIndex != 4;

        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: SafeArea(bottom: false, child: bodyContent),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
          floatingActionButton: showPhoneScanFab
              ? _PhoneScanFab(
                  isEnabled: isPrimaryWriter,
                  onPressed: () => _onCenterScanPressed(context, shellState),
                )
              : null,
          bottomNavigationBar: isNavHidden
              ? null
              : SafeArea(
                  top: false,
                  child: Container(
                    height: 66,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: Row(
                      children: [
                        _NavTabItem(
                          label: 'Beranda',
                          icon: Icons.home_outlined,
                          selectedIcon: Icons.home,
                          selected: currentIndex == 0,
                          onTap: () => navigationShell.goBranch(
                            0,
                            initialLocation: currentIndex == 0,
                          ),
                        ),
                        _NavTabItem(
                          label: 'Stok',
                          icon: Icons.inventory_2_outlined,
                          selectedIcon: Icons.inventory_2,
                          selected: currentIndex == 1,
                          onTap: () => navigationShell.goBranch(
                            1,
                            initialLocation: currentIndex == 1,
                          ),
                        ),
                        _NavTabItem(
                          label: 'Katalog',
                          icon: Icons.photo_library_outlined,
                          selectedIcon: Icons.photo_library,
                          selected: currentIndex == 2,
                          onTap: () => navigationShell.goBranch(
                            2,
                            initialLocation: currentIndex == 2,
                          ),
                        ),
                        _NavTabItem(
                          label: 'Transaksi',
                          icon: Icons.receipt_long_outlined,
                          selectedIcon: Icons.receipt_long,
                          selected: currentIndex == 3,
                          onTap: () => navigationShell.goBranch(
                            3,
                            initialLocation: currentIndex == 3,
                          ),
                        ),
                        _NavTabItem(
                          label: 'Lainnya',
                          icon: Icons.grid_view_outlined,
                          selectedIcon: Icons.grid_view,
                          selected: currentIndex == 4,
                          onTap: () => navigationShell.goBranch(
                            4,
                            initialLocation: currentIndex == 4,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30,
                          color: AppColors.border,
                        ),
                        Tooltip(
                          message: 'Sembunyikan Menu',
                          child: InkWell(
                            onTap: () => ref
                                .read(navHiddenProvider.notifier)
                                .setHidden(true),
                            child: const SizedBox(
                              width: 26,
                              height: double.infinity,
                              child: Icon(
                                Icons.keyboard_arrow_down,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _TabletNavigationRail extends StatelessWidget {
  const _TabletNavigationRail({
    required this.selectedIndex,
    required this.isPrimaryWriter,
    required this.onSelectTab,
    required this.onScanPressed,
    required this.onHideNav,
  });

  final int selectedIndex;
  final bool isPrimaryWriter;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onScanPressed;
  final VoidCallback onHideNav;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Material(
              color: isPrimaryWriter ? AppColors.primary : AppColors.border,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onScanPressed,
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 60,
                  width: double.infinity,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isPrimaryWriter
                            ? Icons.qr_code_scanner
                            : Icons.lock_outline,
                        color: isPrimaryWriter
                            ? Colors.white
                            : AppColors.textSecondary,
                        size: 22,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Scan',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isPrimaryWriter
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelectTab,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.primaryContainer,
              labelType: NavigationRailLabelType.all,
              selectedIconTheme: const IconThemeData(color: AppColors.primary),
              unselectedIconTheme:
                  const IconThemeData(color: AppColors.textSecondary),
              selectedLabelTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
              unselectedLabelTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: Text('Beranda'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2),
                  label: Text('Stok'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.photo_library_outlined),
                  selectedIcon: Icon(Icons.photo_library),
                  label: Text('Katalog'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(Icons.receipt_long),
                  label: Text('Transaksi'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view),
                  label: Text('Lainnya'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: InkWell(
              onTap: onHideNav,
              borderRadius: BorderRadius.circular(10),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.keyboard_arrow_left,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    Text(
                      'Tutup',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneScanFab extends StatelessWidget {
  const _PhoneScanFab({
    required this.isEnabled,
    required this.onPressed,
  });

  final bool isEnabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final bgColor = isEnabled ? AppColors.primary : AppColors.border;
    final fgColor = isEnabled ? Colors.white : AppColors.textSecondary;

    return Tooltip(
      message: isEnabled ? 'Pindai QR Toko / Nota' : 'Terkunci (Mode Lihat)',
      child: FloatingActionButton.extended(
        heroTag: 'phone_scan_qr_fab',
        onPressed: onPressed,
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        icon: Icon(
          isEnabled ? Icons.qr_code_scanner : Icons.lock_outline,
          size: 20,
        ),
        label: Text(
          isEnabled ? 'Scan QR' : 'Terkunci',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 20,
                  color: color,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
