import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design_system/design_system.dart';
import '../../master_data/domain/master_entities.dart';
import '../../master_data/presentation/master_providers.dart';
import '../../shell/app_session_provider.dart';
import '../data/local_ocr_repository.dart';
import '../domain/ocr_entities.dart';
import '../domain/ocr_matching_service.dart';
import 'ocr_providers.dart';

class OcrAliasManagerScreen extends ConsumerWidget {
  const OcrAliasManagerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          title: const Text(
            'Kamus Alias & Evaluasi OCR',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            tabs: [
              Tab(text: 'Kamus Alias Gudang'),
              Tab(text: 'Simulasi Evaluasi A/B/C'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _AliasDictionaryTab(),
            _ConfigEvaluationTab(),
          ],
        ),
      ),
    );
  }
}

class _AliasDictionaryTab extends ConsumerStatefulWidget {
  const _AliasDictionaryTab();

  @override
  ConsumerState<_AliasDictionaryTab> createState() =>
      _AliasDictionaryTabState();
}

class _AliasDictionaryTabState extends ConsumerState<_AliasDictionaryTab> {
  int? _warehouseFilterId;
  String _query = '';

  Future<void> _openAddAliasSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _AddAliasSheet(initialWarehouseId: _warehouseFilterId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final warehouses =
        (ref.watch(warehousesProvider).value ?? const <WarehouseEntity>[])
            .where((w) => w.isActive)
            .toList();
    final aliasesAsync = ref.watch(warehouseAliasesProvider(_warehouseFilterId));
    final isPrimary =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: ResponsiveContent(
            child: Column(
              children: [
                TextField(
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: 'Cari teks alias atau nama produk...',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('Semua Gudang'),
                          selected: _warehouseFilterId == null,
                          onSelected: (_) =>
                              setState(() => _warehouseFilterId = null),
                        ),
                        for (final w in warehouses) ...[
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Text(w.code),
                            selected: _warehouseFilterId == w.id,
                            onSelected: (_) =>
                                setState(() => _warehouseFilterId = w.id),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: aliasesAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat kamus alias: $err',
              onRetry: () =>
                  ref.invalidate(warehouseAliasesProvider(_warehouseFilterId)),
            ),
            data: (items) {
              final filtered = items.where((a) {
                if (_query.isEmpty) return true;
                return a.rawAlias.toLowerCase().contains(_query) ||
                    a.normalizedAlias.contains(_query) ||
                    a.productName.toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.menu_book_outlined,
                  title: 'Belum Ada Alias Tercatat',
                  description:
                      'Alias per gudang tersimpan otomatis saat Bos mengoreksi pemetaan nota OCR, atau tambah manual di bawah.',
                );
              }

              return ResponsiveContent(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  children: [
                    ResponsiveGrid(
                      children: [
                        for (final a in filtered)
                          AppCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      StatusPill(
                                        label: a.warehouseName,
                                        tone: StatusTone.primary,
                                        compact: true,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '"${a.rawAlias}" → ${a.productName}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Normalisasi: ${a.normalizedAlias} (${a.productCode})',
                                        style: AppTypography.metadata(context),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isPrimary)
                                  IconButton(
                                    onPressed: () async {
                                      final ok = await ConfirmBottomSheet.show(
                                        context,
                                        title: 'Hapus Alias Gudang?',
                                        description:
                                            'Alias "${a.rawAlias}" untuk ${a.warehouseName} akan dihapus.',
                                        confirmLabel: 'Hapus',
                                        isDangerous: true,
                                      );
                                      if (!ok) return;
                                      await ref
                                          .read(ocrRepositoryProvider)
                                          .deleteAlias(a.id);
                                      ref.invalidate(
                                        warehouseAliasesProvider(null),
                                      );
                                      ref.invalidate(
                                        warehouseAliasesProvider(a.warehouseId),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.danger,
                                    ),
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
        ResponsiveContent(
          child: StickyBottomBar(
            primaryLabel:
                isPrimary ? 'Tambah Alias Gudang' : 'Mode Lihat (Terkunci)',
            primaryIcon: isPrimary ? Icons.add : Icons.lock_outline,
            onPressed: isPrimary ? _openAddAliasSheet : null,
          ),
        ),
      ],
    );
  }
}

class _AddAliasSheet extends ConsumerStatefulWidget {
  const _AddAliasSheet({this.initialWarehouseId});

  final int? initialWarehouseId;

  @override
  ConsumerState<_AddAliasSheet> createState() => _AddAliasSheetState();
}

class _AddAliasSheetState extends ConsumerState<_AddAliasSheet> {
  int? _warehouseId;
  int? _productId;
  final _aliasCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.initialWarehouseId;
    _aliasCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _aliasCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(ocrRepositoryProvider).upsertAlias(
            warehouseId: _warehouseId ?? 0,
            rawAlias: _aliasCtrl.text,
            productId: _productId ?? 0,
          );
      ref.invalidate(warehouseAliasesProvider(null));
      if (_warehouseId != null) {
        ref.invalidate(warehouseAliasesProvider(_warehouseId));
      }
      if (mounted) Navigator.of(context).pop();
    } on OcrValidationException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Gagal menyimpan alias: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final warehouses =
        (ref.watch(warehousesProvider).value ?? const <WarehouseEntity>[])
            .where((w) => w.isActive)
            .toList();
    final products =
        (ref.watch(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final normPreview = OcrMatchingService.normalize(_aliasCtrl.text);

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
              'Tambah Alias Produk per Gudang',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<int>(
              initialValue: _warehouseId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Gudang Pemasok'),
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
              onChanged: (v) => setState(() => _warehouseId = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _aliasCtrl,
              decoration: const InputDecoration(
                labelText: 'Teks Alias di Nota Gudang',
                hintText: 'Contoh: BSRG PDS 100G',
              ),
            ),
            if (normPreview.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Hasil Normalisasi (NFKC): "$normPreview"',
                style: AppTypography.metadata(context),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: _productId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Petakan ke Produk'),
              items: [
                for (final p in products)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(
                      '${p.code} — ${p.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _productId = v),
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
              label: 'Simpan Alias Gudang',
              isLoading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfigEvaluationTab extends ConsumerStatefulWidget {
  const _ConfigEvaluationTab();

  @override
  ConsumerState<_ConfigEvaluationTab> createState() =>
      _ConfigEvaluationTabState();
}

class _ConfigEvaluationTabState extends ConsumerState<_ConfigEvaluationTab> {
  int? _warehouseId = 2;
  final _textCtrl = TextEditingController(
    text: '''BSRG PDS 100G 3 Bal 3500
Makaroni Bantet Keju 100g 2 Bal 3200
Makaroni Bantet Kju 100 1 Bal 3200
KRP KCA ORI 4 Bal 2800''',
  );
  List<OcrAbcComparisonRow> _results = [];

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _runEvaluation() async {
    if (_warehouseId == null) return;
    final products =
        (ref.read(productsProvider).value ?? const <ProductEntity>[])
            .where((p) => p.isActive)
            .toList();
    // Frozen alias snapshot (read-only, never mutates product_aliases during evaluation).
    final frozenAliases = await ref
        .read(ocrRepositoryProvider)
        .getAliasMapForWarehouse(_warehouseId!);

    setState(() {
      _results = OcrMatchingService.evaluateConfigs(
        rawOcrText: _textCtrl.text,
        products: products,
        frozenAliases: frozenAliases,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final warehouses =
        (ref.watch(warehousesProvider).value ?? const <WarehouseEntity>[])
            .where((w) => w.isActive)
            .toList();
    final selectedWhId =
        warehouses.any((w) => w.id == _warehouseId) ? _warehouseId : null;

    int countGreen(OcrMatchCandidate Function(OcrAbcComparisonRow) pick) =>
        _results.where((r) => pick(r).band == OcrConfidenceBand.green).length;

    return ResponsiveContent(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Simulasi Evaluasi Konfigurasi A / B / C (Bab III 3.4.2)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Membandingkan A (Exact), B (Levenshtein tanpa alias), dan C (Kamus Alias Gudang Beku + Levenshtein) tanpa mengubah isi kamus alias.',
                  style: AppTypography.metadata(context),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<int>(
                  initialValue: selectedWhId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Gudang (Kamus Alias Beku)',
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
                  onChanged: (v) => setState(() => _warehouseId = v),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _textCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Teks Nota Uji (1 baris per item)',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Jalankan Simulasi A / B / C',
                  icon: Icons.science_outlined,
                  onPressed: selectedWhId == null ? null : _runEvaluation,
                ),
              ],
            ),
          ),
          if (_results.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ConfigScoreChip(
                    label: 'Config A (Exact)',
                    greenCount: countGreen((r) => r.configA),
                    total: _results.length,
                  ),
                  _ConfigScoreChip(
                    label: 'Config B (Lev)',
                    greenCount: countGreen((r) => r.configB),
                    total: _results.length,
                  ),
                  _ConfigScoreChip(
                    label: 'Config C (Alias+Lev)',
                    greenCount: countGreen((r) => r.configC),
                    total: _results.length,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Salin Laporan A/B/C',
              icon: Icons.copy,
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: _formatAbcReport(_results)),
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Laporan evaluasi A/B/C berhasil disalin ke clipboard.',
                      ),
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: AppSpacing.md),
            for (final row in _results) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.rawLine,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Normalisasi: "${row.normalizedName}"',
                      style: AppTypography.metadata(context),
                    ),
                    const Divider(height: 16),
                    _EvalResultLine(label: 'A (Exact)', c: row.configA),
                    const SizedBox(height: 6),
                    _EvalResultLine(label: 'B (Levenshtein)', c: row.configB),
                    const SizedBox(height: 6),
                    _EvalResultLine(
                      label: 'C (Alias + Lev)',
                      c: row.configC,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        ],
      ),
    );
  }
}

class _ConfigScoreChip extends StatelessWidget {
  const _ConfigScoreChip({
    required this.label,
    required this.greenCount,
    required this.total,
  });

  final String label;
  final int greenCount;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: AppTypography.metadata(context)),
        const SizedBox(height: 4),
        StatusPill(
          label: '$greenCount/$total Hijau',
          tone: greenCount == total ? StatusTone.success : StatusTone.primary,
          compact: true,
        ),
      ],
    );
  }
}

class _EvalResultLine extends StatelessWidget {
  const _EvalResultLine({required this.label, required this.c});

  final String label;
  final OcrMatchCandidate c;

  @override
  Widget build(BuildContext context) {
    final tone = switch (c.band) {
      OcrConfidenceBand.green => StatusTone.success,
      OcrConfidenceBand.yellow => StatusTone.warning,
      OcrConfidenceBand.red => StatusTone.danger,
    };

    return Row(
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: Text(
            c.productName ?? 'Tidak Cocok',
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metadata(context),
          ),
        ),
        const SizedBox(width: 6),
        StatusPill(
          label: '${c.score.toStringAsFixed(2)}%${c.matchedByAlias ? " (Alias)" : ""}',
          tone: tone,
          compact: true,
        ),
      ],
    );
  }
}

String _formatAbcReport(List<OcrAbcComparisonRow> results) {
  int countBand(
    OcrMatchCandidate Function(OcrAbcComparisonRow) pick,
    OcrConfidenceBand band,
  ) => results.where((r) => pick(r).band == band).length;

  String formatCand(OcrMatchCandidate c) {
    final bandLabel = switch (c.band) {
      OcrConfidenceBand.green => 'Hijau',
      OcrConfidenceBand.yellow => 'Kuning',
      OcrConfidenceBand.red => 'Merah',
    };
    final aliasNote = c.matchedByAlias ? ', Alias' : '';
    return '${c.productName ?? "Tidak Cocok"} [${c.score.toStringAsFixed(2)}% | $bandLabel$aliasNote]';
  }

  final buf = StringBuffer()
    ..writeln('=== LAPORAN EVALUASI KONFIGURASI A / B / C ===')
    ..writeln('Total Baris Uji: ${results.length}')
    ..writeln(
      'Config A (Exact)     : ${countBand((r) => r.configA, OcrConfidenceBand.green)}/${results.length} Hijau',
    )
    ..writeln(
      'Config B (Levenshtein): ${countBand((r) => r.configB, OcrConfidenceBand.green)}/${results.length} Hijau',
    )
    ..writeln(
      'Config C (Alias+Lev) : ${countBand((r) => r.configC, OcrConfidenceBand.green)}/${results.length} Hijau',
    )
    ..writeln();

  for (var i = 0; i < results.length; i++) {
    final row = results[i];
    buf
      ..writeln('${i + 1}. Teks: ${row.rawLine}')
      ..writeln('   Normalisasi: "${row.normalizedName}"')
      ..writeln('   A (Exact)     : ${formatCand(row.configA)}')
      ..writeln('   B (Lev)       : ${formatCand(row.configB)}')
      ..writeln('   C (Alias+Lev) : ${formatCand(row.configC)}');
  }
  return buf.toString().trimRight();
}
