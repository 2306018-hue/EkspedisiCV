import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../domain/trip_entities.dart';
import 'trip_providers.dart';

class CreateTripScreen extends ConsumerStatefulWidget {
  const CreateTripScreen({super.key});

  @override
  ConsumerState<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends ConsumerState<CreateTripScreen> {
  final _openingCashCtrl = TextEditingController(text: '0');
  final List<int> _selectedVehicleIds = [];
  bool _initialized = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _openingCashCtrl.dispose();
    super.dispose();
  }

  void _ensureDefaultSelection(List<VehicleEntity> activeVehicles) {
    if (_initialized || activeVehicles.isEmpty) return;
    _initialized = true;
    for (final v in activeVehicles) {
      if (v.id != null) _selectedVehicleIds.add(v.id!);
    }
  }

  Future<void> _toggleVehicle(int vehicleId, int carryOverPak) async {
    if (_selectedVehicleIds.contains(vehicleId)) {
      if (carryOverPak > 0) {
        final confirmed = await ConfirmBottomSheet.show(
          context,
          title: 'Lepas Mobil dengan Sisa Stok?',
          description:
              'Mobil ini masih membawa $carryOverPak Pak stok sisa kemarin. Jika dilepas, sisa stok tersebut tidak ikut ditarik ke perjalanan baru.',
          confirmLabel: 'Tetap Lepas',
          isDangerous: true,
        );
        if (!confirmed || !mounted) return;
      }
      setState(() => _selectedVehicleIds.remove(vehicleId));
    } else {
      setState(() => _selectedVehicleIds.add(vehicleId));
    }
  }

  void _selectCount(List<VehicleEntity> activeVehicles, int count) {
    setState(() {
      _selectedVehicleIds
        ..clear()
        ..addAll(
          activeVehicles
              .take(count)
              .map((v) => v.id!)
              .whereType<int>(),
        );
    });
  }

  void _movePriority(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _selectedVehicleIds.length) return;
    setState(() {
      final item = _selectedVehicleIds.removeAt(index);
      _selectedVehicleIds.insert(target, item);
    });
  }

  Future<void> _submit({String? nextRoute}) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final cash = int.tryParse(_openingCashCtrl.text.trim());
    if (cash == null || cash < 0) {
      setState(() {
        _error = 'Uang jalan harus berupa angka Rupiah yang sah (>= 0).';
        _submitting = false;
      });
      return;
    }

    try {
      await ref.read(currentTripProvider.notifier).createTrip(
            orderedVehicleIds: List<int>.from(_selectedVehicleIds),
            openingCash: cash,
          );
      if (!mounted) return;
      if (nextRoute != null) {
        context.pushReplacement(nextRoute);
      } else {
        context.pop();
      }
    } on TripValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal membuat perjalanan: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final carryOverMap =
        ref.watch(previousCarryOverByVehicleProvider).value ?? const <int, int>{};

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Buat Perjalanan Baru',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: vehiclesAsync.when(
        loading: () => const AppLoadingView(message: 'Memuat daftar armada...'),
        error: (err, _) => AppErrorView(
          message: 'Gagal memuat armada: $err',
          onRetry: () => ref.invalidate(vehiclesProvider),
        ),
        data: (allVehicles) {
          final activeVehicles =
              allVehicles.where((v) => v.isActive && v.id != null).toList();
          _ensureDefaultSelection(activeVehicles);

          if (activeVehicles.isEmpty) {
            return const EmptyStateView(
              icon: Icons.local_shipping_outlined,
              title: 'Belum Ada Armada Aktif',
              description:
                  'Tambahkan minimal 1 armada mobil aktif di menu Data Master sebelum membuat perjalanan.',
            );
          }

          final vehicleMap = {for (final v in activeVehicles) v.id!: v};

          return ResponsiveContent(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '1. Pilih Armada Konvoi',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusPill(
                            label: 'Membawa ${_selectedVehicleIds.length} Mobil',
                            tone: _selectedVehicleIds.isEmpty
                                ? StatusTone.danger
                                : StatusTone.primary,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pilih jumlah/daftar mobil yang berangkat hari ini. Stok sisa kemarin pada mobil terpilih akan otomatis ditarik.',
                        style: AppTypography.metadata(context),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var n = 1; n <= activeVehicles.length; n++)
                            ChoiceChip(
                              label: Text(
                                n == activeVehicles.length
                                    ? 'Semua ($n Mobil)'
                                    : '$n Mobil',
                              ),
                              selected: _selectedVehicleIds.length == n,
                              onSelected: (_) =>
                                  _selectCount(activeVehicles, n),
                              selectedColor: AppColors.primaryContainer,
                              backgroundColor: AppColors.canvas,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      for (final v in activeVehicles) ...[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _selectedVehicleIds.contains(v.id),
                          activeColor: AppColors.primary,
                          onChanged: (_) => _toggleVehicle(
                            v.id!,
                            carryOverMap[v.id!] ?? 0,
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  v.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if ((carryOverMap[v.id!] ?? 0) > 0)
                                StatusPill(
                                  label: 'Sisa ${carryOverMap[v.id!]} Pak',
                                  tone: StatusTone.warning,
                                  compact: true,
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${v.code} • ${v.vehicleType} • ${v.plateNumber}',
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
                      Text(
                        '2. Urutan Prioritas Potong Stok',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Penjualan toko akan memotong stok mulai dari mobil urutan ke-1, lalu berlanjut ke mobil berikutnya jika habis.',
                        style: AppTypography.metadata(context),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_selectedVehicleIds.isEmpty)
                        Text(
                          'Pilih minimal 1 mobil di atas.',
                          style: AppTypography.metadata(
                            context,
                            color: AppColors.danger,
                          ),
                        )
                      else
                        for (var i = 0; i < _selectedVehicleIds.length; i++)
                          if (vehicleMap[_selectedVehicleIds[i]] != null)
                            Container(
                              margin: EdgeInsets.only(
                                bottom: i < _selectedVehicleIds.length - 1
                                    ? 8
                                    : 0,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.canvas,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.controlRadius,
                                ),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  StatusPill(
                                    label: 'Prioritas ${i + 1}',
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      vehicleMap[_selectedVehicleIds[i]]!.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Naikkan prioritas',
                                    onPressed: i > 0
                                        ? () => _movePriority(i, -1)
                                        : null,
                                    icon: const Icon(Icons.arrow_upward),
                                  ),
                                  IconButton(
                                    tooltip: 'Turunkan prioritas',
                                    onPressed:
                                        i < _selectedVehicleIds.length - 1
                                            ? () => _movePriority(i, 1)
                                            : null,
                                    icon: const Icon(Icons.arrow_downward),
                                  ),
                                ],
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
                      Text(
                        '3. Uang Jalan / Kas Awal (Opsional)',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Biarkan Rp0 jika tidak ada modal uang jalan awal.',
                        style: AppTypography.metadata(context),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _openingCashCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal Uang Jalan (Rp)',
                          prefixText: 'Rp ',
                        ),
                      ),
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
          );
        },
      ),
      bottomNavigationBar: ResponsiveContent(
        child: Container(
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
            child: Builder(
              builder: (context) {
                final totalCarryOver = _selectedVehicleIds.fold<int>(
                  0,
                  (sum, id) => sum + (carryOverMap[id] ?? 0),
                );
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton(
                      label: 'Lanjut: Scan Nota Muat (OCR)',
                      icon: Icons.document_scanner_outlined,
                      isLoading: _submitting,
                      onPressed: _selectedVehicleIds.isEmpty
                          ? null
                          : () => _submit(nextRoute: AppRoutes.ocrPurchase),
                    ),
                    const SizedBox(height: 6),
                    if (totalCarryOver > 0)
                      TextButton(
                        onPressed: (_submitting || _selectedVehicleIds.isEmpty)
                            ? null
                            : () => _submit(),
                        child: Text(
                          'Lewati Scan OCR & Pakai Sisa Stok ($totalCarryOver Pak)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      )
                    else
                      TextButton(
                        onPressed: (_submitting || _selectedVehicleIds.isEmpty)
                            ? null
                            : () => _submit(
                                  nextRoute: AppRoutes.warehousePurchase,
                                ),
                        child: const Text(
                          'Atau Muat Barang via Input Manual',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
