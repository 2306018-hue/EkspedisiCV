import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stores/presentation/store_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../domain/pos_entities.dart';
import 'pos_providers.dart';

class PosStep3Bs extends ConsumerWidget {
  const PosStep3Bs({
    super.key,
    required this.tripId,
    required this.onStandaloneSaved,
  });

  final int tripId;
  final VoidCallback onStandaloneSaved;

  Future<void> _openAddBsSheet(BuildContext context, WidgetRef ref) async {
    final line = await showModalBottomSheet<PosBsReturnLine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const _AddBsItemSheet(),
    );
    if (line != null) {
      ref.read(posWizardProvider.notifier).addBsLine(line);
    }
  }

  Future<void> _submitStandalone(BuildContext context, WidgetRef ref) async {
    final wizBefore = ref.read(posWizardProvider);
    final store = wizBefore.store;
    final lines = List<PosBsReturnLine>.from(wizBefore.bsLines);
    final totalBs = wizBefore.totalBsValue;

    final bsId = await ref
        .read(posWizardProvider.notifier)
        .submitStandaloneBs(tripId);
    if (bsId != null && context.mounted) {
      if (store != null) {
        ref.invalidate(storeDetailProvider(store.storeId));
        ref.invalidate(storeHistoryProvider(store.storeId));
      }
      ref.invalidate(storesProvider);
      ref.invalidate(tripBsGroupedProvider);
      ref.invalidate(tripPosMetricsProvider);
      ref.invalidate(currentTripProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(currentTripReconciliationProvider);
      ref.invalidate(appSessionProvider);

      await _showBsReceiptSheet(
        context,
        storeName: store?.storeName ?? 'Toko',
        storeCode: store?.storeCode ?? '-',
        lines: lines,
        totalDepositAdded: totalBs,
      );
      if (context.mounted) onStandaloneSaved();
    }
  }

  Future<void> _showBsReceiptSheet(
    BuildContext context, {
    required String storeName,
    required String storeCode,
    required List<PosBsReturnLine> lines,
    required int totalDepositAdded,
  }) async {
    final buf = StringBuffer();
    buf.writeln('CV MADI JAYA — BUKTI RETUR BS');
    buf.writeln('Toko: $storeName ($storeCode)');
    buf.writeln('--------------------------------');
    for (final line in lines) {
      buf.writeln(
        '${line.bsCategoryName}${line.productName != null ? " (${line.productName})" : ""}: ${line.qtyPak} x ${formatRupiah(line.unitValue)} = ${formatRupiah(line.subtotalValue)}',
      );
    }
    buf.writeln('--------------------------------');
    buf.writeln('Masuk Deposit Toko: ${formatRupiah(totalDepositAdded)}');
    final shareText = buf.toString();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
                SheetHeader(
                  title: 'Bukti Retur BS — $storeName',
                  subtitle: 'Retur BS masuk sebagai saldo deposit toko.',
                ),
                const SizedBox(height: AppSpacing.xs),
                const StatusPill(
                  label: 'Retur BS Masuk ke Deposit Toko',
                  tone: StatusTone.success,
                  icon: Icons.check_circle_outline,
                ),
                const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    for (final line in lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${line.bsCategoryName} (${line.qtyPak}x)',
                                style: AppTypography.metadata(ctx),
                              ),
                            ),
                            MoneyText(amount: line.subtotalValue),
                          ],
                        ),
                      ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Masuk Deposit Toko',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        MoneyText(
                          amount: totalDepositAdded,
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Salin Teks WA',
                icon: Icons.copy,
                variant: AppButtonVariant.secondary,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: shareText));
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Bukti Retur BS disalin untuk WhatsApp.'),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: 'Selesai',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wiz = ref.watch(posWizardProvider);
    final isStandalone = wiz.visitMode == 'bs_return_only';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isStandalone
                                ? 'Retur BS Saja'
                                : 'Retur BS Toko (Opsional)',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _openAddBsSheet(context, ref),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Item BS'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Barang BS tidak pernah masuk ke stok normal siap jual.',
                      style: AppTypography.metadata(context),
                    ),
                    if (wiz.bsLines.isEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        isStandalone
                            ? 'Tambahkan minimal 1 item BS yang dikembalikan toko.'
                            : 'Belum ada item BS. Tekan "Lanjut Bayar" jika toko tidak ada retur.',
                        style: AppTypography.metadata(context),
                      ),
                    ] else ...[
                      const SizedBox(height: AppSpacing.sm),
                      for (var i = 0; i < wiz.bsLines.length; i++) ...[
                        if (i > 0) const Divider(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    wiz.bsLines[i].bsCategoryName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${wiz.bsLines[i].productName ?? "Umum"} • ${wiz.bsLines[i].qtyPak} Pak @ ${formatRupiah(wiz.bsLines[i].unitValue)}',
                                    style: AppTypography.metadata(context),
                                  ),
                                  Text(
                                    '-${formatRupiah(wiz.bsLines[i].subtotalValue)}',
                                    style: AppTypography.numberMedium(
                                      context,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => ref
                                  .read(posWizardProvider.notifier)
                                  .removeBsLine(i),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(
                  children: [
                    if (!isStandalone) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Belanja Baru',
                            style: AppTypography.metadata(context),
                          ),
                          MoneyText(amount: wiz.grossTotal),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Nilai Potongan BS',
                          style: AppTypography.metadata(context),
                        ),
                        Text(
                          wiz.totalBsValue > 0
                              ? '-${formatRupiah(wiz.totalBsValue)}'
                              : formatRupiah(0),
                          style: AppTypography.numberMedium(
                            context,
                            color: wiz.totalBsValue > 0
                                ? AppColors.danger
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (wiz.excessToDeposit > 0) ...[
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  backgroundColor: AppColors.successBg,
                  borderColor: AppColors.success.withValues(alpha: 0.35),
                  child: Row(
                    children: [
                      const Icon(Icons.savings_outlined, color: AppColors.success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Kelebihan potongan BS sebesar ${formatRupiah(wiz.excessToDeposit)} otomatis masuk menjadi Deposit Toko (bukan piutang negatif atau kas keluar).',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (wiz.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  wiz.errorMessage!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isStandalone) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${wiz.bsLines.length} item BS',
                        style: AppTypography.metadata(context),
                      ),
                      Text(
                        wiz.totalBsValue > 0
                            ? '-${formatRupiah(wiz.totalBsValue)}'
                            : formatRupiah(0),
                        style: AppTypography.numberMedium(
                          context,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: '← Kembali',
                        variant: AppButtonVariant.secondary,
                        onPressed: () => ref
                            .read(posWizardProvider.notifier)
                            .goToStep(isStandalone ? 1 : 2),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 3,
                      child: isStandalone
                          ? AppButton(
                              label: 'Simpan Retur BS',
                              isLoading: wiz.isSubmitting,
                              onPressed: wiz.bsLines.isEmpty
                                  ? null
                                  : () => _submitStandalone(context, ref),
                            )
                          : AppButton(
                              label: 'Lanjut Bayar →',
                              onPressed: () => ref
                                  .read(posWizardProvider.notifier)
                                  .goToStep(4),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AddBsItemSheet extends ConsumerStatefulWidget {
  const _AddBsItemSheet();

  @override
  ConsumerState<_AddBsItemSheet> createState() => _AddBsItemSheetState();
}

class _AddBsItemSheetState extends ConsumerState<_AddBsItemSheet> {
  int? _categoryId;
  int? _productId;
  int _qtyPak = 1;
  final _notesCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _openQuickQtyDialog() async {
    final ctrl = TextEditingController(text: '$_qtyPak');
    ctrl.selection = TextSelection(baseOffset: 0, extentOffset: ctrl.text.length);
    String? dialogError;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            'Jumlah BS (Pak)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Jumlah Pak'),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 6),
                Text(
                  dialogError!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final val = int.tryParse(ctrl.text.trim()) ?? 0;
                if (val <= 0) {
                  setDialogState(() => dialogError = 'Minimal 1 Pak.');
                  return;
                }
                setState(() {
                  _qtyPak = val;
                  _error = null;
                });
                Navigator.of(dialogCtx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Terapkan'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        (ref.watch(bsCategoriesProvider).value ?? const <BsCategoryEntity>[])
            .where((c) => c.isActive)
            .toList();
    final products =
        (ref.watch(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();

    final selectedCat = categories.cast<BsCategoryEntity?>().firstWhere(
          (c) => c?.id == _categoryId,
          orElse: () => null,
        );
    final selectedProduct = products.cast<ProductEntity?>().firstWhere(
          (p) => p?.id == _productId,
          orElse: () => null,
        );
    final estimatedDeduction =
        selectedCat != null ? (_qtyPak * selectedCat.deductionValue) : 0;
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
            const SheetHeader(title: 'Tambah Item Retur BS'),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: selectedCat?.id,
              isExpanded: true,
              hint: const Text(
                'Pilih kategori kemasan BS...',
                overflow: TextOverflow.ellipsis,
              ),
              decoration: const InputDecoration(labelText: 'Kategori Kemasan BS'),
              items: [
                for (final c in categories)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      '${c.name} (${formatRupiah(c.deductionValue)}/Pak)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() {
                _categoryId = v;
                _error = null;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int?>(
              initialValue: selectedProduct?.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Produk Terkait',
                helperText: 'Opsional',
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text(
                    'Umum / Tanpa pilih produk',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final p in products)
                  DropdownMenuItem<int?>(
                    value: p.id,
                    child: Text(p.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _productId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Jumlah BS (Pak)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '1 pak (isi 1 / 6 / 10 biji) tetap dihitung 1 pak.',
                          style: AppTypography.metadata(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  QuantityStepper(
                    value: _qtyPak,
                    min: 1,
                    onValueTap: _openQuickQtyDialog,
                    onChanged: (v) => setState(() {
                      _qtyPak = v;
                      _error = null;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(
                labelText: 'Catatan',
                helperText: 'Opsional',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: selectedCat != null
                    ? AppColors.dangerBg
                    : AppColors.canvas,
                borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                border: Border.all(
                  color: selectedCat != null
                      ? AppColors.danger.withValues(alpha: 0.3)
                      : AppColors.border,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Estimasi Potongan BS',
                      style: AppTypography.metadata(
                        context,
                        color: selectedCat != null
                            ? AppColors.danger
                            : AppColors.textSecondary,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    estimatedDeduction > 0
                        ? '-${formatRupiah(estimatedDeduction)}'
                        : formatRupiah(0),
                    style: AppTypography.numberMedium(
                      context,
                      color: selectedCat != null
                          ? AppColors.danger
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Batal',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'Tambahkan Item BS',
                    onPressed: () {
                      if (selectedCat == null) {
                        setState(
                          () => _error = 'Pilih kategori kemasan BS dahulu.',
                        );
                        return;
                      }
                      Navigator.of(context).pop(
                        PosBsReturnLine(
                          bsCategoryId: selectedCat.id!,
                          bsCategoryName: selectedCat.name,
                          productId: selectedProduct?.id,
                          productName: selectedProduct?.name,
                          warehouseId: selectedProduct?.warehouseId ??
                              selectedCat.defaultWarehouseId,
                          qtyPak: _qtyPak,
                          unitValue: selectedCat.deductionValue,
                          notes: _notesCtrl.text.trim().isEmpty
                              ? null
                              : _notesCtrl.text.trim(),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
