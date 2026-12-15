import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/pdf/pdf_export_service.dart';
import '../../../core/router/app_router.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../master_data/presentation/product_form_sheet.dart';
import '../../master_data/presentation/searchable_product_picker_sheet.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/domain/stock_entities.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_purchase_repository.dart';
import '../domain/purchase_entities.dart';
import 'purchase_providers.dart';

class WarehousePurchaseScreen extends ConsumerStatefulWidget {
  const WarehousePurchaseScreen({super.key});

  @override
  ConsumerState<WarehousePurchaseScreen> createState() =>
      _WarehousePurchaseScreenState();
}

class _WarehousePurchaseScreenState
    extends ConsumerState<WarehousePurchaseScreen> {
  int? _warehouseId;
  final _invoiceNoCtrl = TextEditingController();
  final _partialPaidCtrl = TextEditingController();
  final _bsOriginCtrl = TextEditingController(text: '0');
  final _bsActualCtrl = TextEditingController(text: '0');
  String _paymentStatus = 'paid';
  bool _acknowledgeObligation = false;
  bool _hasBsRedemption = false;
  bool _submitting = false;
  String? _error;
  final List<PurchaseLineInput> _lines = [];

  @override
  void initState() {
    super.initState();
    _bsOriginCtrl.addListener(_rebuild);
    _bsActualCtrl.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _bsOriginCtrl.removeListener(_rebuild);
    _bsActualCtrl.removeListener(_rebuild);
    _invoiceNoCtrl.dispose();
    _partialPaidCtrl.dispose();
    _bsOriginCtrl.dispose();
    _bsActualCtrl.dispose();
    super.dispose();
  }

  int get _totalCost => _lines.fold(0, (sum, e) => sum + e.subtotalCost);
  int get _totalPak => _lines.fold(0, (sum, e) => sum + e.qtyPakTotal);

  void _allocateAllToPriorityOne(TripEntity trip) {
    if (_lines.isEmpty || trip.vehicles.isEmpty) return;
    final p1 = trip.vehicles.first;
    setState(() {
      final updated = [
        for (final l in _lines)
          PurchaseLineInput(
            productId: l.productId,
            productName: l.productName,
            productCode: l.productCode,
            vehicleId: p1.vehicleId,
            vehicleName: '${p1.vehicleCode} • ${p1.vehicleName}',
            pakPerBal: l.pakPerBal,
            pakPerDus: l.pakPerDus,
            qtyBal: l.qtyBal,
            qtyDus: l.qtyDus,
            qtyPakRemainder: l.qtyPakRemainder,
            unitCostPak: l.unitCostPak,
          ),
      ];
      _lines
        ..clear()
        ..addAll(updated);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Semua barang diarahkan ke ${p1.vehicleCode} (P1).'),
      ),
    );
  }

  void _allocateEvenlyAcrossVehicles(TripEntity trip) {
    if (_lines.isEmpty || trip.vehicles.length <= 1) {
      _allocateAllToPriorityOne(trip);
      return;
    }
    final vehicles = trip.vehicles;
    final n = vehicles.length;
    final next = <PurchaseLineInput>[];

    for (final l in _lines) {
      final totalPak = l.qtyPakTotal;
      if (totalPak < n) {
        final p1 = vehicles.first;
        next.add(
          PurchaseLineInput(
            productId: l.productId,
            productName: l.productName,
            productCode: l.productCode,
            vehicleId: p1.vehicleId,
            vehicleName: '${p1.vehicleCode} • ${p1.vehicleName}',
            pakPerBal: l.pakPerBal,
            pakPerDus: l.pakPerDus,
            qtyBal: l.qtyBal,
            qtyDus: l.qtyDus,
            qtyPakRemainder: l.qtyPakRemainder,
            unitCostPak: l.unitCostPak,
          ),
        );
        continue;
      }

      final basePak = totalPak ~/ n;
      final remPak = totalPak % n;
      for (var i = 0; i < n; i++) {
        final slicePak = i == 0 ? basePak + remPak : basePak;
        if (slicePak <= 0) continue;
        final bal = l.pakPerBal > 0 ? slicePak ~/ l.pakPerBal : 0;
        final rem = l.pakPerBal > 0 ? slicePak % l.pakPerBal : slicePak;
        final v = vehicles[i];
        next.add(
          PurchaseLineInput(
            productId: l.productId,
            productName: l.productName,
            productCode: l.productCode,
            vehicleId: v.vehicleId,
            vehicleName: '${v.vehicleCode} • ${v.vehicleName}',
            pakPerBal: l.pakPerBal,
            pakPerDus: l.pakPerDus,
            qtyBal: bal,
            qtyDus: 0,
            qtyPakRemainder: rem,
            unitCostPak: l.unitCostPak,
          ),
        );
      }
    }

    setState(() {
      _lines
        ..clear()
        ..addAll(next);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Muatan dibagi rata ke $n mobil (sisa masuk ${vehicles.first.vehicleCode}).',
        ),
      ),
    );
  }

  Future<void> _openAddItemSheet(TripEntity trip) async {
    if (_warehouseId == null) {
      setState(() => _error = 'Pilih gudang pemasok terlebih dahulu.');
      return;
    }

    final line = await showModalBottomSheet<PurchaseLineInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AddPurchaseLineSheet(
        warehouseId: _warehouseId!,
        vehicles: trip.vehicles,
      ),
    );
    if (line != null) {
      setState(() {
        _lines.add(line);
        _error = null;
      });
    }
  }

  Future<void> _settleObligation(int warehouseId) async {
    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Lunasi Tunggakan Gudang?',
      description:
          'Seluruh tagihan pembelian yang belum lunas pada gudang ini akan ditandai Lunas.',
      confirmLabel: 'Tandai Lunas',
    );
    if (!confirmed) return;

    await ref.read(purchaseRepositoryProvider).settleWarehouseObligation(
          warehouseId,
        );
    ref.invalidate(warehouseObligationProvider(warehouseId));
    ref.invalidate(warehousesProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tunggakan gudang berhasil dilunasi.')),
      );
    }
  }

  Future<void> _submitPurchase(TripEntity trip) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final paid = _paymentStatus == 'partial'
        ? (int.tryParse(_partialPaidCtrl.text.trim()) ?? 0)
        : 0;
    final bsOrigin = int.tryParse(_bsOriginCtrl.text.trim()) ?? 0;
    final bsActual = int.tryParse(_bsActualCtrl.text.trim()) ?? 0;

    try {
      await ref.read(purchaseRepositoryProvider).createManualPurchase(
            WarehousePurchaseInput(
              tripId: trip.id,
              warehouseId: _warehouseId ?? 0,
              invoiceNo: _invoiceNoCtrl.text,
              paymentStatus: _paymentStatus,
              paidAmount: paid,
              acknowledgeArrearsOverride: _acknowledgeObligation,
              hasBsRedemption: _hasBsRedemption,
              bsOriginTotal: bsOrigin,
              bsCreditActual: bsActual,
              items: List<PurchaseLineInput>.from(_lines),
            ),
          );

      final savedWhId = _warehouseId;
      setState(() {
        _lines.clear();
        _invoiceNoCtrl.clear();
        _partialPaidCtrl.clear();
        _bsOriginCtrl.text = '0';
        _bsActualCtrl.text = '0';
        _hasBsRedemption = false;
        _acknowledgeObligation = false;
        _paymentStatus = 'paid';
      });

      if (savedWhId != null) {
        ref.invalidate(warehouseObligationProvider(savedWhId));
      }
      ref.invalidate(warehousesProvider);
      ref.invalidate(tripPurchasesProvider(trip.id));
      ref.invalidate(currentTripProvider);
      ref.invalidate(fleetStockProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pembelian gudang tersimpan & stok mobil otomatis bertambah.',
            ),
          ),
        );
      }
    } on PurchaseValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan pembelian: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(currentTripProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return tripAsync.when(
      loading: () => const Scaffold(
        body: AppLoadingView(message: 'Memuat data perjalanan...'),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Beli Gudang Manual')),
        body: AppErrorView(
          message: 'Gagal memuat trip: $err',
          onRetry: () => ref.invalidate(currentTripProvider),
        ),
      ),
      data: (trip) {
        if (trip == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Beli Gudang Manual')),
            body: const EmptyStateView(
              icon: Icons.route_outlined,
              title: 'Belum Ada Perjalanan Aktif',
              description:
                  'Buat perjalanan terlebih dahulu dari tab Beranda sebelum mencatat pembelian gudang.',
            ),
          );
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: AppColors.canvas,
            appBar: AppBar(
              title: Text(
                'Beli Gudang • ${trip.tripCode}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              bottom: const TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                labelStyle: TextStyle(fontWeight: FontWeight.w700),
                tabs: [
                  Tab(text: 'Input Pembelian'),
                  Tab(text: 'Riwayat Nota Gudang'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildPurchaseFormTab(context, trip, isPrimaryWriter),
                _PurchaseHistoryTab(tripId: trip.id),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPurchaseFormTab(
    BuildContext context,
    TripEntity trip,
    bool isPrimaryWriter,
  ) {
    final warehouses = (ref.watch(warehousesProvider).value ?? const <WarehouseEntity>[])
        .where((w) => w.isActive)
        .toList();
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;
    final obligationAsync = selectedWhId != null
        ? ref.watch(warehouseObligationProvider(selectedWhId))
        : null;

    final bsOrigin = int.tryParse(_bsOriginCtrl.text.trim()) ?? 0;
    final bsActual = int.tryParse(_bsActualCtrl.text.trim()) ?? 0;
    final bsVariance = bsActual - bsOrigin;

    return Column(
      children: [
        Expanded(
          child: ResponsiveContent(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (!isPrimaryWriter)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                    ),
                    child: const Text(
                      'Mode Lihat: pembelian gudang hanya dapat dicatat dari HP Utama.',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                if (isPrimaryWriter) ...[
                  AppButton(
                    label: 'Pindai Foto Nota Gudang (OCR)',
                    icon: Icons.document_scanner_outlined,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.push(AppRoutes.ocrPurchase),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1. Gudang Pemasok & Nota',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<int>(
                        initialValue: selectedWhId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Gudang Pemasok',
                        ),
                        items: [
                          for (final w in warehouses)
                            DropdownMenuItem(
                              value: w.id,
                              child: Text(
                                '${w.code} — ${w.name}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: isPrimaryWriter
                            ? (v) {
                                setState(() {
                                  _warehouseId = v;
                                  _acknowledgeObligation = false;
                                  _error = null;
                                });
                              }
                            : null,
                      ),
                      if (obligationAsync != null)
                        obligationAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.only(top: AppSpacing.xs),
                            child: LinearProgressIndicator(),
                          ),
                          error: (_, _) => const SizedBox.shrink(),
                          data: (ob) {
                            if (!ob.hasObligation) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                ),
                                child: StatusPill(
                                  label: 'Kewajiban Gudang Bersih (Rp0)',
                                  tone: StatusTone.success,
                                  compact: true,
                                  icon: Icons.check_circle_outline,
                                ),
                              );
                            }

                            return Container(
                              margin: const EdgeInsets.only(top: AppSpacing.sm),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.dangerBg,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.controlRadius,
                                ),
                                border: Border.all(
                                  color: AppColors.danger.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.warning_amber_rounded,
                                        color: AppColors.danger,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Gudang Memiliki Tunggakan ${formatRupiah(ob.totalObligation)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.danger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${ob.unpaidPurchaseCount} nota gudang belum lunas. Lunasi tunggakan atau centang konfirmasi di bawah untuk lanjut membeli.',
                                    style: AppTypography.metadata(
                                      context,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  if (isPrimaryWriter) ...[
                                    AppButton(
                                      label: 'Lunasi Tunggakan Gudang',
                                      variant: AppButtonVariant.secondary,
                                      onPressed: () =>
                                          _settleObligation(ob.warehouseId),
                                    ),
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _acknowledgeObligation,
                                      activeColor: AppColors.danger,
                                      onChanged: (v) => setState(
                                        () => _acknowledgeObligation = v ?? false,
                                      ),
                                      title: const Text(
                                        'Konfirmasi tetap lanjut pembelian baru',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _invoiceNoCtrl,
                        enabled: isPrimaryWriter,
                        decoration: const InputDecoration(
                          labelText: 'Nomor Nota Gudang (Opsional)',
                          hintText: 'Contoh: NOTA-GDG-102',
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '2. Barang & Alokasi Mobil',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: isPrimaryWriter
                                ? () => _openAddItemSheet(trip)
                                : null,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Barang'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      if (_lines.isNotEmpty && trip.vehicles.isNotEmpty) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: isPrimaryWriter
                                  ? () => _allocateAllToPriorityOne(trip)
                                  : null,
                              icon: const Icon(Icons.looks_one_outlined, size: 17),
                              label: Text(
                                'Semua ke ${trip.vehicles.first.vehicleCode} (P1)',
                              ),
                            ),
                            if (trip.vehicles.length > 1)
                              OutlinedButton.icon(
                                onPressed: isPrimaryWriter
                                    ? () => _allocateEvenlyAcrossVehicles(trip)
                                    : null,
                                icon: const Icon(Icons.call_split, size: 17),
                                label: Text(
                                  'Bagi Rata (${trip.vehicles.length} Mobil)',
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      if (_lines.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Belum ada barang ditambahkan. Ketuk + Barang untuk memasukkan muatan per mobil.',
                            style: AppTypography.metadata(context),
                          ),
                        )
                      else
                        for (var i = 0; i < _lines.length; i++) ...[
                          if (i > 0) const Divider(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _lines[i].productName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Ke: ${_lines[i].vehicleName} • ${_lines[i].qtyPakTotal} Pak @ ${formatRupiah(_lines[i].unitCostPak)}',
                                      style: AppTypography.metadata(context)
                                          .copyWith(
                                            fontFeatures: AppTypography.tabular,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    MoneyText(
                                      amount: _lines[i].subtotalCost,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ),
                              if (isPrimaryWriter)
                                IconButton(
                                  onPressed: () =>
                                      setState(() => _lines.removeAt(i)),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppColors.danger,
                                  ),
                                ),
                            ],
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
                        '3. Pembayaran ke Gudang',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: 'paid',
                              label: Text(
                                'Lunas',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment(
                              value: 'partial',
                              label: Text(
                                'Sebagian',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            ButtonSegment(
                              value: 'unpaid',
                              label: Text(
                                'Tempo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          selected: {_paymentStatus},
                          onSelectionChanged: isPrimaryWriter
                              ? (s) => setState(() => _paymentStatus = s.first)
                              : null,
                        ),
                      ),
                      if (_paymentStatus == 'partial') ...[
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _partialPaidCtrl,
                          enabled: isPrimaryWriter,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Nominal Dibayar Sekarang (Rp)',
                            prefixText: 'Rp ',
                          ),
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
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: _hasBsRedemption,
                        onChanged: isPrimaryWriter
                            ? (v) => setState(() => _hasBsRedemption = v)
                            : null,
                        title: const Text(
                          'Penebusan BS ke Gudang (Opsional)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'BS tidak pernah masuk stok normal. Selisih kredit dicatat pada trip ini.',
                        ),
                      ),
                      if (_hasBsRedemption) ...[
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          controller: _bsOriginCtrl,
                          enabled: isPrimaryWriter,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Total Potongan BS Asal Toko (Rp)',
                            prefixText: 'Rp ',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _bsActualCtrl,
                          enabled: isPrimaryWriter,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Kredit Aktual Diakui Gudang (Rp)',
                            prefixText: 'Rp ',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        StatusPill(
                          label: bsVariance >= 0
                              ? 'Selisih Penebusan: +${formatRupiah(bsVariance)}'
                              : 'Selisih Kurang: -${formatRupiah(-bsVariance)}',
                          tone: bsVariance >= 0
                              ? StatusTone.success
                              : StatusTone.danger,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        ResponsiveContent(
          child: StickyBottomBar(
            summaryLeft: '${_lines.length} barang • $_totalPak Pak',
            summaryRight: formatRupiah(_totalCost),
            primaryLabel: isPrimaryWriter
                ? 'Simpan Pembelian Gudang'
                : 'Mode Lihat (Terkunci)',
            primaryIcon: isPrimaryWriter ? Icons.save_outlined : Icons.lock_outline,
            isLoading: _submitting,
            onPressed: (isPrimaryWriter && _lines.isNotEmpty)
                ? () => _submitPurchase(trip)
                : null,
          ),
        ),
      ],
    );
  }
}

class _AddPurchaseLineSheet extends ConsumerStatefulWidget {
  const _AddPurchaseLineSheet({
    required this.warehouseId,
    required this.vehicles,
  });

  final int warehouseId;
  final List<TripVehicleEntity> vehicles;

  @override
  ConsumerState<_AddPurchaseLineSheet> createState() =>
      _AddPurchaseLineSheetState();
}

class _AddPurchaseLineSheetState extends ConsumerState<_AddPurchaseLineSheet> {
  int? _productId;
  int? _vehicleId;
  final _balCtrl = TextEditingController(text: '1');
  final _dusCtrl = TextEditingController(text: '0');
  final _pakCtrl = TextEditingController(text: '0');
  final _costCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.vehicles.isNotEmpty) {
      _vehicleId = widget.vehicles.first.vehicleId;
    }
    _balCtrl.addListener(_refresh);
    _dusCtrl.addListener(_refresh);
    _pakCtrl.addListener(_refresh);
    _costCtrl.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _balCtrl.removeListener(_refresh);
    _dusCtrl.removeListener(_refresh);
    _pakCtrl.removeListener(_refresh);
    _costCtrl.removeListener(_refresh);
    _balCtrl.dispose();
    _dusCtrl.dispose();
    _pakCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allProducts = (ref.watch(productsProvider).value ?? const <ProductEntity>[])
        .where((p) => p.isActive)
        .toList();

    final selectedProduct = allProducts.cast<ProductEntity?>().firstWhere(
          (p) => p?.id == _productId,
          orElse: () => null,
        );

    final bal = int.tryParse(_balCtrl.text.trim()) ?? 0;
    final dus = int.tryParse(_dusCtrl.text.trim()) ?? 0;
    final pak = int.tryParse(_pakCtrl.text.trim()) ?? 0;
    final cost = int.tryParse(_costCtrl.text.trim()) ?? -1;

    final totalPak = selectedProduct == null
        ? 0
        : (bal * selectedProduct.pakPerBal) +
            (dus * (selectedProduct.pakPerDus ?? 0)) +
            pak;
    final subtotal = (totalPak > 0 && cost >= 0) ? totalPak * cost : 0;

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
            SheetHeader(
              title: 'Tambah Barang Pembelian',
              subtitle: 'Pilih barang dari master atau buat produk baru langsung.',
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final picked = await SearchableProductPickerSheet.show(
                        context,
                        selectedProductId: _productId,
                        preferredWarehouseId: widget.warehouseId,
                        allowCreateNew: true,
                      );
                      if (picked != null && mounted) {
                        setState(() {
                          _productId = picked.id;
                          if (picked.defaultModalPak != null) {
                            _costCtrl.text = '${picked.defaultModalPak}';
                          }
                        });
                      }
                    },
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Pilih Produk (Ketuk Cari)',
                        suffixIcon: Icon(Icons.search, size: 20),
                      ),
                      child: Text(
                        selectedProduct != null
                            ? '${selectedProduct.code} — ${selectedProduct.name} (1 Bal=${selectedProduct.pakPerBal} Pak)'
                            : '-- Ketuk untuk Cari Produk --',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: selectedProduct != null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: selectedProduct != null
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Tooltip(
                  message: 'Tambah Produk Baru',
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () async {
                        final created = await ProductFormSheet.show(
                          context,
                          initialWarehouseId: widget.warehouseId,
                          isQuickCreate: true,
                        );
                        if (created != null && mounted) {
                          setState(() {
                            _productId = created.id;
                            if (created.defaultModalPak != null) {
                              _costCtrl.text = '${created.defaultModalPak}';
                            }
                          });
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.controlRadius,
                          ),
                        ),
                      ),
                      child: const Icon(Icons.add_box_outlined, size: 20),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: _vehicleId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Alokasi ke Mobil'),
              items: [
                for (final v in widget.vehicles)
                  DropdownMenuItem(
                    value: v.vehicleId,
                    child: Text(
                      'P${v.deductionPriority} • ${v.vehicleName}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _vehicleId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _balCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Bal',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                if (selectedProduct?.pakPerDus != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _dusCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Dus (${selectedProduct!.pakPerDus})',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: TextField(
                    controller: _pakCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Pak',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Harga Beli / Pak (Rp)',
                prefixText: 'Rp ',
              ),
            ),
            if (selectedProduct != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Konversi: $totalPak Pak (1 Bal = ${selectedProduct.pakPerBal} Pak)',
                      style: AppTypography.metadata(context).copyWith(
                        fontFeatures: AppTypography.tabular,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Subtotal: ${formatRupiah(subtotal)}'
                      '${cost >= 0 ? " • Harga 1 Bal = ${formatRupiah(cost * selectedProduct.pakPerBal)}" : ""}',
                      style: AppTypography.metadata(context).copyWith(
                        color: AppColors.primary,
                        fontFeatures: AppTypography.tabular,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
            AppButton(
              label: 'Tambahkan ke Nota Beli',
              onPressed: () {
                if (selectedProduct == null) {
                  setState(() => _error = 'Pilih produk terlebih dahulu.');
                  return;
                }
                if (_vehicleId == null) {
                  setState(() => _error = 'Pilih mobil tujuan.');
                  return;
                }
                if (bal < 0 || dus < 0 || pak < 0) {
                  setState(
                    () => _error = 'Jumlah Bal, Dus, dan Pak tidak boleh negatif.',
                  );
                  return;
                }
                if (totalPak <= 0) {
                  setState(() => _error = 'Total jumlah harus lebih dari 0 Pak.');
                  return;
                }
                if (cost < 0) {
                  setState(() => _error = 'Harga beli tidak boleh negatif.');
                  return;
                }
                final vehicle = widget.vehicles
                    .firstWhere((v) => v.vehicleId == _vehicleId);
                Navigator.of(context).pop(
                  PurchaseLineInput(
                    productId: selectedProduct.id!,
                    productName: selectedProduct.name,
                    productCode: selectedProduct.code,
                    vehicleId: vehicle.vehicleId,
                    vehicleName: vehicle.vehicleName,
                    pakPerBal: selectedProduct.pakPerBal,
                    pakPerDus: selectedProduct.pakPerDus,
                    qtyBal: bal,
                    qtyDus: dus,
                    qtyPakRemainder: pak,
                    unitCostPak: cost,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchaseHistoryTab extends ConsumerWidget {
  const _PurchaseHistoryTab({required this.tripId});

  final int tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(tripPurchasesProvider(tripId));

    return asyncList.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat riwayat pembelian: $err',
        onRetry: () => ref.invalidate(tripPurchasesProvider(tripId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.receipt_outlined,
            title: 'Belum Ada Pembelian Gudang',
            description:
                'Catat pembelian barang dari gudang pemasok pada tab Input Pembelian.',
          );
        }

        return ResponsiveContent(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              ResponsiveGrid(
                children: [
                  for (final p in items)
                    AppCard(
                      onTap: () => _PurchaseDetailSheet.show(context, p.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  p.warehouseName,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              StatusPill(
                                label: p.paymentStatus == 'paid'
                                    ? 'Lunas'
                                    : p.paymentStatus == 'partial'
                                        ? 'Sebagian'
                                        : 'Tempo',
                                tone: p.paymentStatus == 'paid'
                                    ? StatusTone.success
                                    : StatusTone.warning,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${p.invoiceNo ?? "Tanpa No. Nota"} • ${p.itemCount} barang (${p.totalPak} Pak)',
                            style: AppTypography.metadata(context),
                          ),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total Pembelian',
                                style: AppTypography.metadata(context),
                              ),
                              MoneyText(
                                amount: p.totalCost,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                          if (p.remainingPayable > 0) ...[
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Sisa Kewajiban',
                                  style: AppTypography.metadata(context),
                                ),
                                MoneyText(
                                  amount: p.remainingPayable,
                                  color: AppColors.danger,
                                ),
                              ],
                            ),
                          ],
                          if (p.bsOriginTotal > 0 || p.bsCreditActual > 0) ...[
                            const SizedBox(height: 6),
                            StatusPill(
                              label:
                                  'Tebus BS: Kredit ${formatRupiah(p.bsCreditActual)} (Selisih ${p.bsVariance >= 0 ? "+" : "-"}${formatRupiah(p.bsVariance.abs())})',
                              tone: p.bsVariance >= 0
                                  ? StatusTone.success
                                  : StatusTone.danger,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PurchaseDetailSheet extends ConsumerWidget {
  const _PurchaseDetailSheet({required this.purchaseId});

  final int purchaseId;

  static Future<void> show(BuildContext context, int purchaseId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _PurchaseDetailSheet(purchaseId: purchaseId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(purchaseDetailProvider(purchaseId));

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (ctx, scrollController) => detailAsync.when(
          loading: () => const AppLoadingView(message: 'Memuat rincian nota...'),
          error: (err, _) => AppErrorView(
            message: 'Gagal memuat rincian nota: $err',
            onRetry: () => ref.invalidate(purchaseDetailProvider(purchaseId)),
          ),
          data: (detail) {
            if (detail == null) {
              return const EmptyStateView(
                icon: Icons.receipt_outlined,
                title: 'Nota Tidak Ditemukan',
                description: 'Data pembelian tidak tersedia.',
              );
            }
            final s = detail.summary;
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.lg,
              ),
              children: [
                Text(
                  s.warehouseName,
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${s.invoiceNo ?? "Tanpa No. Nota"} • ${s.itemCount} barang (${s.totalPak} Pak)',
                  style: AppTypography.metadata(ctx),
                ),
                const SizedBox(height: AppSpacing.md),
                for (final item in detail.items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill(
                              label: item.productCode,
                              tone: StatusTone.primary,
                              compact: true,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ke: ${item.vehicleName}',
                          style: AppTypography.metadata(ctx),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${formatPakWithBal(item.qtyPakTotal, item.pakPerBal)} @ ${formatRupiah(item.unitCostPak)}',
                              style: AppTypography.metadata(ctx).copyWith(
                                fontFeatures: AppTypography.tabular,
                              ),
                            ),
                            MoneyText(
                              amount: item.subtotalCost,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Pembelian', style: AppTypography.metadata(ctx)),
                    MoneyText(amount: s.totalCost, color: AppColors.primary),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Sudah Dibayar', style: AppTypography.metadata(ctx)),
                    MoneyText(amount: s.paidAmount),
                  ],
                ),
                if (s.remainingPayable > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Sisa Kewajiban', style: AppTypography.metadata(ctx)),
                      MoneyText(
                        amount: s.remainingPayable,
                        color: AppColors.danger,
                      ),
                    ],
                  ),
                ],
                if (s.bsOriginTotal > 0 || s.bsCreditActual > 0) ...[
                  const Divider(height: 24),
                  Text(
                    'Rincian Penebusan BS',
                    style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Potongan BS Asal', style: AppTypography.metadata(ctx)),
                      MoneyText(amount: s.bsOriginTotal),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Kredit Aktual Gudang', style: AppTypography.metadata(ctx)),
                      MoneyText(amount: s.bsCreditActual),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Selisih Penebusan', style: AppTypography.metadata(ctx)),
                      MoneyText(
                        amount: s.bsVariance,
                        color: s.bsVariance >= 0
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Unduh PDF',
                        icon: Icons.picture_as_pdf_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: () =>
                            PdfExportService.exportWarehousePurchasePdf(detail),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppButton(
                        label: 'Tutup',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
