import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../stock/presentation/stock_providers.dart';
import '../domain/trip_entities.dart';
import 'trip_providers.dart';

class VehiclePrioritySheet extends ConsumerStatefulWidget {
  const VehiclePrioritySheet({super.key, required this.trip});

  final TripEntity trip;

  static Future<void> show(BuildContext context, TripEntity trip) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => VehiclePrioritySheet(trip: trip),
    );
  }

  @override
  ConsumerState<VehiclePrioritySheet> createState() =>
      _VehiclePrioritySheetState();
}

class _VehiclePrioritySheetState extends ConsumerState<VehiclePrioritySheet> {
  late List<int> _orderedIds;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _orderedIds = widget.trip.vehicles.map((v) => v.vehicleId).toList();
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _orderedIds.length) return;
    setState(() {
      final item = _orderedIds.removeAt(index);
      _orderedIds.insert(target, item);
    });
  }

  void _togglePrepVehicle(int vehicleId) {
    setState(() {
      _error = null;
      if (_orderedIds.contains(vehicleId)) {
        if (_orderedIds.length <= 1) {
          _error = 'Minimal 1 mobil harus berangkat pada perjalanan ini.';
          return;
        }
        _orderedIds.remove(vehicleId);
      } else {
        _orderedIds.add(vehicleId);
      }
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.trip.isPrep) {
        await ref.read(currentTripProvider.notifier).updatePrepTripVehicles(
              tripId: widget.trip.id,
              orderedVehicleIds: List<int>.from(_orderedIds),
            );
        ref.invalidate(fleetStockProvider);
      } else {
        await ref.read(currentTripProvider.notifier).updateVehiclePriorities(
              tripId: widget.trip.id,
              orderedVehicleIds: List<int>.from(_orderedIds),
            );
      }
      if (mounted) Navigator.of(context).pop();
    } on TripValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal memperbarui armada & prioritas: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allVehicles =
        (ref.watch(vehiclesProvider).value ?? const <VehicleEntity>[])
            .where((v) => v.isActive && v.id != null)
            .toList();
    final masterMap = {
      for (final v in allVehicles) v.id!: v,
    };
    final tripVehicleMap = {
      for (final tv in widget.trip.vehicles) tv.vehicleId: tv,
    };

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.trip.isPrep
                          ? 'Atur Armada & Prioritas Potong'
                          : 'Atur Prioritas Potong Stok',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  StatusPill(
                    label: 'Membawa ${_orderedIds.length} Mobil',
                    tone: StatusTone.primary,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                widget.trip.isPrep
                    ? 'Selama fase Persiapan, Bos dapat menambah/mengurangi mobil berangkat dan mengatur urutan potong stok ke-1..N.'
                    : 'Penjualan memotong stok dari urutan ke-1 secara berurutan.',
                style: AppTypography.metadata(context),
              ),
              if (widget.trip.isPrep && allVehicles.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Daftar Mobil Berangkat',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in allVehicles)
                      FilterChip(
                        label: Text('${v.code} • ${v.vehicleType}'),
                        selected: _orderedIds.contains(v.id),
                        onSelected: (_) => _togglePrepVehicle(v.id!),
                        selectedColor: AppColors.primaryContainer,
                        checkmarkColor: AppColors.primary,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                'Urutan Prioritas Potong Stok',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < _orderedIds.length; i++) ...[
                () {
                  final vid = _orderedIds[i];
                  final mv = masterMap[vid];
                  final tv = tripVehicleMap[vid];
                  final name = mv?.name ?? tv?.vehicleName ?? 'Mobil #$vid';
                  final code = mv?.code ?? tv?.vehicleCode ?? 'MBL';
                  final type = mv?.vehicleType ?? tv?.vehicleType ?? 'Box';
                  final plate = mv?.plateNumber ?? tv?.plateNumber ?? '';

                  return Container(
                    margin: EdgeInsets.only(
                      bottom: i < _orderedIds.length - 1 ? 8 : 0,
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
                          label: '#${i + 1}',
                          tone: StatusTone.primary,
                          compact: true,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '$code • $type • $plate',
                                style: AppTypography.metadata(context),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: i > 0 ? () => _move(i, -1) : null,
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          onPressed: i < _orderedIds.length - 1
                              ? () => _move(i, 1)
                              : null,
                          icon: const Icon(Icons.arrow_downward),
                        ),
                      ],
                    ),
                  );
                }(),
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
                label: widget.trip.isPrep
                    ? 'Simpan Armada & Prioritas'
                    : 'Simpan Urutan Prioritas',
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
