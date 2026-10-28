import 'package:flutter/material.dart';

import '../../core/design_system/design_system.dart';
import 'app_session_provider.dart';

/// Compact 1-row persistent top status strip with MJ brand badge, Mode Lihat banner,
/// and optional bottom-navigation hide toggle.
class TopStatusBar extends StatelessWidget {
  const TopStatusBar({
    super.key,
    required this.state,
    this.isNavHidden = false,
    this.onToggleNav,
  });

  final AppShellState state;
  final bool isNavHidden;
  final VoidCallback? onToggleNav;

  @override
  Widget build(BuildContext context) {
    final trip = state.openTrip;
    final String tripLabel;
    final StatusTone tripTone;
    if (trip == null) {
      tripLabel = 'Belum Ada Trip';
      tripTone = StatusTone.neutral;
    } else if (trip.status == 'prep') {
      tripLabel = 'Persiapan • ${trip.vehicleCount} Mobil';
      tripTone = StatusTone.warning;
    } else {
      tripLabel = 'Trip Aktif • ${trip.vehicleCount} Mobil';
      tripTone = StatusTone.primary;
    }

    final (String syncLabel, StatusTone syncTone, IconData syncIcon) =
        !state.isOnline
            ? ('Mode Offline', StatusTone.warning, Icons.wifi_off)
            : state.health.failedSyncCount > 0
                ? ('Gagal Kirim', StatusTone.danger, Icons.sync_problem)
                : state.health.pendingSyncCount > 0
                    ? (
                        '${state.health.pendingSyncCount} Antrean',
                        StatusTone.warning,
                        Icons.cloud_upload_outlined,
                      )
                    : (
                        'Tersimpan',
                        StatusTone.success,
                        Icons.check_circle_outline,
                      );

    final roleText = state.isBos ? 'Bos' : 'Kru';
    final deviceLabel = state.isPrimaryWriter
        ? 'HP Utama • $roleText'
        : 'Mode Lihat • $roleText';
    final deviceTone =
        state.isPrimaryWriter ? StatusTone.primary : StatusTone.warning;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          child: Row(
            children: [
              const MadiJayaLogo(size: 28, compact: true),
              const SizedBox(width: 6),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      StatusPill(
                        label: tripLabel,
                        tone: tripTone,
                        compact: true,
                      ),
                      const SizedBox(width: 6),
                      StatusPill(
                        label: syncLabel,
                        tone: syncTone,
                        compact: true,
                        icon: syncIcon,
                      ),
                      const SizedBox(width: 6),
                      StatusPill(
                        label: deviceLabel,
                        tone: deviceTone,
                        compact: true,
                        icon: state.isPrimaryWriter
                            ? Icons.smartphone
                            : Icons.visibility_outlined,
                      ),
                    ],
                  ),
                ),
              ),
              if (onToggleNav != null) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: isNavHidden
                      ? 'Tampilkan Menu Bawah'
                      : 'Sembunyikan Menu Bawah',
                  child: InkWell(
                    onTap: onToggleNav,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Icon(
                        isNavHidden
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!state.isPrimaryWriter)
          Container(
            width: double.infinity,
            color: AppColors.warningBg,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 6,
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 15,
                  color: AppColors.warning,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Mode Lihat: pencatatan transaksi hanya dapat dilakukan dari HP Utama.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
