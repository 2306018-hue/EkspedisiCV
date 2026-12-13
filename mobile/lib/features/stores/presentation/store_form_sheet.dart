import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/store_entities.dart';
import 'store_providers.dart';

class StoreFormSheet extends ConsumerStatefulWidget {
  const StoreFormSheet({super.key, this.existing});

  final StoreEntity? existing;

  static Future<int?> show(BuildContext context, [StoreEntity? existing]) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => StoreFormSheet(existing: existing),
    );
  }

  @override
  ConsumerState<StoreFormSheet> createState() => _StoreFormSheetState();
}

class _StoreFormSheetState extends ConsumerState<StoreFormSheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ownerCtrl;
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
    _ownerCtrl = TextEditingController(text: e?.ownerName ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _ownerCtrl.dispose();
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
      final id = await ref.read(storesProvider.notifier).save(
            StoreEntity(
              id: widget.existing?.id,
              clientUuid: widget.existing?.clientUuid ?? '',
              code: _codeCtrl.text,
              qrToken: widget.existing?.qrToken ?? '',
              name: _nameCtrl.text,
              ownerName: _ownerCtrl.text,
              phone: _phoneCtrl.text,
              address: _addressCtrl.text,
              depositBalance: widget.existing?.depositBalance ?? 0,
              isActive: _isActive,
            ),
          );
      if (mounted) Navigator.of(context).pop(id);
    } on StoreValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan toko: $e');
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
            SheetHeader(
              title: widget.existing == null
                  ? 'Tambah Toko Baru'
                  : 'Ubah Data Toko',
              subtitle:
                  'Kode toko & QR dibuat otomatis jika kode dikosongkan.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _nameCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Toko / Warung',
                hintText: 'Contoh: Toko Berkah Leles',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _ownerCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Nama Pemilik',
                hintText: 'Contoh: Bu Siti',
                helperText: 'Opsional',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final codeField = TextField(
                  controller: _codeCtrl,
                  enabled: isPrimaryWriter,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Kode Toko',
                    hintText: 'Otomatis',
                    helperText: 'Opsional',
                  ),
                );
                final phoneField = TextField(
                  controller: _phoneCtrl,
                  enabled: isPrimaryWriter,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. HP',
                    hintText: '08...',
                    helperText: 'Opsional',
                  ),
                );
                if (constraints.maxWidth < 340) {
                  return Column(
                    children: [
                      codeField,
                      const SizedBox(height: AppSpacing.sm),
                      phoneField,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: codeField),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: phoneField),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _addressCtrl,
              enabled: isPrimaryWriter,
              decoration: const InputDecoration(
                labelText: 'Alamat / Patokan',
                helperText: 'Opsional',
              ),
            ),
            if (widget.existing != null) ...[
              const SizedBox(height: AppSpacing.xs),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _isActive,
                onChanged: isPrimaryWriter
                    ? (v) => setState(() => _isActive = v)
                    : null,
                title: const Text(
                  'Status Toko Aktif',
                  style: TextStyle(fontWeight: FontWeight.w600),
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
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Batal',
                    variant: AppButtonVariant.secondary,
                    onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: isPrimaryWriter
                        ? 'Simpan Toko'
                        : 'Terkunci (Mode Lihat)',
                    isLoading: _saving,
                    onPressed: isPrimaryWriter ? _save : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
