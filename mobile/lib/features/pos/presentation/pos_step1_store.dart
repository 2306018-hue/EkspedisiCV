import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/hardware/hardware_services.dart';
import '../../shell/app_session_provider.dart';
import '../../stores/domain/store_entities.dart';
import '../../stores/presentation/store_form_sheet.dart';
import '../../stores/presentation/store_providers.dart';
import '../data/local_pos_repository.dart';
import 'pos_providers.dart';
import 'pos_receivable_sheet.dart';

class PosStep1Store extends ConsumerStatefulWidget {
  const PosStep1Store({
    super.key,
    required this.tripId,
    required this.onCompletedNonSale,
  });

  final int tripId;
  final VoidCallback onCompletedNonSale;

  @override
  ConsumerState<PosStep1Store> createState() => _PosStep1StoreState();
}

class _PosStep1StoreState extends ConsumerState<PosStep1Store> {
  final _manualCodeCtrl = TextEditingController();
  final _quickSearchCtrl = TextEditingController();
  final _manualReasonCtrl = TextEditingController();
  final _overrideReasonCtrl = TextEditingController();
  bool _showManualPanel = false;
  String? _lookupError;

  static const List<String> _manualReasonChips = [
    'Pilih dari Daftar Toko',
    'QR Rusak/Basah',
    'QR Hilang',
    'Kamera Bermasalah',
  ];

  static const List<String> _overrideReasonChips = [
    'Janji Bayar Minggu Depan',
    'Titip Nota Baru',
    'Sudah Konfirmasi Pemilik',
  ];

  @override
  void dispose() {
    _manualCodeCtrl.dispose();
    _quickSearchCtrl.dispose();
    _manualReasonCtrl.dispose();
    _overrideReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    final token =
        await ref.read(qrScannerServiceProvider).scanStoreQr(context);
    if (token == null || !mounted) return;
    final condition =
        await ref.read(posRepositoryProvider).getStoreConditionByQr(token);
    if (condition == null) {
      setState(() => _lookupError = 'QR toko tidak ditemukan atau nonaktif.');
      return;
    }
    setState(() {
      _lookupError = null;
      _showManualPanel = false;
    });
    ref.read(posWizardProvider.notifier).selectStore(
          condition,
          entryMethod: 'qr_scan',
        );
  }

  Future<void> _selectStoreManually(StoreEntity store) async {
    final reason = _manualReasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(
        () => _lookupError = 'Alasan input toko manual wajib diisi atau dipilih.',
      );
      return;
    }
    final condition = await ref
        .read(posRepositoryProvider)
        .getStoreConditionById(store.id!);
    if (condition == null) return;

    setState(() {
      _lookupError = null;
      _showManualPanel = false;
    });
    ref.read(posWizardProvider.notifier).selectStore(
          condition,
          entryMethod: 'manual_code',
          manualCodeReason: reason,
        );
  }

  Future<void> _selectStoreFromQuickList(StoreEntity store) async {
    final condition = await ref
        .read(posRepositoryProvider)
        .getStoreConditionById(store.id!);
    if (condition == null || !mounted) return;
    setState(() {
      _lookupError = null;
      _showManualPanel = false;
    });
    ref.read(posWizardProvider.notifier).selectStore(
          condition,
          entryMethod: 'manual_code',
          manualCodeReason: _manualReasonCtrl.text.trim().isNotEmpty
              ? _manualReasonCtrl.text.trim()
              : 'Pilih dari Daftar Toko',
        );
  }

  Future<void> _quickAddStore() async {
    final createdId = await StoreFormSheet.show(context);
    if (createdId == null || !mounted) return;
    final condition =
        await ref.read(posRepositoryProvider).getStoreConditionById(createdId);
    if (condition == null) return;
    setState(() {
      _lookupError = null;
      _showManualPanel = false;
    });
    ref.read(posWizardProvider.notifier).selectStore(
          condition,
          entryMethod: 'manual_code',
          manualCodeReason: 'Toko Baru di Jalan',
        );
  }

  @override
  Widget build(BuildContext context) {
    final wiz = ref.watch(posWizardProvider);
    final isBos = ref.watch(appSessionProvider).value?.isBos ?? false;
    final stores = (ref.watch(storesProvider).value ?? const <StoreEntity>[])
        .where((s) => s.isActive)
        .toList();

    final query = _manualCodeCtrl.text.trim().toLowerCase();
    final filteredStores = stores.where((s) {
      if (query.isEmpty) return true;
      return s.code.toLowerCase().contains(query) ||
          s.name.toLowerCase().contains(query) ||
          (s.ownerName ?? '').toLowerCase().contains(query);
    }).toList();

    final quickQuery = _quickSearchCtrl.text.trim().toLowerCase();
    final quickStores = stores.where((s) {
      if (quickQuery.isEmpty) return true;
      return s.code.toLowerCase().contains(quickQuery) ||
          s.name.toLowerCase().contains(quickQuery) ||
          (s.ownerName ?? '').toLowerCase().contains(quickQuery);
    }).toList();

    final selectedStore = wiz.store;
    final isArrearsBlocked = selectedStore != null &&
        selectedStore.hasArrears &&
        !(isBos &&
            wiz.arrearsOverrideEnabled &&
            wiz.arrearsOverrideReason.trim().isNotEmpty);
    final isWideTablet = isWideTabletLayout(context);

    final identifyCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Identifikasi Toko',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Scan QR Toko',
            icon: Icons.qr_code_scanner,
            onPressed: _scanQr,
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cari / Ketik Kode',
                  icon: Icons.keyboard_alt_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () =>
                      setState(() => _showManualPanel = !_showManualPanel),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: AppButton(
                  label: '+ Toko Baru',
                  icon: Icons.add_business_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: _quickAddStore,
                ),
              ),
            ],
          ),
          if (_showManualPanel) ...[
            const Divider(height: 24),
            Text(
              'Alasan Input Kode Manual (Wajib)',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final chip in _manualReasonChips)
                  ChoiceChip(
                    label: Text(chip),
                    selected: _manualReasonCtrl.text.trim() == chip,
                    onSelected: (_) => setState(() {
                      _manualReasonCtrl.text = chip;
                      _lookupError = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _manualReasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Alasan manual',
                hintText: 'Contoh: Stiker QR sobek',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _manualCodeCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Cari Kode atau Nama Toko',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final s in filteredStores.take(5))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  s.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${s.code} • ${s.address ?? "-"}'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () => _selectStoreManually(s),
              ),
          ],
          if (_lookupError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _lookupError!,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );

    final quickStorePickerCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daftar Toko Cepat',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${quickStores.length} toko',
                style: AppTypography.metadata(context),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ketuk toko di bawah untuk langsung memulai layanan tanpa membuka popup tambahan.',
            style: AppTypography.metadata(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _quickSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Cari nama toko, pemilik, atau kode...',
              prefixIcon: Icon(Icons.search, size: 20),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (quickStores.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Toko tidak ditemukan. Coba kata kunci lain atau ketuk "+ Toko Baru".',
                style: AppTypography.metadata(context),
              ),
            )
          else
            for (var i = 0; i < quickStores.take(8).length; i++) ...[
              if (i > 0) const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Row(
                  children: [
                    StatusPill(
                      label: quickStores[i].code,
                      tone: StatusTone.primary,
                      compact: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        quickStores[i].name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  [
                    if (quickStores[i].ownerName != null &&
                        quickStores[i].ownerName!.isNotEmpty)
                      quickStores[i].ownerName!,
                    if (quickStores[i].address != null &&
                        quickStores[i].address!.isNotEmpty)
                      quickStores[i].address!,
                    if (quickStores[i].hasDebt)
                      'Hutang ${formatRupiah(quickStores[i].outstandingDebt)}',
                  ].join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _selectStoreFromQuickList(quickStores[i]),
              ),
            ],
        ],
      ),
    );

    if (selectedStore == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          identifyCard,
          if (!_showManualPanel) ...[
            const SizedBox(height: AppSpacing.md),
            quickStorePickerCard,
          ],
        ],
      );
    }

    final storeInfoCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              StatusPill(
                label: selectedStore.storeCode,
                tone: StatusTone.primary,
                compact: true,
              ),
              StatusPill(
                label: wiz.entryMethod == 'qr_scan'
                    ? 'Via Scan QR'
                    : 'Manual: ${wiz.manualCodeReason}',
                tone: StatusTone.neutral,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            selectedStore.storeName,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (selectedStore.address != null)
            Text(
              selectedStore.address!,
              style: AppTypography.metadata(context),
            ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Belanja Terakhir',
                  style: AppTypography.metadata(context),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  selectedStore.lastInvoiceNo != null
                      ? '${selectedStore.lastInvoiceNo} (${formatRupiah(selectedStore.lastInvoiceAmount ?? 0)})'
                      : 'Belum ada transaksi',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (selectedStore.hasDeposit) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Saldo Deposit Toko',
                    style: AppTypography.metadata(context),
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  amount: selectedStore.depositBalance,
                  color: AppColors.success,
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Tunggakan Jatuh Tempo',
                  style: AppTypography.metadata(context),
                ),
              ),
              const SizedBox(width: 8),
              MoneyText(
                amount: selectedStore.overdueDebt,
                color: selectedStore.hasArrears
                    ? AppColors.danger
                    : AppColors.success,
              ),
            ],
          ),
          if (selectedStore.hasNonOverdueUnpaid) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Tagihan Belum Jatuh Tempo',
                    style: AppTypography.metadata(context),
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  amount:
                      selectedStore.outstandingDebt - selectedStore.overdueDebt,
                  color: AppColors.warning,
                ),
              ],
            ),
          ],
        ],
      ),
    );

    final statusNotices = <Widget>[
      if (!selectedStore.hasArrears && selectedStore.hasNonOverdueUnpaid) ...[
        const SizedBox(height: AppSpacing.md),
        AppCard(
          backgroundColor: AppColors.warningBg,
          borderColor: AppColors.warning.withValues(alpha: 0.4),
          child: Row(
            children: [
              const Icon(Icons.info_outline, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Toko memiliki tagihan belum jatuh tempo / transfer menunggu validasi sebesar ${formatRupiah(selectedStore.outstandingDebt - selectedStore.overdueDebt)}. Belanja baru tetap diizinkan.',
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
      if (selectedStore.hasArrears) ...[
        const SizedBox(height: AppSpacing.md),
        AppCard(
          backgroundColor: AppColors.dangerBg,
          borderColor: AppColors.danger.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.block, color: AppColors.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Belanja Baru Diblokir — Tunggakan Jatuh Tempo ${formatRupiah(selectedStore.overdueDebt)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Toko masih memiliki ${selectedStore.overdueInvoiceCount} nota jatuh tempo belum lunas. Gunakan Bayar Piutang atau Retur BS Saja.',
                style: AppTypography.metadata(context, color: AppColors.danger),
              ),
              if (isBos) ...[
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: wiz.arrearsOverrideEnabled,
                  onChanged: (v) => ref
                      .read(posWizardProvider.notifier)
                      .setArrearsOverride(enabled: v),
                  title: const Text(
                    'Izin Lanjut Jual (Khusus Bos)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.danger,
                    ),
                  ),
                ),
                if (wiz.arrearsOverrideEnabled) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in _overrideReasonChips)
                        ChoiceChip(
                          label: Text(c),
                          selected: wiz.arrearsOverrideReason == c,
                          onSelected: (_) {
                            _overrideReasonCtrl.text = c;
                            ref
                                .read(posWizardProvider.notifier)
                                .setArrearsOverride(enabled: true, reason: c);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextField(
                    controller: _overrideReasonCtrl,
                    onChanged: (v) => ref
                        .read(posWizardProvider.notifier)
                        .setArrearsOverride(enabled: true, reason: v),
                    decoration: const InputDecoration(
                      labelText:
                          'Alasan Izin Lanjut Jual (Wajib tercatat di audit)',
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    ];

    final visitModeCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pilih Mode Kunjungan',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: isArrearsBlocked
                ? 'Belanja Baru (Terkunci Tunggakan)'
                : 'Belanja Baru',
            icon: isArrearsBlocked
                ? Icons.lock_outline
                : Icons.shopping_cart_checkout,
            onPressed: isArrearsBlocked
                ? null
                : () => ref.read(posWizardProvider.notifier).startNewSale(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Bayar Piutang',
                  icon: Icons.payments_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () async {
                    final ok = await PosReceivableSheet.show(
                      context,
                      tripId: widget.tripId,
                      store: selectedStore,
                      entryMethod: wiz.entryMethod,
                      manualCodeReason: wiz.manualCodeReason,
                      startedAt: wiz.startedAt,
                    );
                    if (ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Pembayaran piutang berhasil dicatat.'),
                        ),
                      );
                      widget.onCompletedNonSale();
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: AppButton(
                  label: 'Retur BS Saja',
                  icon: Icons.assignment_return_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () =>
                      ref.read(posWizardProvider.notifier).startBsReturnOnly(),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (isWideTablet) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    identifyCard,
                    const SizedBox(height: AppSpacing.md),
                    storeInfoCard,
                    ...statusNotices,
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 5,
                child: visitModeCard,
              ),
            ],
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        identifyCard,
        const SizedBox(height: AppSpacing.md),
        storeInfoCard,
        ...statusNotices,
        const SizedBox(height: AppSpacing.md),
        visitModeCard,
      ],
    );
  }
}
