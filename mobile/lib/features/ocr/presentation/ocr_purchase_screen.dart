import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../master_data/presentation/product_form_sheet.dart';
import '../../master_data/presentation/searchable_product_picker_sheet.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../trips/domain/trip_entities.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../warehouse_purchase/presentation/purchase_providers.dart';
import '../data/local_ocr_repository.dart';
import '../data/ocr_scanner_service.dart';
import '../domain/ocr_entities.dart';
import '../domain/ocr_matching_service.dart';
import 'ocr_providers.dart';

class OcrPurchaseScreen extends ConsumerStatefulWidget {
  const OcrPurchaseScreen({super.key});

  @override
  ConsumerState<OcrPurchaseScreen> createState() => _OcrPurchaseScreenState();
}

class _OcrPurchaseScreenState extends ConsumerState<OcrPurchaseScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int? _draftId;
  int? _warehouseId;
  final _invoiceNoCtrl = TextEditingController();
  final _partialPaidCtrl = TextEditingController();
  String? _photoPath;
  String _rawOcrText = '';
  String _paymentStatus = 'paid';
  bool _acknowledgeObligation = false;
  bool _submitting = false;
  String? _error;
  List<OcrVerificationLine> _lines = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _invoiceNoCtrl.dispose();
    _partialPaidCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanReceipt(TripEntity trip) async {
    if (_warehouseId == null) {
      setState(() => _error = 'Pilih gudang pemasok terlebih dahulu.');
      return;
    }
    final result = await ref
        .read(ocrScannerServiceProvider)
        .scanWarehouseReceipt(context);
    if (result == null || !mounted) return;

    final products =
        (ref.read(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();
    final aliases = await ref
        .read(ocrRepositoryProvider)
        .getAliasMapForWarehouse(_warehouseId!);
    final defaultVehicleId =
        trip.vehicles.isNotEmpty ? trip.vehicles.first.vehicleId : null;

    final builtLines = OcrMatchingService.buildVerificationLines(
      rawOcrText: result.rawText,
      products: products,
      warehouseAliases: aliases,
      defaultVehicleId: defaultVehicleId,
    );

    setState(() {
      _photoPath = result.photoPath;
      _rawOcrText = result.rawText;
      _lines = builtLines;
      _error = null;
    });
  }

  Future<void> _reMatchLinesForWarehouse(int warehouseId) async {
    if (_lines.isEmpty) return;
    final products =
        (ref.read(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();
    final aliases = await ref
        .read(ocrRepositoryProvider)
        .getAliasMapForWarehouse(warehouseId);

    setState(() {
      _lines = [
        for (final line in _lines)
          if (line.normalizedName.isEmpty)
            line
          else
            () {
              final match = OcrMatchingService.matchNormalized(
                normalizedInput: line.normalizedName,
                candidates: products,
                frozenWarehouseAliases: aliases,
                config: OcrEvalConfig.aliasThenLevenshtein,
              );
              final matchedProdId =
                  match.band == OcrConfidenceBand.red ? null : match.productId;
              return line.copyWith(
                matchedProductId: matchedProdId,
                clearProduct: matchedProdId == null,
                similarityScore: match.score,
                matchedByAlias: match.matchedByAlias,
                band: match.band,
              );
            }(),
      ];
    });
  }

  void _addManualEmptyLine(TripEntity trip) {
    final defaultVehicleId =
        trip.vehicles.isNotEmpty ? trip.vehicles.first.vehicleId : null;
    setState(() {
      _lines.add(
        OcrVerificationLine(
          lineId: const Uuid().v4(),
          rawText: 'Input Tambahan Manual',
          rawNameText: 'Barang Tambahan',
          normalizedName: '',
          similarityScore: 0,
          matchedByAlias: false,
          band: OcrConfidenceBand.red,
          qty: 1,
          unit: 'Bal',
          unitCostPak: 0,
          vehicleId: defaultVehicleId,
        ),
      );
    });
  }

  void _allocateAllToPriorityOne(TripEntity trip) {
    if (_lines.isEmpty || trip.vehicles.isEmpty) return;
    final p1 = trip.vehicles.first;
    setState(() {
      _lines = [
        for (final line in _lines) line.copyWith(vehicleId: p1.vehicleId),
      ];
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Seluruh ${_lines.length} baris diarahkan ke ${p1.vehicleCode} (${p1.vehicleName}).',
        ),
      ),
    );
  }

  void _allocateEvenlyAcrossVehicles(
    TripEntity trip,
    List<ProductEntity> products,
  ) {
    if (_lines.isEmpty || trip.vehicles.length <= 1) {
      _allocateAllToPriorityOne(trip);
      return;
    }

    final productMap = {
      for (final p in products)
        if (p.id != null) p.id!: p,
    };
    final vehicles = trip.vehicles;
    final n = vehicles.length;
    final nextLines = <OcrVerificationLine>[];

    for (final line in _lines) {
      if (line.qty <= 0) {
        nextLines.add(line.copyWith(vehicleId: vehicles.first.vehicleId));
        continue;
      }

      if (line.qty >= n) {
        final base = line.qty ~/ n;
        final rem = line.qty % n;
        for (var i = 0; i < n; i++) {
          final sliceQty = i == 0 ? base + rem : base;
          if (sliceQty <= 0) continue;
          nextLines.add(
            OcrVerificationLine(
              lineId: i == 0 ? line.lineId : const Uuid().v4(),
              rawText: line.rawText,
              rawNameText: line.rawNameText,
              normalizedName: line.normalizedName,
              matchedProductId: line.matchedProductId,
              suggestedProductId: line.suggestedProductId,
              similarityScore: line.similarityScore,
              matchedByAlias: line.matchedByAlias,
              band: line.band,
              qty: sliceQty,
              unit: line.unit,
              unitCostPak: line.unitCostPak,
              vehicleId: vehicles[i].vehicleId,
            ),
          );
        }
        continue;
      }

      final prod = productMap[line.matchedProductId];
      final totalPak = _computeLinePak(line, prod);
      if (totalPak >= n) {
        final basePak = totalPak ~/ n;
        final remPak = totalPak % n;
        for (var i = 0; i < n; i++) {
          final slicePak = i == 0 ? basePak + remPak : basePak;
          if (slicePak <= 0) continue;
          nextLines.add(
            OcrVerificationLine(
              lineId: i == 0 ? line.lineId : const Uuid().v4(),
              rawText: line.rawText,
              rawNameText: line.rawNameText,
              normalizedName: line.normalizedName,
              matchedProductId: line.matchedProductId,
              suggestedProductId: line.suggestedProductId,
              similarityScore: line.similarityScore,
              matchedByAlias: line.matchedByAlias,
              band: line.band,
              qty: slicePak,
              unit: 'Pak',
              unitCostPak: line.unitCostPak,
              vehicleId: vehicles[i].vehicleId,
            ),
          );
        }
      } else {
        nextLines.add(line.copyWith(vehicleId: vehicles.first.vehicleId));
      }
    }

    setState(() => _lines = nextLines);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Muatan dibagi rata ke $n mobil konvoi (sisa masuk ${vehicles.first.vehicleCode}).',
        ),
      ),
    );
  }

  void _loadDraft(OcrDraftEntity draft) {
    final decoded = (jsonDecode(draft.itemsJson) as List<dynamic>)
        .map((e) => OcrVerificationLine.fromJson(e as Map<String, dynamic>))
        .toList();
    setState(() {
      _draftId = draft.id;
      _warehouseId = draft.warehouseId;
      _invoiceNoCtrl.text = draft.invoiceNo ?? '';
      _photoPath = draft.photoPath;
      _rawOcrText = draft.rawOcrText;
      _lines = decoded;
      _error = null;
    });
    _tabController.animateTo(0);
  }

  Future<void> _saveDraft(TripEntity trip) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final id = await ref.read(ocrRepositoryProvider).saveDraft(
            draftId: _draftId,
            tripId: trip.id,
            warehouseId: _warehouseId ?? 0,
            invoiceNo: _invoiceNoCtrl.text,
            photoPath: _photoPath,
            rawOcrText: _rawOcrText,
            lines: _lines,
          );
      setState(() => _draftId = id);
      ref.invalidate(tripOcrDraftsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Draf OCR tersimpan aman di penyimpanan lokal.',
            ),
            action: SnackBarAction(
              label: 'Beranda',
              textColor: AppColors.primaryContainer,
              onPressed: () {
                if (mounted) context.go(AppRoutes.home);
              },
            ),
          ),
        );
      }
    } on OcrValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan draf OCR: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _finalize(
    TripEntity trip,
    String warehouseName,
    int grandPak,
    int grandTotal,
  ) async {
    FocusScope.of(context).unfocus();
    final confirmed = await ConfirmBottomSheet.show(
      context,
      title: 'Finalisasi Nota & Masuk Stok?',
      description:
          'Foto nota diarsipkan, seluruh barang masuk ke Mobil pilihan (1–${trip.vehicleCount}), kamus alias diperbarui, dan aplikasi otomatis kembali ke Beranda.',
      confirmLabel: 'Simpan & Kembali ke Beranda',
      summaryLines: [
        SummaryLine(label: 'Gudang Pemasok', value: warehouseName),
        SummaryLine(
          label: 'Total Barang',
          value: '${_lines.length} baris • $grandPak Pak',
        ),
        SummaryLine(
          label: 'Total Nilai Nota',
          value: formatRupiah(grandTotal),
          isHighlighted: true,
        ),
      ],
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final paid = _paymentStatus == 'partial'
        ? (int.tryParse(_partialPaidCtrl.text.trim()) ?? 0)
        : 0;

    try {
      await ref.read(ocrRepositoryProvider).finalizeOcrPurchase(
            draftId: _draftId,
            tripId: trip.id,
            warehouseId: _warehouseId ?? 0,
            invoiceNo: _invoiceNoCtrl.text,
            photoPath: _photoPath,
            paymentStatus: _paymentStatus,
            paidAmount: paid,
            acknowledgeArrearsOverride: _acknowledgeObligation,
            lines: _lines,
          );

      final savedWhId = _warehouseId;
      setState(() {
        _draftId = null;
        _photoPath = null;
        _rawOcrText = '';
        _lines = [];
        _invoiceNoCtrl.clear();
        _partialPaidCtrl.clear();
        _acknowledgeObligation = false;
        _paymentStatus = 'paid';
      });

      if (savedWhId != null) {
        ref.invalidate(warehouseObligationProvider(savedWhId));
      }
      ref.invalidate(warehousesProvider);
      ref.invalidate(tripPurchasesProvider(trip.id));
      ref.invalidate(tripOcrDraftsProvider);
      ref.invalidate(warehouseAliasesProvider(null));
      if (savedWhId != null) {
        ref.invalidate(warehouseAliasesProvider(savedWhId));
      }
      ref.invalidate(fleetStockProvider);
      ref.invalidate(currentTripProvider);
      ref.invalidate(syncQueueProvider);
      ref.invalidate(handoverStatusProvider);
      ref.invalidate(appSessionProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nota OCR selesai dimuat ke mobil! Kembali ke Beranda.',
            ),
          ),
        );
        context.go(AppRoutes.home);
      }
    } on OcrValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal finalisasi OCR: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripAsync = ref.watch(currentTripProvider);
    final shellState = ref.watch(appSessionProvider).value;
    final isPrimary = shellState?.isPrimaryWriter ?? true;
    final isOnline = shellState?.isOnline ?? true;

    return tripAsync.when(
      loading: () => const Scaffold(
        body: AppLoadingView(message: 'Memuat data perjalanan...'),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Pindai Nota Gudang (OCR)')),
        body: AppErrorView(
          message: 'Gagal memuat perjalanan: $err',
          onRetry: () => ref.invalidate(currentTripProvider),
        ),
      ),
      data: (trip) {
        if (trip == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Pindai Nota Gudang (OCR)')),
            body: const EmptyStateView(
              icon: Icons.route_outlined,
              title: 'Belum Ada Perjalanan Aktif',
              description:
                  'Buat perjalanan terlebih dahulu di tab Beranda sebelum memindai nota gudang.',
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.canvas,
          appBar: AppBar(
            title: const Text(
              'Pindai Nota Gudang (OCR)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            actions: [
              if (isTabletLayout(context))
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton.icon(
                    onPressed: () => context.push(AppRoutes.ocrAliases),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text(
                      'Kamus Alias',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Kelola Kamus Alias',
                  onPressed: () => context.push(AppRoutes.ocrAliases),
                  icon: const Icon(Icons.menu_book_outlined),
                ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Verifikasi OCR'),
                Tab(text: 'Draf OCR'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildVerificationTab(context, trip, isPrimary, isOnline),
              _DraftsTab(
                isPrimaryWriter: isPrimary,
                onLoadDraft: _loadDraft,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _applyPickedProductForLine(
    int index,
    ProductEntity picked, {
    bool saveAlias = false,
  }) async {
    final currentLine = _lines[index];
    setState(() {
      _lines[index] = currentLine.copyWith(
        matchedProductId: picked.id,
        unitCostPak: currentLine.unitCostPak > 0
            ? currentLine.unitCostPak
            : (picked.defaultModalPak ?? 0),
      );
    });
    final whId = _warehouseId;
    if (saveAlias && whId != null && picked.id != null) {
      await ref.read(ocrRepositoryProvider).upsertAlias(
            warehouseId: whId,
            rawAlias: currentLine.rawText,
            productId: picked.id!,
          );
      ref.invalidate(warehouseAliasesProvider(whId));
    }
  }

  Future<void> _pickProductForLine(int index) async {
    final line = _lines[index];
    final picked = await SearchableProductPickerSheet.show(
      context,
      selectedProductId: line.matchedProductId,
      preferredWarehouseId: _warehouseId,
      allowCreateNew: true,
      initialCreateName: line.rawText.trim(),
      initialCreateModalPak: line.unitCostPak > 0 ? line.unitCostPak : null,
    );
    if (picked == null || !mounted) return;
    final wasCreatedOrUnmatched = line.matchedProductId == null;
    await _applyPickedProductForLine(
      index,
      picked,
      saveAlias: wasCreatedOrUnmatched,
    );
  }

  Future<void> _quickCreateProductForLine(int index) async {
    final line = _lines[index];
    final created = await ProductFormSheet.show(
      context,
      initialWarehouseId: _warehouseId,
      initialName: line.rawText.trim(),
      initialModalPak: line.unitCostPak > 0 ? line.unitCostPak : null,
      isQuickCreate: true,
    );
    if (created == null || !mounted) return;
    await _applyPickedProductForLine(index, created, saveAlias: true);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Produk "${created.name}" disimpan & dipetakan ke baris nota ini.',
          ),
        ),
      );
    }
  }

  Widget _buildVerificationTab(
    BuildContext context,
    TripEntity trip,
    bool isPrimary,
    bool isOnline,
  ) {
    final warehouses =
        (ref.watch(warehousesProvider).value ?? const <WarehouseEntity>[])
            .where((w) => w.isActive)
            .toList();
    final products =
        (ref.watch(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;
    final obligationAsync = selectedWhId != null
        ? ref.watch(warehouseObligationProvider(selectedWhId))
        : null;

    return Column(
      children: [
        Expanded(
          child: ResponsiveContent(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                if (!isPrimary)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                    ),
                    child: const Text(
                      'Mode Lihat: verifikasi & simpan nota OCR terkunci pada HP Utama.',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                if (!isOnline)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.controlRadius,
                      ),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.wifi_off, color: AppColors.danger),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sedang Offline — Finalisasi OCR Ditahan',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Arsip foto nota OCR memerlukan koneksi internet. Simpan sebagai Draf OCR atau gunakan Input Pembelian Manual secara luring.',
                          style: AppTypography.metadata(
                            context,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 8),
                        AppButton(
                          label: 'Buka Input Pembelian Manual',
                          variant: AppButtonVariant.secondary,
                          onPressed: () => context.pushReplacement(
                            AppRoutes.warehousePurchase,
                          ),
                        ),
                      ],
                    ),
                  ),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: selectedWhId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Gudang Pemasok',
                        ),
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
                        onChanged: isPrimary
                            ? (v) {
                                setState(() {
                                  _warehouseId = v;
                                  _acknowledgeObligation = false;
                                  _error = null;
                                });
                                if (v != null) _reMatchLinesForWarehouse(v);
                              }
                            : null,
                      ),
                      if (obligationAsync != null)
                        obligationAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(),
                          ),
                          error: (_, _) => const SizedBox.shrink(),
                          data: (ob) {
                            if (!ob.hasObligation) return const SizedBox.shrink();
                            return Container(
                              margin: const EdgeInsets.only(top: AppSpacing.sm),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color: AppColors.dangerBg,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.controlRadius,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Gudang Memiliki Tunggakan ${formatRupiah(ob.totalObligation)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                  if (isPrimary)
                                    CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: _acknowledgeObligation,
                                      activeColor: AppColors.danger,
                                      onChanged: (v) => setState(
                                        () =>
                                            _acknowledgeObligation = v ?? false,
                                      ),
                                      title: const Text(
                                        'Konfirmasi tetap lanjut pembelian baru',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _invoiceNoCtrl,
                        enabled: isPrimary,
                        decoration: const InputDecoration(
                          labelText: 'Nomor Nota Gudang (Opsional)',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label: _photoPath == null
                            ? 'Pindai Foto Nota (OCR)'
                            : 'Pindai Ulang Nota (OCR)',
                        icon: Icons.document_scanner_outlined,
                        onPressed: isPrimary ? () => _scanReceipt(trip) : null,
                      ),
                      if (_photoPath != null) ...[
                        const SizedBox(height: 8),
                        StatusPill(
                          label: 'Foto nota siap: ${_photoPath!.split('/').last}',
                          tone: StatusTone.success,
                          compact: true,
                          icon: Icons.image_outlined,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: AppColors.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Skor kemiripan hanyalah indikator pencocokan nama, bukan jaminan kebenaran OCR. Periksa produk, jumlah, satuan, & harga tiap kartu sebelum finalisasi.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kartu Verifikasi (${_lines.length} baris)',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: isPrimary
                          ? () => _addManualEmptyLine(trip)
                          : null,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Baris'),
                    ),
                  ],
                ),
                if (_lines.isNotEmpty && trip.vehicles.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alokasi Cepat (Waktu Mepet)',
                          style: AppTypography.metadata(context).copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: isPrimary
                                  ? () => _allocateAllToPriorityOne(trip)
                                  : null,
                              icon: const Icon(Icons.looks_one_outlined, size: 18),
                              label: Text(
                                'Semua ke ${trip.vehicles.first.vehicleCode} (P1)',
                              ),
                            ),
                            if (trip.vehicles.length > 1)
                              OutlinedButton.icon(
                                onPressed: isPrimary
                                    ? () => _allocateEvenlyAcrossVehicles(
                                          trip,
                                          products,
                                        )
                                    : null,
                                icon: const Icon(Icons.call_split, size: 18),
                                label: Text(
                                  'Bagi Rata ke ${trip.vehicles.length} Mobil',
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                if (_lines.isEmpty)
                  const EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum Ada Hasil Pindai Nota',
                    description:
                        'Pilih gudang lalu ketuk "Pindai Foto Nota (OCR)" untuk membaca teks nota otomatis.',
                  )
                else ...[
                  () {
                    final greenCount = _lines
                        .where((l) => l.band == OcrConfidenceBand.green)
                        .length;
                    final yellowCount = _lines
                        .where((l) => l.band == OcrConfidenceBand.yellow)
                        .length;
                    final redCount = _lines
                        .where((l) => l.band == OcrConfidenceBand.red)
                        .length;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusPill(
                            label: '$greenCount Hijau (Cocok)',
                            tone: StatusTone.success,
                            compact: true,
                          ),
                          StatusPill(
                            label: '$yellowCount Kuning (Cek)',
                            tone: StatusTone.warning,
                            compact: true,
                          ),
                          StatusPill(
                            label: '$redCount Merah (Pilih)',
                            tone: StatusTone.danger,
                            compact: true,
                          ),
                          if (redCount > 0 && isPrimary)
                            ActionChip(
                              avatar: const Icon(
                                Icons.delete_sweep_outlined,
                                size: 16,
                                color: AppColors.danger,
                              ),
                              label: const Text(
                                'Hapus Semua Baris Merah',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger,
                                ),
                              ),
                              backgroundColor: AppColors.dangerBg,
                              side: BorderSide(
                                color: AppColors.danger.withValues(alpha: 0.35),
                              ),
                              onPressed: () => setState(() {
                                _lines = _lines
                                    .where((l) => l.band != OcrConfidenceBand.red)
                                    .toList();
                              }),
                            ),
                        ],
                      ),
                    );
                  }(),
                  for (var i = 0; i < _lines.length; i++) ...[
                    _OcrLineVerificationCard(
                      line: _lines[i],
                      products: products,
                      vehicles: trip.vehicles,
                      enabled: isPrimary,
                      onPickProduct: () => _pickProductForLine(i),
                      onQuickCreateProduct: () =>
                          _quickCreateProductForLine(i),
                      onChanged: (updated) =>
                          setState(() => _lines[i] = updated),
                      onDelete: () => setState(() => _lines.removeAt(i)),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
                if (_lines.isNotEmpty) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pembayaran ke Gudang',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'paid',
                                label: Text(
                                  'Lunas',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ButtonSegment(
                                value: 'partial',
                                label: Text(
                                  'Sebagian',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              ButtonSegment(
                                value: 'unpaid',
                                label: Text(
                                  'Tempo',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            selected: {_paymentStatus},
                            onSelectionChanged: isPrimary
                                ? (s) =>
                                    setState(() => _paymentStatus = s.first)
                                : null,
                          ),
                        ),
                        if (_paymentStatus == 'partial') ...[
                          const SizedBox(height: AppSpacing.sm),
                          TextField(
                            controller: _partialPaidCtrl,
                            enabled: isPrimary,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Nominal Dibayar Sekarang (Rp)',
                              prefixText: 'Rp ',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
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
          ),
        ),
        if (_lines.isNotEmpty)
          () {
            final productMap = {
              for (final p in products)
                if (p.id != null) p.id!: p,
            };
            var grandPak = 0;
            var grandTotal = 0;
            for (final line in _lines) {
              final p = productMap[line.matchedProductId];
              final pak = _computeLinePak(line, p);
              if (pak > 0 && line.unitCostPak >= 0) {
                grandPak += pak;
                grandTotal += pak * line.unitCostPak;
              }
            }
            return Container(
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
                child: ResponsiveContent(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Total Nota (${_lines.length} baris • $grandPak Pak)',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metadata(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatRupiah(grandTotal),
                            style: AppTypography.numberMedium(
                              context,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: 'Simpan Draf',
                              variant: AppButtonVariant.secondary,
                              isLoading: _submitting,
                              onPressed:
                                  isPrimary ? () => _saveDraft(trip) : null,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              label: isOnline
                                  ? 'Finalisasi & Masuk Stok'
                                  : 'Offline (Simpan Draf)',
                              icon: isOnline
                                  ? Icons.check_circle_outline
                                  : Icons.wifi_off,
                              isLoading: _submitting,
                              onPressed: (isPrimary && isOnline)
                                  ? () {
                                      final whName = warehouses
                                              .cast<WarehouseEntity?>()
                                              .firstWhere(
                                                (w) => w?.id == _warehouseId,
                                                orElse: () => null,
                                              )
                                              ?.name ??
                                          'Gudang Pemasok';
                                      _finalize(
                                        trip,
                                        whName,
                                        grandPak,
                                        grandTotal,
                                      );
                                    }
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }(),
      ],
    );
  }
}

int _computeLinePak(OcrVerificationLine line, ProductEntity? product) {
  if (line.qty <= 0 || product == null) return 0;
  return switch (line.unit) {
    'Bal' => line.qty * product.pakPerBal,
    'Dus' => line.qty * (product.pakPerDus ?? 0),
    _ => line.qty,
  };
}

class _OcrLineVerificationCard extends StatelessWidget {
  const _OcrLineVerificationCard({
    required this.line,
    required this.products,
    required this.vehicles,
    required this.enabled,
    required this.onPickProduct,
    required this.onQuickCreateProduct,
    required this.onChanged,
    required this.onDelete,
  });

  final OcrVerificationLine line;
  final List<ProductEntity> products;
  final List<TripVehicleEntity> vehicles;
  final bool enabled;
  final VoidCallback onPickProduct;
  final VoidCallback onQuickCreateProduct;
  final ValueChanged<OcrVerificationLine> onChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final (Color stripColor, StatusTone tone, String bandLabel) =
        switch (line.band) {
      OcrConfidenceBand.green => (
          AppColors.success,
          StatusTone.success,
          line.matchedByAlias
              ? '100.00% • Alias Gudang'
              : '${line.similarityScore.toStringAsFixed(2)}% • Cocok Tinggi',
        ),
      OcrConfidenceBand.yellow => (
          AppColors.warning,
          StatusTone.warning,
          '${line.similarityScore.toStringAsFixed(2)}% • Perlu Cek',
        ),
      OcrConfidenceBand.red => (
          AppColors.danger,
          StatusTone.danger,
          '${line.similarityScore.toStringAsFixed(2)}% • Pilih Manual',
        ),
    };

    final selectedProduct = products.cast<ProductEntity?>().firstWhere(
          (p) => p?.id == line.matchedProductId,
          orElse: () => null,
        );
    final selectedVehicleId =
        vehicles.any((v) => v.vehicleId == line.vehicleId)
            ? line.vehicleId
            : null;
    final totalPak = _computeLinePak(line, selectedProduct);
    final subtotal = (totalPak > 0 && line.unitCostPak >= 0)
        ? totalPak * line.unitCostPak
        : 0;

    final inlineWarnings = <String>[
      if (line.qty <= 0) 'Jumlah harus lebih dari 0',
      if (line.unitCostPak < 0) 'Harga beli tidak boleh negatif',
      if (line.unit == 'Dus' &&
          selectedProduct != null &&
          (selectedProduct.pakPerDus == null || selectedProduct.pakPerDus! <= 0))
        'Produk tidak memiliki rasio Dus — pilih Bal atau Pak',
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: stripColor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: StatusPill(
                            label: bandLabel,
                            tone: tone,
                            compact: true,
                          ),
                        ),
                        if (enabled)
                          IconButton(
                            tooltip: 'Hapus baris (non-barang)',
                            onPressed: onDelete,
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                              size: 20,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      'Terbaca: "${line.rawText}"',
                      style: AppTypography.metadata(context),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: enabled ? onPickProduct : null,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.controlRadius,
                            ),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Produk Terkait (Ketuk Cari)',
                                suffixIcon: Icon(
                                  Icons.search,
                                  size: 20,
                                ),
                              ),
                              child: Text(
                                selectedProduct != null
                                    ? '${selectedProduct.code} — ${selectedProduct.name}'
                                    : '-- Ketuk untuk Pilih Produk --',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: selectedProduct != null
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selectedProduct != null
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (enabled) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Tambah Produk Baru dari baris ini',
                            child: SizedBox(
                              height: 52,
                              child: OutlinedButton(
                                onPressed: onQuickCreateProduct,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: const BorderSide(
                                    color: AppColors.primary,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.controlRadius,
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.add_box_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (enabled && selectedProduct == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: onQuickCreateProduct,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                            ),
                            icon: const Icon(Icons.add_circle_outline, size: 16),
                            label: const Text(
                              'Belum ada di master? + Tambah Produk Baru',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            key: ValueKey('qty_${line.lineId}'),
                            initialValue: '${line.qty}',
                            enabled: enabled,
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Qty',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 14,
                              ),
                            ),
                            onChanged: (v) {
                              final parsed = int.tryParse(v.trim()) ?? 0;
                              onChanged(line.copyWith(qty: parsed));
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            initialValue: line.unit,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Satuan',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 14,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'Bal',
                                child: Text(
                                  'Bal',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'Dus',
                                child: Text(
                                  'Dus',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'Pak',
                                child: Text(
                                  'Pak',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: enabled
                                ? (v) {
                                    if (v != null) {
                                      onChanged(line.copyWith(unit: v));
                                    }
                                  }
                                : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            key: ValueKey(
                              'cost_${line.lineId}_${line.matchedProductId}',
                            ),
                            initialValue: formatNumberId(line.unitCostPak),
                            enabled: enabled,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              ThousandsSeparatorInputFormatter(),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Harga / Pak',
                              prefixText: 'Rp ',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 14,
                              ),
                            ),
                            onChanged: (v) {
                              final parsed = parseFormattedDigits(v);
                              onChanged(line.copyWith(unitCostPak: parsed));
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sortir Masuk ke Mobil:',
                      style: AppTypography.metadata(context).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final v in vehicles)
                          ChoiceChip(
                            label: Text(
                              '${v.deductionPriority}. ${v.vehicleName}',
                            ),
                            selected: selectedVehicleId == v.vehicleId,
                            onSelected: enabled
                                ? (_) => onChanged(
                                      line.copyWith(vehicleId: v.vehicleId),
                                    )
                                : null,
                            selectedColor: AppColors.primaryContainer,
                            backgroundColor: AppColors.canvas,
                            side: BorderSide(
                              color: selectedVehicleId == v.vehicleId
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selectedVehicleId == v.vehicleId
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    if (selectedProduct != null && totalPak > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${line.qty} ${line.unit} = $totalPak Pak',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metadata(context).copyWith(
                                fontFeatures: AppTypography.tabular,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Subtotal: ${formatRupiah(subtotal)}',
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metadata(
                                context,
                                color: AppColors.primary,
                              ).copyWith(
                                fontFeatures: AppTypography.tabular,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (inlineWarnings.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          inlineWarnings.join(' • '),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftsTab extends ConsumerWidget {
  const _DraftsTab({
    required this.isPrimaryWriter,
    required this.onLoadDraft,
  });

  final bool isPrimaryWriter;
  final ValueChanged<OcrDraftEntity> onLoadDraft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draftsAsync = ref.watch(tripOcrDraftsProvider);

    return draftsAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat draf OCR: $err',
        onRetry: () => ref.invalidate(tripOcrDraftsProvider),
      ),
      data: (drafts) {
        if (drafts.isEmpty) {
          return const EmptyStateView(
            icon: Icons.drafts_outlined,
            title: 'Belum Ada Draf OCR',
            description:
                'Draf nota yang disimpan saat sinyal offline akan tampil di sini agar bisa difinalisasi saat online.',
          );
        }

        return ResponsiveContent(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              for (final d in drafts) ...[
                AppCard(
                  onTap: () => onLoadDraft(d),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.warehouseName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${d.invoiceNo ?? "Tanpa No. Nota"} • Diperbarui ${d.updatedAt}',
                              style: AppTypography.metadata(context),
                            ),
                          ],
                        ),
                      ),
                      if (isPrimaryWriter)
                        IconButton(
                          onPressed: () async {
                            final ok = await ConfirmBottomSheet.show(
                              context,
                              title: 'Hapus Draf OCR?',
                              description:
                                  'Draf nota ini akan dihapus permanen dari penyimpanan lokal.',
                              confirmLabel: 'Hapus',
                              isDangerous: true,
                            );
                            if (!ok) return;
                            await ref.read(ocrRepositoryProvider).deleteDraft(d.id);
                            ref.invalidate(tripOcrDraftsProvider);
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.danger,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ),
        );
      },
    );
  }
}
