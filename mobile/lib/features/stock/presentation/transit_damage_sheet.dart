import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_stock_repository.dart';
import '../domain/stock_entities.dart';
import 'stock_providers.dart';

class TransitDamageSheet extends ConsumerStatefulWidget {
  const TransitDamageSheet({super.key, required this.trip});

  final TripEntity trip;

  static Future<bool> show(BuildContext context, TripEntity trip) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => TransitDamageSheet(trip: trip),
    );
    return result ?? false;
  }

  @override
  ConsumerState<TransitDamageSheet> createState() => _TransitDamageSheetState();
}

class _TransitDamageSheetState extends ConsumerState<TransitDamageSheet> {
  int? _vehicleId;
  int? _productId;
  final _balCtrl = TextEditingController(text: '0');
  final _pakCtrl = TextEditingController(text: '0');
  final _reasonCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  static const List<String> _reasonChips = [
    'Kemasan Robek di Jalan',
    'Remuk Tertindih',
    'Bocor / Basah Hujan',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.trip.vehicles.isNotEmpty) {
      _vehicleId = widget.trip.vehicles.first.vehicleId;
    }
    _balCtrl.addListener(_refresh);
    _pakCtrl.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _balCtrl.removeListener(_refresh);
    _pakCtrl.removeListener(_refresh);
    _balCtrl.dispose();
    _pakCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final fleet = ref.read(fleetStockProvider).value ?? const [];
    final selectedProduct = fleet.cast<ProductFleetStock?>().firstWhere(
          (p) => p?.productId == _productId,
          orElse: () => null,
        );

    final bal = int.tryParse(_balCtrl.text.trim()) ?? 0;
    final pak = int.tryParse(_pakCtrl.text.trim()) ?? 0;
    if (bal < 0 || pak < 0) {
      setState(() {
        _error = 'Jumlah Bal dan Pak tidak boleh negatif.';
        _submitting = false;
      });
      return;
    }
    final totalPak = selectedProduct == null
        ? 0
        : (bal * selectedProduct.pakPerBal) + pak;

    try {
      await ref.read(stockRepositoryProvider).recordTransitDamage(
            tripId: widget.trip.id,
            vehicleId: _vehicleId ?? 0,
            productId: _productId ?? 0,
            qtyPak: totalPak,
            reason: _reasonCtrl.text,
          );
      ref.invalidate(fleetStockProvider);
      ref.invalidate(currentTripProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on StockValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal mencatat barang rusak: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(fleetStockProvider).value ?? const [];
    final availableInVehicle = _vehicleId == null
        ? const <ProductFleetStock>[]
        : fleet.where((p) => p.qtyForVehicle(_vehicleId!) > 0).toList();

    final selectedProduct =
        availableInVehicle.cast<ProductFleetStock?>().firstWhere(
              (p) => p?.productId == _productId,
              orElse: () => null,
            );
    final vehicleQty = (selectedProduct != null && _vehicleId != null)
        ? selectedProduct.qtyForVehicle(_vehicleId!)
        : 0;

    final bal = int.tryParse(_balCtrl.text.trim()) ?? 0;
    final pak = int.tryParse(_pakCtrl.text.trim()) ?? 0;
    final totalPak = selectedProduct == null
        ? 0
        : (bal * selectedProduct.pakPerBal) + pak;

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
            Text(
              'Catat Barang Rusak / Susut di Mobil',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Stok mobil berkurang sesuai jumlah rusak dan tersimpan ke jejak audit.',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              initialValue: _vehicleId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pilih Mobil'),
              items: [
                for (final v in widget.trip.vehicles)
                  DropdownMenuItem(
                    value: v.vehicleId,
                    child: Text(v.vehicleName, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _vehicleId = v;
                _productId = null;
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: selectedProduct?.productId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pilih Produk'),
              items: [
                for (final p in availableInVehicle)
                  DropdownMenuItem(
                    value: p.productId,
                    child: Text(
                      '${p.productName} (Sisa: ${formatPakWithBal(p.qtyForVehicle(_vehicleId!), p.pakPerBal)})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _productId = v),
            ),
            if (selectedProduct != null) ...[
              const SizedBox(height: AppSpacing.xs),
              StatusPill(
                label:
                    'Saldo di Mobil: ${formatPakWithBal(vehicleQty, selectedProduct.pakPerBal)}',
                tone: StatusTone.primary,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _balCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: selectedProduct != null
                          ? 'Bal (${selectedProduct.pakPerBal} Pak)'
                          : 'Jumlah Bal',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: _pakCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sisa Pak'),
                  ),
                ),
              ],
            ),
            if (selectedProduct != null) ...[
              const SizedBox(height: 6),
              Text(
                'Total rusak: $totalPak Pak',
                style: AppTypography.metadata(context).copyWith(
                  fontWeight: FontWeight.w700,
                  color: totalPak > vehicleQty
                      ? AppColors.danger
                      : AppColors.primary,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Alasan Kerusakan (Wajib)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final chip in _reasonChips)
                  ChoiceChip(
                    label: Text(chip),
                    selected: _reasonCtrl.text.trim() == chip,
                    onSelected: (_) => setState(() => _reasonCtrl.text = chip),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Tulis alasan kerusakan',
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
            AppButton(
              label: 'Catat Barang Rusak',
              icon: Icons.broken_image_outlined,
              variant: AppButtonVariant.danger,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
