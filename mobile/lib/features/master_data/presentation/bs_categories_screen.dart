import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'widgets/master_search_filter_bar.dart';

class BsCategoriesScreen extends ConsumerStatefulWidget {
  const BsCategoriesScreen({super.key});

  @override
  ConsumerState<BsCategoriesScreen> createState() => _BsCategoriesScreenState();
}

class _BsCategoriesScreenState extends ConsumerState<BsCategoriesScreen> {
  String _query = '';
  MasterStatusFilter _statusFilter = MasterStatusFilter.all;

  Future<void> _openForm([BsCategoryEntity? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _BsCategoryFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = ref.watch(bsCategoriesProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Kategori BS',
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
            hintText: 'Cari kode, nama kategori BS, atau gudang...',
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
                message: 'Gagal memuat kategori BS: $err',
                onRetry: () => ref.invalidate(bsCategoriesProvider),
              ),
              data: (items) {
                final filtered = items.where((c) {
                  if (!matchesMasterStatusFilter(c.isActive, _statusFilter)) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return c.name.toLowerCase().contains(_query) ||
                      c.code.toLowerCase().contains(_query) ||
                      (c.defaultWarehouseName ?? '')
                          .toLowerCase()
                          .contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.assignment_return_outlined,
                    title: 'Kategori BS Tidak Ditemukan',
                    description:
                        'Ubah kata kunci/filter atau tambahkan kategori BS baru.',
                  );
                }

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          for (final cat in filtered)
                            AppCard(
                              onTap: () => _openForm(cat),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      StatusPill(
                                        label: cat.code,
                                        tone: StatusTone.danger,
                                        compact: true,
                                      ),
                                      StatusPill(
                                        label:
                                            cat.isActive ? 'Aktif' : 'Nonaktif',
                                        tone: cat.isActive
                                            ? StatusTone.success
                                            : StatusTone.neutral,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    cat.name,
                                    style: Theme.of(context).textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Gudang Tujuan: ${cat.defaultWarehouseName ?? "Pilih saat retur"}',
                                    style: AppTypography.metadata(context),
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Nilai Potongan / Satuan',
                                        style: AppTypography.metadata(context),
                                      ),
                                      MoneyText(
                                        amount: cat.deductionValue,
                                        color: AppColors.danger,
                                      ),
                                    ],
                                  ),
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
              ? 'Tambah Kategori BS'
              : 'Mode Lihat (Terkunci)',
          primaryIcon: isPrimaryWriter ? Icons.add : Icons.lock_outline,
          onPressed: isPrimaryWriter ? () => _openForm() : null,
        ),
      ),
    );
  }
}

class _BsCategoryFormSheet extends ConsumerStatefulWidget {
  const _BsCategoryFormSheet({this.existing});

  final BsCategoryEntity? existing;

  @override
  ConsumerState<_BsCategoryFormSheet> createState() =>
      _BsCategoryFormSheetState();
}

class _BsCategoryFormSheetState extends ConsumerState<_BsCategoryFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _deductionCtrl;
  int? _warehouseId;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _deductionCtrl = TextEditingController(
      text: e != null ? '${e.deductionValue}' : '',
    );
    _warehouseId = e?.defaultWarehouseId;
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _deductionCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    final rawDeduction = _deductionCtrl.text.trim();
    final parsedDeduction = int.tryParse(rawDeduction);
    if (parsedDeduction == null) {
      setState(() {
        _error = 'Nilai potongan BS harus berupa angka bulat Rupiah yang sah.';
        _saving = false;
      });
      return;
    }

    try {
      await ref.read(bsCategoriesProvider.notifier).save(
            BsCategoryEntity(
              id: widget.existing?.id,
              code: _codeCtrl.text,
              name: _nameCtrl.text,
              defaultWarehouseId: _warehouseId,
              deductionValue: parsedDeduction,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on MasterValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan kategori BS: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;
    final warehouses = (ref.watch(warehousesProvider).value ?? const [])
        .where((w) => w.isActive || w.id == _warehouseId)
        .toList();
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;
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
              title: widget.existing == null
                  ? 'Tambah Kategori BS'
                  : 'Ubah Kategori BS',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _codeCtrl,
              enabled: isPrimaryWriter,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Kode Kategori',
                hintText: 'Contoh: BS-ISI-6',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Kategori BS',
                hintText: 'Contoh: BS Isi 6',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _deductionCtrl,
              enabled: isPrimaryWriter,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(
                labelText: 'Nilai Potongan BS per Satuan (Rp)',
                hintText: 'Wajib > Rp0 (contoh: 2500)',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int?>(
              initialValue: selectedWhId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Gudang Tujuan Default (Opsional)',
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text(
                    'Pilih nanti saat retur',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final w in warehouses)
                  DropdownMenuItem<int?>(
                    value: w.id,
                    child: Text(
                      '${w.code} — ${w.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged:
                  isPrimaryWriter ? (v) => setState(() => _warehouseId = v) : null,
            ),
            const SizedBox(height: AppSpacing.xs),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _isActive,
              onChanged: isPrimaryWriter
                  ? (v) => setState(() => _isActive = v)
                  : null,
              title: const Text(
                'Status Kategori Aktif',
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
                  ? 'Simpan Kategori BS'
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
