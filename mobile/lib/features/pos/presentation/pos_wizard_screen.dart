import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import 'pos_providers.dart';
import 'pos_step1_store.dart';
import 'pos_step2_catalog.dart';
import 'pos_step3_bs.dart';
import 'pos_step4_payment.dart';

class PosWizardScreen extends ConsumerStatefulWidget {
  const PosWizardScreen({super.key, this.initialStoreId});

  final int? initialStoreId;

  @override
  ConsumerState<PosWizardScreen> createState() => _PosWizardScreenState();
}

class _PosWizardScreenState extends ConsumerState<PosWizardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final notifier = ref.read(posWizardProvider.notifier);
      notifier.reset();
      if (widget.initialStoreId != null && widget.initialStoreId! > 0) {
        final condition = await ref
            .read(posRepositoryProvider)
            .getStoreConditionById(widget.initialStoreId!);
        if (condition != null && mounted) {
          notifier.selectStore(
            condition,
            entryMethod: 'manual_code',
            manualCodeReason: 'Dari Profil Toko',
          );
        }
      }
    });
  }

  Future<void> _exitPos() async {
    final wiz = ref.read(posWizardProvider);
    if (wiz.cartLines.isNotEmpty || wiz.bsLines.isNotEmpty) {
      final confirm = await ConfirmBottomSheet.show(
        context,
        title: 'Keluar dari Layanan Toko?',
        description:
            'Barang di keranjang dan daftar retur BS belum disimpan. Lanjutkan keluar?',
        confirmLabel: 'Ya, Keluar',
        isDangerous: true,
      );
      if (!confirm || !mounted) return;
    }
    if (mounted) context.pop();
  }

  Future<void> _handleBack() async {
    final wiz = ref.read(posWizardProvider);
    if (wiz.step > 1) {
      if (wiz.step == 3 && wiz.visitMode == 'bs_return_only') {
        ref.read(posWizardProvider.notifier).goToStep(1);
      } else {
        ref.read(posWizardProvider.notifier).goToStep(wiz.step - 1);
      }
      return;
    }
    await _exitPos();
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(currentTripProvider).value;
    final wiz = ref.watch(posWizardProvider);

    if (trip == null || !trip.isActive) {
      return Scaffold(
        appBar: AppBar(title: const Text('Layanan Toko')),
        body: const EmptyStateView(
          icon: Icons.route_outlined,
          title: 'Perjalanan Belum Aktif',
          description:
              'Layanan POS toko hanya tersedia saat status perjalanan Aktif.',
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Keluar dari POS',
            onPressed: _exitPos,
            icon: const Icon(Icons.arrow_back),
          ),
          title: Text(
            wiz.store != null
                ? 'Layani • ${wiz.store!.storeName}'
                : 'Layanan Toko',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Column(
              children: [
                _StepIndicatorBar(
                  currentStep: wiz.step,
                  onTapCompletedStep: (targetStep) {
                    if (targetStep == 2 && wiz.visitMode == 'bs_return_only') {
                      return;
                    }
                    ref.read(posWizardProvider.notifier).goToStep(targetStep);
                  },
                ),
                const Divider(height: 1),
              ],
            ),
          ),
        ),
        body: ResponsiveContent(
          child: switch (wiz.step) {
            1 => PosStep1Store(
                tripId: trip.id,
                onCompletedNonSale: () => context.pop(),
              ),
            2 => PosStep2Catalog(tripId: trip.id),
            3 => PosStep3Bs(
                tripId: trip.id,
                onStandaloneSaved: () => context.pop(),
              ),
            _ => PosStep4Payment(
                tripId: trip.id,
                onInvoiceCreated: (invoiceId) {
                  context.pushReplacement('/pos/receipt/$invoiceId');
                },
              ),
          },
        ),
      ),
    );
  }
}

class _StepIndicatorBar extends StatelessWidget {
  const _StepIndicatorBar({
    required this.currentStep,
    required this.onTapCompletedStep,
  });

  final int currentStep;
  final ValueChanged<int> onTapCompletedStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['1. Toko', '2. Barang', '3. Retur BS', '4. Bayar'];

    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: InkWell(
                onTap: (i + 1) < currentStep
                    ? () => onTapCompletedStep(i + 1)
                    : null,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (i + 1) == currentStep
                        ? AppColors.primary
                        : (i + 1) < currentStep
                            ? AppColors.primaryContainer
                            : AppColors.canvas,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if ((i + 1) < currentStep) ...[
                        const Icon(
                          Icons.check,
                          size: 13,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: (i + 1) == currentStep
                                ? Colors.white
                                : (i + 1) < currentStep
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
