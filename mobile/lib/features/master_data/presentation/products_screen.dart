import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/hardware/product_photo_helper.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';
import 'widgets/master_search_filter_bar.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _query = '';
  MasterStatusFilter _statusFilter = MasterStatusFilter.all;

  Future<void> _openForm([ProductEntity? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _ProductFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncProducts = ref.watch(productsProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Produk Snack',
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
            hintText: 'Cari kode, nama produk, atau gudang...',
            onQueryChanged: (v) => setState(() => _query = v),
            statusFilter: _statusFilter,
            onStatusChanged: (f) => setState(() => _statusFilter = f),
            isPrimaryWriter: isPrimaryWriter,
          ),
          const Divider(height: 1),
          Expanded(
            child: asyncProducts.when(
              loading: () => const AppLoadingView(),
              error: (err, _) => AppErrorView(
                message: 'Gagal memuat produk: $err',
                onRetry: () => ref.invalidate(productsProvider),
              ),
              data: (items) {
                final filtered = items.where((p) {
                  if (!matchesMasterStatusFilter(p.isActive, _statusFilter)) {
                    return false;
                  }
                  if (_query.isEmpty) return true;
                  return p.name.toLowerCase().contains(_query) ||
                      p.code.toLowerCase().contains(_query) ||
                      (p.warehouseName ?? '').toLowerCase().contains(_query);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Produk Tidak Ditemukan',
                    description:
                        'Ubah kata kunci/filter atau tambahkan produk snack baru.',
                  );
                }

                return ResponsiveContent(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      ResponsiveGrid(
                        children: [
                          for (final prd in filtered)
                            AppCard(
                              onTap: () => _openForm(prd),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ProductThumbnail(
                                        imageLocalPath: prd.imageLocalPath,
                                        imageUrl: prd.imageUrl,
                                        size: 52,
                                        radius: 8,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                StatusPill(
                                                  label: prd.code,
                                                  tone: StatusTone.primary,
                                                  compact: true,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    prd.warehouseName ??
                                                        'Tanpa Gudang',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTypography
                                                        .metadata(context),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                StatusPill(
                                                  label: prd.isActive
                                                      ? 'Aktif'
                                                      : 'Nonaktif',
                                                  tone: prd.isActive
                                                      ? StatusTone.success
                                                      : StatusTone.neutral,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.xs,
                                            ),
                                            Text(
                                              prd.name,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '1 Bal = ${prd.pakPerBal} Pak'
                                              '${prd.pakPerDus != null ? " • 1 Dus = ${prd.pakPerDus} Pak" : ""}',
                                              style: AppTypography.metadata(
                                                context,
                                              ).copyWith(
                                                fontFeatures:
                                                    AppTypography.tabular,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 18),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Harga Jual / Pak',
                                            style:
                                                AppTypography.metadata(context),
                                          ),
                                          MoneyText(
                                            amount: prd.defaultSellPricePak,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '1 Bal = ${formatRupiah(prd.defaultSellPriceBal)}',
                                            style:
                                                AppTypography.metadata(context)
                                                    .copyWith(
                                                      fontFeatures:
                                                          AppTypography.tabular,
                                                    ),
                                          ),
                                        ],
                                      ),
                                      if (prd.defaultModalPak != null)
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              'Modal / Pak',
                                              style: AppTypography.metadata(
                                                context,
                                              ),
                                            ),
                                            MoneyText(
                                              amount: prd.defaultModalPak!,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '1 Bal = ${formatRupiah(prd.defaultModalPak! * prd.pakPerBal)}',
                                              style:
                                                  AppTypography.metadata(
                                                    context,
                                                  ).copyWith(
                                                    fontFeatures:
                                                        AppTypography.tabular,
                                                  ),
                                            ),
                                          ],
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
          primaryLabel:
              isPrimaryWriter ? 'Tambah Produk' : 'Mode Lihat (Terkunci)',
          primaryIcon: isPrimaryWriter ? Icons.add : Icons.lock_outline,
          onPressed: isPrimaryWriter ? () => _openForm() : null,
        ),
      ),
    );
  }
}

class _ProductFormSheet extends ConsumerStatefulWidget {
  const _ProductFormSheet({this.existing});

  final ProductEntity? existing;

  @override
  ConsumerState<_ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<_ProductFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _pakPerBalCtrl;
  late final TextEditingController _pakPerDusCtrl;
  late final TextEditingController _modalCtrl;
  late final TextEditingController _sellCtrl;
  int? _warehouseId;
  String? _imageLocalPath;
  String? _imageUrl;
  late bool _isActive;
  bool _saving = false;
  bool _pickingPhoto = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _warehouseId = e?.warehouseId;
    _imageLocalPath = e?.imageLocalPath;
    _imageUrl = e?.imageUrl;
    _codeCtrl = TextEditingController(text: e?.code ?? '');
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _pakPerBalCtrl = TextEditingController(
      text: e != null ? '${e.pakPerBal}' : '20',
    );
    _pakPerDusCtrl = TextEditingController(
      text: e?.pakPerDus != null ? '${e!.pakPerDus}' : '',
    );
    _modalCtrl = TextEditingController(
      text: e?.defaultModalPak != null ? '${e!.defaultModalPak}' : '',
    );
    _sellCtrl = TextEditingController(
      text: e != null ? '${e.defaultSellPricePak}' : '',
    );
    _isActive = e?.isActive ?? true;

    _pakPerBalCtrl.addListener(_onNumericChanged);
    _modalCtrl.addListener(_onNumericChanged);
    _sellCtrl.addListener(_onNumericChanged);
  }

  void _onNumericChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pakPerBalCtrl.removeListener(_onNumericChanged);
    _modalCtrl.removeListener(_onNumericChanged);
    _sellCtrl.removeListener(_onNumericChanged);
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _pakPerBalCtrl.dispose();
    _pakPerDusCtrl.dispose();
    _modalCtrl.dispose();
    _sellCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() {
      _pickingPhoto = true;
      _error = null;
    });
    try {
      final picked = await pickAndCompressProductPhoto(context);
      if (picked != null && mounted) {
        setState(() {
          _imageLocalPath = picked.localPath;
          _imageUrl = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Gagal memilih foto produk: $e');
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _removePhoto() {
    setState(() {
      _imageLocalPath = null;
      _imageUrl = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    final pakPerBal = int.tryParse(_pakPerBalCtrl.text.trim()) ?? 0;
    final pakPerDusText = _pakPerDusCtrl.text.trim();
    final pakPerDus =
        pakPerDusText.isEmpty ? null : (int.tryParse(pakPerDusText) ?? -1);
    final modal = int.tryParse(_modalCtrl.text.trim()) ?? -1;
    final sell = int.tryParse(_sellCtrl.text.trim()) ?? 0;

    try {
      await ref.read(productsProvider.notifier).save(
            ProductEntity(
              id: widget.existing?.id,
              warehouseId: _warehouseId ?? 0,
              code: _codeCtrl.text,
              name: _nameCtrl.text,
              pakPerBal: pakPerBal,
              pakPerDus: pakPerDus,
              defaultModalPak: modal,
              defaultSellPricePak: sell,
              imageLocalPath: _imageLocalPath,
              imageUrl: _imageUrl,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop();
    } on MasterValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan produk: $e');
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;

    final pakPerBal = int.tryParse(_pakPerBalCtrl.text.trim()) ?? 0;
    final modalPak = int.tryParse(_modalCtrl.text.trim());
    final sellPak = int.tryParse(_sellCtrl.text.trim());
    final isBelowCost =
        modalPak != null && sellPak != null && sellPak > 0 && sellPak < modalPak;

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
              widget.existing == null ? 'Tambah Produk Baru' : 'Ubah Produk',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductThumbnail(
                    imageLocalPath: _imageLocalPath,
                    imageUrl: _imageUrl,
                    size: 64,
                    radius: 10,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Foto Produk (Opsional)',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Membantu Kru menawarkan produk ke warung. Aman disimpan luring.',
                          style: AppTypography.metadata(context),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: isPrimaryWriter && !_pickingPhoto
                                  ? _pickPhoto
                                  : null,
                              icon: const Icon(
                                Icons.add_a_photo_outlined,
                                size: 16,
                              ),
                              label: Text(
                                _pickingPhoto
                                    ? 'Memproses...'
                                    : (_imageLocalPath != null ||
                                            _imageUrl != null)
                                        ? 'Ganti Foto'
                                        : 'Pilih Foto',
                              ),
                            ),
                            if ((_imageLocalPath?.isNotEmpty ?? false) ||
                                (_imageUrl?.isNotEmpty ?? false))
                              TextButton.icon(
                                onPressed: isPrimaryWriter ? _removePhoto : null,
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: AppColors.danger,
                                ),
                                label: const Text(
                                  'Hapus Foto',
                                  style: TextStyle(color: AppColors.danger),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: selectedWhId,
              decoration: const InputDecoration(labelText: 'Gudang Asal Produk'),
              items: [
                for (final w in warehouses)
                  DropdownMenuItem(
                    value: w.id,
                    child: Text('${w.code} — ${w.name}'),
                  ),
              ],
              onChanged:
                  isPrimaryWriter ? (v) => setState(() => _warehouseId = v) : null,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _codeCtrl,
              enabled: isPrimaryWriter,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Kode Produk',
                hintText: 'Contoh: PRD-07',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Produk Snack',
                hintText: 'Contoh: Pilus Cikur Pedas 100g',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _pakPerBalCtrl,
                    enabled: isPrimaryWriter,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Isi 1 Bal (Pak)',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: _pakPerDusCtrl,
                    enabled: isPrimaryWriter,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Isi 1 Dus (Opsional)',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _modalCtrl,
                    enabled: isPrimaryWriter,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Modal / Pak (Rp)',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextField(
                    controller: _sellCtrl,
                    enabled: isPrimaryWriter,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Harga Jual / Pak (Rp)',
                    ),
                  ),
                ),
              ],
            ),
            if (pakPerBal > 0 && (sellPak != null || modalPak != null)) ...[
              const SizedBox(height: AppSpacing.sm),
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
                    if (sellPak != null && sellPak > 0)
                      Text(
                        'Pratinjau Jual: ${formatRupiah(sellPak)} / Pak • 1 Bal ($pakPerBal Pak) = ${formatRupiah(sellPak * pakPerBal)}',
                        style: AppTypography.metadata(context).copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    if (modalPak != null && modalPak >= 0) ...[
                      if (sellPak != null && sellPak > 0)
                        const SizedBox(height: 4),
                      Text(
                        'Pratinjau Modal: ${formatRupiah(modalPak)} / Pak • 1 Bal ($pakPerBal Pak) = ${formatRupiah(modalPak * pakPerBal)}',
                        style: AppTypography.metadata(context).copyWith(
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (isBelowCost) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Perhatian: Harga jual lebih rendah dari modal (selisih -${formatRupiah(modalPak - sellPak)} / Pak). Periksa kembali agar tidak salah ketik nol.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _isActive,
              onChanged: isPrimaryWriter
                  ? (v) => setState(() => _isActive = v)
                  : null,
              title: const Text(
                'Status Produk Aktif',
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
                  ? 'Simpan Produk'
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
