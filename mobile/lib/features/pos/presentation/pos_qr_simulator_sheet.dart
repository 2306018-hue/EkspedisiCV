import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../stores/domain/store_entities.dart';
import '../../stores/presentation/store_providers.dart';

/// Web-compatible QR scanner simulation dialog (mirrors camera viewfinder UX
/// and returns a valid store qr_token).
class PosQrSimulatorSheet extends ConsumerStatefulWidget {
  const PosQrSimulatorSheet({super.key});

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const PosQrSimulatorSheet(),
    );
  }

  @override
  ConsumerState<PosQrSimulatorSheet> createState() =>
      _PosQrSimulatorSheetState();
}

class _PosQrSimulatorSheetState extends ConsumerState<PosQrSimulatorSheet> {
  final _qrInputCtrl = TextEditingController();

  @override
  void dispose() {
    _qrInputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storesAsync = ref.watch(storesProvider);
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
                const Icon(Icons.qr_code_scanner, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Pindai QR Toko (Simulasi Web)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 18,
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
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.textPrimary,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
              child: const Column(
                children: [
                  Icon(Icons.qr_code_2, size: 56, color: Colors.white),
                  SizedBox(height: 6),
                  Text(
                    'Arahkan kamera ke stiker QR toko atau ketuk salah satu toko di bawah untuk simulasi scan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _qrInputCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Atau tempel token QR',
                      hintText: 'MJ-TOKO-001-BAROKAH',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      final token = _qrInputCtrl.text.trim();
                      if (token.isNotEmpty) {
                        Navigator.of(context).pop(token);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                    child: const Text('Pakai'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Pilih Stiker QR Toko:',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            storesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => Text('Gagal memuat toko: $err'),
              data: (stores) {
                final active = stores.where((s) => s.isActive).toList();
                return Column(
                  children: [
                    for (final StoreEntity s in active)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 10,
                          ),
                          onTap: () => Navigator.of(context).pop(s.qrToken),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.qr_code,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${s.code} • ${s.qrToken}',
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
                      ),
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
