import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'widgets/master_search_filter_bar.dart';

class WarehousesScreen extends ConsumerStatefulWidget {
  const WarehousesScreen({super.key});

  @override
  ConsumerState<WarehousesScreen> createState() => _WarehousesScreenState();
}

class _WarehousesScreenState extends ConsumerState<WarehousesScreen> {
  String _query = '';
  MasterStatusFilter _statusFilter = MasterStatusFilter.all;

  Future<void> _openForm([WarehouseEntity? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _WarehouseFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = ref.watch(warehousesProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Gudang Pemasok',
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
            hintText: 'Cari kode atau nama gudang...',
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
                message: 'Gagal memuat gudang: $err',
                onRetry: () => ref.invalidate(warehousesProvider),
              ),
              data: (items) {
                final filtered = items.where((w) {
                  if (!matchesMasterStatusFilter(w.isActive, _statusFilter)) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return w.name.toLowerCase().contains(_query) ||
                      w.code.toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.warehouse_outlined,
                    title: 'Gudang Tidak Ditemukan',
                    description:
                        'Ubah kata kunci pencarian atau tambahkan gudang pemasok baru.',
                  );
                }

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          for (final wh in filtered)
                            AppCard(
                              onTap: () => _openForm(wh),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      StatusPill(
                                        label: wh.code,
                                        tone: StatusTone.primary,
                                        compact: true,
                                      ),
                                      StatusPill(
                                        label: wh.isActive ? 'Aktif' : 'Nonaktif',
                                        tone: wh.isActive
                                            ? StatusTone.success
                                            : StatusTone.neutral,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    wh.name,
                                    style: Theme.of(context).textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  if (wh.phone != null && wh.phone!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      wh.phone!,
                                      style: AppTypography.metadata(context),
                                    ),
                                  ],
                                  if (wh.address != null &&
                                      wh.address!.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      wh.address!,
                                      style: AppTypography.metadata(context),
                                    ),
                                  ],
                                  if (wh.payableBalance > 0) ...[
                                    const SizedBox(height: 8),
                                    StatusPill(
                                      label:
                                          'Tunggakan: ${formatRupiah(wh.payableBalance)}',
                                      tone: StatusTone.danger,
                                      compact: true,
                                    ),
                                  ],
                                  if (isPrimaryWriter) ...[
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton.icon(
                                        onPressed: () => _openForm(wh),
                                        icon: const Icon(Icons.edit_outlined, size: 16),
                                        label: const Text('Ubah Gudang'),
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
          primaryLabel: isPrimaryWriter
              ? 'Tambah Gudang'
              : 'Mode Lihat (Terkunci)',
          primaryIcon: isPrimaryWriter ? Icons.add : Icons.lock_outline,
          onPressed: isPrimaryWriter ? () => _openForm() : null,
        ),
      ),
    );
  }
}

class _WarehouseFormSheet extends ConsumerStatefulWidget {
  const _WarehouseFormSheet({this.existing});

  final WarehouseEntity? existing;

  @override
  ConsumerState<_WarehouseFormSheet> createState() =>
      _WarehouseFormSheetState();
}

class _WarehouseFormSheetState extends ConsumerState<_WarehouseFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(warehousesProvider.notifier).save(
            WarehouseEntity(
              id: widget.existing?.id,
              code: _codeCtrl.text,
              name: _nameCtrl.text,
              phone: _phoneCtrl.text,
              address: _addressCtrl.text,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on MasterValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan gudang: $e');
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
              widget.existing == null ? 'Tambah Gudang Baru' : 'Ubah Gudang',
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
                labelText: 'Kode Gudang',
                hintText: 'Contoh: GDG-04',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Gudang / Pabrik',
                hintText: 'Contoh: Gudang Berkah Jaya',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _phoneCtrl,
              enabled: isPrimaryWriter,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'No. Telepon (Opsional)',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _addressCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Alamat (Opsional)',
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _isActive,
              onChanged: isPrimaryWriter
                  ? (v) => setState(() => _isActive = v)
                  : null,
              title: const Text(
                'Status Gudang Aktif',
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
                  ? 'Simpan Gudang'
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
