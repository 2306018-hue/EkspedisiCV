import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_stock_repository.dart';
import '../domain/stock_entities.dart';
import 'stock_providers.dart';

class StockTransferSheet extends ConsumerStatefulWidget {
  const StockTransferSheet({super.key, required this.trip});

  final TripEntity trip;

  static Future<bool> show(BuildContext context, TripEntity trip) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => StockTransferSheet(trip: trip),
    );
    return result ?? false;
  }

  @override
  ConsumerState<StockTransferSheet> createState() => _StockTransferSheetState();
}

class _StockTransferSheetState extends ConsumerState<StockTransferSheet> {
  int? _fromVehicleId;
  int? _toVehicleId;
  int? _productId;
  final _balCtrl = TextEditingController(text: '0');
  final _pakCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.trip.vehicles.length >= 2) {
      _fromVehicleId = widget.trip.vehicles[0].vehicleId;
      _toVehicleId = widget.trip.vehicles[1].vehicleId;
    } else if (widget.trip.vehicles.isNotEmpty) {
      _fromVehicleId = widget.trip.vehicles[0].vehicleId;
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
    _notesCtrl.dispose();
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
      await ref.read(stockRepositoryProvider).transferStock(
            tripId: widget.trip.id,
            fromVehicleId: _fromVehicleId ?? 0,
            toVehicleId: _toVehicleId ?? 0,
            productId: _productId ?? 0,
            qtyPak: totalPak,
            notes: _notesCtrl.text,
          );
      ref.invalidate(fleetStockProvider);
      ref.invalidate(tripTransfersProvider);
      ref.invalidate(currentTripProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on StockValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal memindahkan barang: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(fleetStockProvider).value ?? const [];
    final availableInSource = _fromVehicleId == null
        ? const <ProductFleetStock>[]
        : fleet.where((p) => p.qtyForVehicle(_fromVehicleId!) > 0).toList();

    final selectedProduct = availableInSource.cast<ProductFleetStock?>().firstWhere(
          (p) => p?.productId == _productId,
          orElse: () => null,
        );
    final sourceQty = (selectedProduct != null && _fromVehicleId != null)
        ? selectedProduct.qtyForVehicle(_fromVehicleId!)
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
              'Pindah Barang Antar-Mobil',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Stok mobil asal & tujuan diseimbangkan otomatis bersama HPP asalnya.',
              style: AppTypography.metadata(context),
            ),
            const SizedBox(height: AppSpacing.md),
            if (widget.trip.vehicles.length < 2)
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                ),
                child: const Text(
                  'Perjalanan ini hanya memiliki 1 mobil. Minimal butuh 2 mobil untuk pindah stok.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.warning,
                  ),
                ),
              )
            else ...[
              DropdownButtonFormField<int>(
                initialValue: _fromVehicleId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Dari Mobil Asal'),
                items: [
                  for (final v in widget.trip.vehicles)
                    DropdownMenuItem(
                      value: v.vehicleId,
                      child: Text(v.vehicleName, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() {
                  _fromVehicleId = v;
                  _productId = null;
                }),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: _toVehicleId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ke Mobil Tujuan'),
                items: [
                  for (final v in widget.trip.vehicles)
                    DropdownMenuItem(
                      value: v.vehicleId,
                      child: Text(v.vehicleName, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _toVehicleId = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: selectedProduct?.productId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pilih Produk di Mobil Asal',
                ),
                items: [
                  for (final p in availableInSource)
                    DropdownMenuItem(
                      value: p.productId,
                      child: Text(
                        '${p.productName} (Sisa: ${formatPakWithBal(p.qtyForVehicle(_fromVehicleId!), p.pakPerBal)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _productId = v),
              ),
              if (selectedProduct != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: StatusPill(
                        label:
                            'Saldo Asal: ${formatPakWithBal(sourceQty, selectedProduct.pakPerBal)}',
                        tone: StatusTone.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      label: const Text('Pindah Semua'),
                      backgroundColor: AppColors.primaryContainer,
                      side: const BorderSide(color: AppColors.primary),
                      labelStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                      onPressed: () {
                        setState(() {
                          _balCtrl.text =
                              '${sourceQty ~/ selectedProduct.pakPerBal}';
                          _pakCtrl.text =
                              '${sourceQty % selectedProduct.pakPerBal}';
                          _error = null;
                        });
                      },
                    ),
                  ],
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
                  'Total dipindah: $totalPak Pak',
                  style: AppTypography.metadata(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: totalPak > sourceQty
                        ? AppColors.danger
                        : AppColors.primary,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                  hintText: 'Contoh: Stok Mobil 1 habis di pasar',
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
                label: 'Pindahkan Barang',
                icon: Icons.swap_horiz,
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
