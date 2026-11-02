import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'widgets/master_search_filter_bar.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  String _query = '';
  MasterStatusFilter _statusFilter = MasterStatusFilter.all;

  Future<void> _openForm([VehicleEntity? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _VehicleFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = ref.watch(vehiclesProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Armada Mobil',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          MasterSearchFilterBar(
            hintText: 'Cari kode, nama mobil, atau plat nomor...',
            onQueryChanged: (v) => setState(() => _query = v),
            statusFilter: _statusFilter,
            onStatusChanged: (f) => setState(() => _statusFilter = f),
            isPrimaryWriter: isPrimaryWriter,
          ),
          const Divider(height: 1),
          Expanded(
            child: asyncList.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat armada: $err',
                onRetry: () => ref.invalidate(vehiclesProvider),
              ),
              data: (items) {
                final filtered = items.where((v) {
                  if (!matchesMasterStatusFilter(v.isActive, _statusFilter)) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return v.name.toLowerCase().contains(_query) ||
                      v.code.toLowerCase().contains(_query) ||
                      v.plateNumber.toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.local_shipping_outlined,
                    title: 'Armada Tidak Ditemukan',
                    description:
                        'Ubah kata kunci/filter atau tambahkan mobil konvoi baru.',
                  );
                }

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          for (final v in filtered)
                            AppCard(
                              onTap: () => _openForm(v),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      StatusPill(
                                        label: v.code,
                                        tone: StatusTone.primary,
                                        compact: true,
                                      ),
                                      StatusPill(
                                        label:
                                            v.isActive ? 'Aktif' : 'Nonaktif',
                                        tone: v.isActive
                                            ? StatusTone.success
                                            : StatusTone.neutral,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    v.name,
                                    style: Theme.of(context).textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tipe: ${v.vehicleType} • Plat: ${v.plateNumber}',
                                    style: AppTypography.metadata(context)
                                        .copyWith(
                                          fontFeatures: AppTypography.tabular,
                                        ),
                                  ),
                                  if (isPrimaryWriter) ...[
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () => _openForm(v),
                                        icon: const Icon(Icons.edit_outlined, size: 16),
                                        label: const Text('Ubah Armada'),
                                        style: TextButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                        ),
                                      ),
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
            ),
          ),
        ],
      ),
      bottomNavigationBar: ResponsiveContent(
        child: StickyBottomBar(
          primaryLabel:
              isPrimaryWriter ? 'Tambah Armada' : 'Mode Lihat (Terkunci)',
          primaryIcon: isPrimaryWriter ? Icons.add : Icons.lock_outline,
          onPressed: isPrimaryWriter ? () => _openForm() : null,
        ),
      ),
    );
  }
}

class _VehicleFormSheet extends ConsumerStatefulWidget {
  const _VehicleFormSheet({this.existing});

  final VehicleEntity? existing;

  @override
  ConsumerState<_VehicleFormSheet> createState() => _VehicleFormSheetState();
}

class _VehicleFormSheetState extends ConsumerState<_VehicleFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _plateCtrl;
  late final TextEditingController _typeCtrl;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  static const _typePresets = [
    'Pick-up L300',
    'Blind Van / Box',
    'Carry Box',
    'Truk Engkel / Box',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _plateCtrl = TextEditingController(text: e?.plateNumber ?? '');
    _typeCtrl = TextEditingController(text: e?.vehicleType ?? 'Blind Van / Box');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _plateCtrl.dispose();
    _typeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(vehiclesProvider.notifier).save(
            VehicleEntity(
              id: widget.existing?.id,
              code: _codeCtrl.text,
              name: _nameCtrl.text,
              plateNumber: _plateCtrl.text,
              vehicleType: _typeCtrl.text,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on MasterValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan armada: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;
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
              widget.existing == null ? 'Tambah Armada Mobil' : 'Ubah Armada',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _codeCtrl,
              enabled: isPrimaryWriter,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Kode Armada',
                hintText: 'Contoh: MBL-04',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Armada',
                hintText: 'Contoh: Mobil 4 (Grand Max)',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _plateCtrl,
              enabled: isPrimaryWriter,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Plat Nomor',
                hintText: 'Contoh: Z 8411 DD',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _typeCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Tipe Kendaraan',
                hintText: 'Contoh: Pick-up L300, Blind Van, Truk Box',
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in _typePresets)
                  ActionChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    onPressed: isPrimaryWriter
                        ? () => setState(() => _typeCtrl.text = t)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _isActive,
              onChanged: isPrimaryWriter
                  ? (v) => setState(() => _isActive = v)
                  : null,
              title: const Text(
                'Status Armada Aktif',
                style: TextStyle(fontWeight: FontWeight.w600),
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
              label: isPrimaryWriter
                  ? 'Simpan Armada'
                  : 'Terkunci (Mode Lihat)',
              isLoading: _saving,
              onPressed: isPrimaryWriter ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}
