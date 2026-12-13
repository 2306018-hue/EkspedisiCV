import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/finance/presentation/finance_providers.dart';
import '../../features/pos/data/local_pos_repository.dart';
import '../../features/pos/domain/pos_entities.dart';
import '../../features/shell/app_session_provider.dart';
import '../../features/trips/presentation/trip_providers.dart';
import '../../features/warehouse_purchase/data/local_purchase_repository.dart';
import '../../features/warehouse_purchase/domain/purchase_entities.dart';
import '../design_system/design_system.dart';
import 'pdf_export_service.dart';

enum _PdfExportScope { allInvoices, selectedInvoices, warehouseRecap }

class PdfExportHubSheet extends ConsumerStatefulWidget {
  const PdfExportHubSheet({
    super.key,
    this.initialTripId,
    this.initialTripCode,
  });

  final int? initialTripId;
  final String? initialTripCode;

  static Future<void> show(
    BuildContext context, {
    int? tripId,
    String? tripCode,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => PdfExportHubSheet(
        initialTripId: tripId,
        initialTripCode: tripCode,
      ),
    );
  }

  @override
  ConsumerState<PdfExportHubSheet> createState() => _PdfExportHubSheetState();
}

class _PdfExportHubSheetState extends ConsumerState<PdfExportHubSheet> {
  int? _tripId;
  _PdfExportScope _scope = _PdfExportScope.allInvoices;
  final Set<int> _selectedInvoiceIds = {};
  List<TripInvoiceListItem> _invoices = const [];
  bool _loadingList = false;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tripId = widget.initialTripId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadTripInvoicesIfNeeded();
    });
  }

  Future<void> _loadTripInvoicesIfNeeded() async {
    final openTrip = ref.read(currentTripProvider).value;
    final closedTrips = ref.read(closedTripsProvider).value ?? const [];
    final effectiveId =
        _tripId ?? openTrip?.id ?? (closedTrips.isNotEmpty ? closedTrips.first.tripId : null);
    if (effectiveId == null) return;

    setState(() {
      _tripId = effectiveId;
      _loadingList = true;
      _error = null;
    });
    try {
      final list = await ref.read(posRepositoryProvider).getTripInvoices(effectiveId);
      if (mounted) {
        setState(() {
          _invoices = list;
          _selectedInvoiceIds
            ..clear()
            ..addAll(list.map((e) => e.id));
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal memuat nota trip: $e');
    } finally {
      if (mounted) setState(() => _loadingList = false);
    }
  }

  Future<void> _export(String tripCode, bool isBos) async {
    if (_tripId == null) return;
    setState(() {
      _exporting = true;
      _error = null;
    });

    try {
      if (_scope == _PdfExportScope.warehouseRecap) {
        if (!isBos) {
          throw Exception('Rekap muat gudang khusus Bos.');
        }
        final purchaseRepo = ref.read(purchaseRepositoryProvider);
        final summaries = await purchaseRepo.getTripPurchases(_tripId!);
        if (summaries.isEmpty) {
          throw Exception('Belum ada pembelian/muat gudang pada trip $tripCode.');
        }
        final details = <WarehousePurchaseDetail>[];
        for (final s in summaries) {
          final d = await purchaseRepo.getPurchaseDetail(s.id);
          if (d != null) details.add(d);
        }
        await PdfExportService.exportWarehouseRecapPdf(
          tripCode: tripCode,
          purchases: details,
        );
      } else {
        final targetIds = _scope == _PdfExportScope.allInvoices
            ? _invoices.map((e) => e.id).toList()
            : _selectedInvoiceIds.toList();
        if (targetIds.isEmpty) {
          throw Exception('Pilih minimal 1 transaksi toko untuk diekspor.');
        }
        final posRepo = ref.read(posRepositoryProvider);
        final receipts = <InvoiceReceiptData>[];
        for (final id in targetIds) {
          final r = await posRepo.getInvoiceReceipt(id);
          if (r != null) receipts.add(r);
        }
        if (receipts.length == 1) {
          await PdfExportService.exportStoreInvoicePdf(receipts.first);
        } else {
          await PdfExportService.exportMultiStoreInvoicesPdf(
            tripCode: tripCode,
            invoices: receipts,
          );
        }
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openTrip = ref.watch(currentTripProvider).value;
    final closedTrips = ref.watch(closedTripsProvider).value ?? const [];
    final isBos = ref.watch(appSessionProvider).value?.isBos ?? false;

    final tripOptions = <({int id, String label, String code})>[
      if (openTrip != null)
        (
          id: openTrip.id,
          label: '${openTrip.tripCode} (${openTrip.isActive ? "Aktif" : "Persiapan"})',
          code: openTrip.tripCode,
        ),
      if (isBos)
        for (final c in closedTrips)
          if (openTrip == null || c.tripId != openTrip.id)
            (
              id: c.tripId,
              label: '${c.tripCode} (Tertutup)',
              code: c.tripCode,
            ),
    ];

    final selectedTripId = tripOptions.any((t) => t.id == _tripId)
        ? _tripId
        : (tripOptions.isNotEmpty ? tripOptions.first.id : null);
    if (_tripId == null && selectedTripId != null && !_loadingList) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tripId == null) {
          _tripId = selectedTripId;
          _loadTripInvoicesIfNeeded();
        }
      });
    }
    final selectedTripCode = tripOptions
        .where((t) => t.id == selectedTripId)
        .map((t) => t.code)
        .firstOrNull ??
        widget.initialTripCode ??
        'TRIP';

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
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
                children: [
                  const MadiJayaLogo(size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pusat Ekspor PDF Resmi',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'CV MADI JAYA • Leles, Garut',
                          style: AppTypography.metadata(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (tripOptions.isEmpty)
                const EmptyStateView(
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'Belum Ada Perjalanan',
                  description:
                      'Buat perjalanan terlebih dahulu sebelum mengekspor dokumen PDF.',
                )
              else ...[
                DropdownButtonFormField<int>(
                  key: ValueKey('pdf_trip_${selectedTripId ?? 0}'),
                  initialValue: selectedTripId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pilih Perjalanan'),
                  items: [
                    for (final t in tripOptions)
                      DropdownMenuItem(
                        value: t.id,
                        child: Text(t.label, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null && v != _tripId) {
                      setState(() => _tripId = v);
                      _loadTripInvoicesIfNeeded();
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Pilih Dokumen PDF',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text('Semua Transaksi Toko (${_invoices.length})'),
                      selected: _scope == _PdfExportScope.allInvoices,
                      onSelected: (_) =>
                          setState(() => _scope = _PdfExportScope.allInvoices),
                      selectedColor: AppColors.primaryContainer,
                    ),
                    ChoiceChip(
                      label: const Text('Pilih Transaksi Tertentu'),
                      selected: _scope == _PdfExportScope.selectedInvoices,
                      onSelected: (_) => setState(
                        () => _scope = _PdfExportScope.selectedInvoices,
                      ),
                      selectedColor: AppColors.primaryContainer,
                    ),
                    if (isBos)
                      ChoiceChip(
                        label: const Text('Rekap Muat Barang Gudang'),
                        selected: _scope == _PdfExportScope.warehouseRecap,
                        onSelected: (_) => setState(
                          () => _scope = _PdfExportScope.warehouseRecap,
                        ),
                        selectedColor: AppColors.primaryContainer,
                      ),
                  ],
                ),
                if (_loadingList) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const LinearProgressIndicator(),
                ] else if (_scope == _PdfExportScope.selectedInvoices) ...[
                  const SizedBox(height: AppSpacing.sm),
                  if (_invoices.isEmpty)
                    Text(
                      'Belum ada transaksi toko pada perjalanan ini.',
                      style: AppTypography.metadata(context),
                    )
                  else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_selectedInvoiceIds.length} dari ${_invoices.length} nota dipilih',
                          style: AppTypography.metadata(context),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              if (_selectedInvoiceIds.length == _invoices.length) {
                                _selectedInvoiceIds.clear();
                              } else {
                                _selectedInvoiceIds
                                  ..clear()
                                  ..addAll(_invoices.map((e) => e.id));
                              }
                            });
                          },
                          child: Text(
                            _selectedInvoiceIds.length == _invoices.length
                                ? 'Kosongkan'
                                : 'Pilih Semua',
                          ),
                        ),
                      ],
                    ),
                    for (final inv in _invoices)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: _selectedInvoiceIds.contains(inv.id),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedInvoiceIds.add(inv.id);
                            } else {
                              _selectedInvoiceIds.remove(inv.id);
                            }
                          });
                        },
                        title: Text(
                          '${inv.invoiceNo} — ${inv.storeName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(formatRupiah(inv.netPayable)),
                      ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Unduh / Cetak PDF',
                  icon: Icons.picture_as_pdf_outlined,
                  isLoading: _exporting,
                  onPressed: () => _export(selectedTripCode, isBos),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
