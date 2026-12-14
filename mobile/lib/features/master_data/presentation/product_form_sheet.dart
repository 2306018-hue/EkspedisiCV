import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/hardware/product_photo_helper.dart';
import '../../shell/app_session_provider.dart';
import '../domain/master_entities.dart';
import 'master_providers.dart';

/// Responsive Create / Edit Product form (Bos only).
/// - Phone (< 600dp): 1-column modal bottom sheet with sticky Save CTA.
/// - Tablet (>= 600dp): centered Dialog (maxWidth 680) with balanced 2-column layout.
class ProductFormSheet extends ConsumerStatefulWidget {
  const ProductFormSheet({
    super.key,
    this.existing,
    this.initialWarehouseId,
    this.initialName,
    this.initialModalPak,
    this.isQuickCreate = false,
  });

  final ProductEntity? existing;
  final int? initialWarehouseId;
  final String? initialName;
  final int? initialModalPak;
  final bool isQuickCreate;

  static Future<ProductEntity?> show(
    BuildContext context, {
    ProductEntity? existing,
    int? initialWarehouseId,
    String? initialName,
    int? initialModalPak,
    bool isQuickCreate = false,
  }) {
    final isTablet = MediaQuery.sizeOf(context).width >= AppBreakpoints.tablet;
    if (isTablet) {
      return showDialog<ProductEntity>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.all(AppSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
            child: ProductFormSheet(
              existing: existing,
              initialWarehouseId: initialWarehouseId,
              initialName: initialName,
              initialModalPak: initialModalPak,
              isQuickCreate: isQuickCreate,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<ProductEntity>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: ProductFormSheet(
          existing: existing,
          initialWarehouseId: initialWarehouseId,
          initialName: initialName,
          initialModalPak: initialModalPak,
          isQuickCreate: isQuickCreate,
        ),
      ),
    );
  }

  @override
  ConsumerState<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends ConsumerState<ProductFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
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
    _warehouseId = e?.warehouseId ?? widget.initialWarehouseId;
    _imageLocalPath = e?.imageLocalPath;
    _imageUrl = e?.imageUrl;

    String initialCode = e?.code ?? '';
    if (e == null) {
      final existingProducts = ref.read(productsProvider).value ?? const [];
      var maxNum = existingProducts.length;
      for (final p in existingProducts) {
        final match = RegExp(r'^PRD-(\d+)$').firstMatch(p.code.toUpperCase());
        if (match != null) {
          final parsed = int.tryParse(match.group(1)!) ?? 0;
          if (parsed > maxNum) maxNum = parsed;
        }
      }
      initialCode = 'PRD-${(maxNum + 1).toString().padLeft(2, '0')}';
    }

    _codeCtrl = TextEditingController(text: initialCode);
    _nameCtrl = TextEditingController(
      text: e?.name ?? widget.initialName ?? '',
    );
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _pakPerBalCtrl = TextEditingController(
      text: e != null ? '${e.pakPerBal}' : '20',
    );
    _pakPerDusCtrl = TextEditingController(
      text: e?.pakPerDus != null ? '${e!.pakPerDus}' : '',
    );
    _modalCtrl = TextEditingController(
      text: e?.defaultModalPak != null
          ? '${e!.defaultModalPak}'
          : ((widget.initialModalPak ?? 0) > 0
                ? '${widget.initialModalPak}'
                : ''),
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
    _descCtrl.dispose();
    _pakPerBalCtrl.dispose();
    _pakPerDusCtrl.dispose();
    _modalCtrl.dispose();
    _sellCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ProductPhotoSource source) async {
    if (_pickingPhoto) return;
    setState(() {
      _pickingPhoto = true;
      _error = null;
    });
    try {
      final picked = await pickAndCompressProductPhoto(context, source: source);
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
      final saved = await ref.read(productsProvider.notifier).save(
            ProductEntity(
              id: widget.existing?.id,
              warehouseId: _warehouseId ?? 0,
              code: _codeCtrl.text,
              name: _nameCtrl.text,
              description: _descCtrl.text,
              pakPerBal: pakPerBal,
              pakPerDus: pakPerDus,
              defaultModalPak: modal,
              defaultSellPricePak: sell,
              imageLocalPath: _imageLocalPath,
              imageUrl: _imageUrl,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop(saved);
    } on MasterValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan produk: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool get _hasPhoto =>
      (_imageLocalPath?.isNotEmpty ?? false) || (_imageUrl?.isNotEmpty ?? false);

  Widget _buildPhotoAndDescriptionSection(bool isPrimaryWriter) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Foto Produk (Opsional)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_hasPhoto)
                    TextButton.icon(
                      onPressed: isPrimaryWriter ? _removePhoto : null,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Hapus Foto'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ProductThumbnail(
                imageLocalPath: _imageLocalPath,
                imageUrl: _imageUrl,
                width: double.infinity,
                height: 156,
                radius: 10,
                placeholderLabel:
                    'Tambahkan foto kemasan snack agar mudah ditawarkan ke warung',
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isPrimaryWriter && !_pickingPhoto
                          ? () => _pickPhoto(ProductPhotoSource.camera)
                          : null,
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: Text(_hasPhoto ? 'Ganti Kamera' : 'Kamera'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isPrimaryWriter && !_pickingPhoto
                          ? () => _pickPhoto(ProductPhotoSource.gallery)
                          : null,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(_hasPhoto ? 'Ganti Galeri' : 'Galeri'),
                    ),
                  ),
                ],
              ),
              if (_pickingPhoto) ...[
                const SizedBox(height: 6),
                const LinearProgressIndicator(minHeight: 2),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _descCtrl,
          enabled: isPrimaryWriter,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Deskripsi Makanan (Opsional)',
            hintText:
                'Contoh: Basreng renyah bumbu pedas daun jeruk, kemasan 100g, isi 20 pak per bal.',
            alignLabelWithHint: true,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsSection(
    BuildContext context,
    bool isPrimaryWriter,
    List<WarehouseEntity> warehouses,
    int? selectedWhId,
  ) {
    final pakPerBal = int.tryParse(_pakPerBalCtrl.text.trim()) ?? 0;
    final modalPak = int.tryParse(_modalCtrl.text.trim());
    final sellPak = int.tryParse(_sellCtrl.text.trim());
    final isBelowCost =
        modalPak != null && sellPak != null && sellPak > 0 && sellPak < modalPak;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          initialValue: selectedWhId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Gudang Asal Produk'),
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
          textCapitalization: TextCapitalization.words,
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
                  if (sellPak != null && sellPak > 0) const SizedBox(height: 4),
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
          onChanged:
              isPrimaryWriter ? (v) => setState(() => _isActive = v) : null,
          title: const Text(
            'Status Produk Aktif',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;
    final warehouses = (ref.watch(warehousesProvider).value ?? const [])
        .where((w) => w.isActive || w.id == _warehouseId)
        .toList();
    if (_warehouseId == null && warehouses.isNotEmpty) {
      _warehouseId = warehouses.first.id;
    }
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;
    final isTablet = MediaQuery.sizeOf(context).width >= AppBreakpoints.tablet;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final title = widget.existing != null
        ? 'Ubah Produk'
        : (widget.isQuickCreate ? 'Tambah Produk Cepat' : 'Tambah Produk Baru');

    return Padding(
      padding: EdgeInsets.only(bottom: isTablet ? 0 : bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: SheetHeader(
              title: title,
              subtitle: widget.isQuickCreate
                  ? 'Langsung tersimpan ke master & dipakai di baris ini.'
                  : null,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: isTablet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildPhotoAndDescriptionSection(
                            isPrimaryWriter,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _buildDetailsSection(
                            context,
                            isPrimaryWriter,
                            warehouses,
                            selectedWhId,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPhotoAndDescriptionSection(isPrimaryWriter),
                        const SizedBox(height: AppSpacing.sm),
                        _buildDetailsSection(
                          context,
                          isPrimaryWriter,
                          warehouses,
                          selectedWhId,
                        ),
                      ],
                    ),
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
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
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
          ),
        ],
      ),
    );
  }
}
