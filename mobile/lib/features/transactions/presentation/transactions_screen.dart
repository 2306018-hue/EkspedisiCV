import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/pdf/pdf_export_hub_sheet.dart';
import '../../finance/presentation/bank_transfer_tab.dart';
import '../../pos/data/local_pos_repository.dart';
import '../../pos/domain/pos_entities.dart';
import '../../pos/presentation/pos_providers.dart';
import '../../pos/presentation/pos_receivable_sheet.dart';
import '../../shell/app_session_provider.dart';
import '../../stores/presentation/store_list_tab.dart';
import '../../trips/presentation/trip_providers.dart';

class _InvoiceFilterNotifier extends Notifier<String> {
  @override
  String build() => 'Semua';
  void select(String value) => state = value;
}

final _invoiceFilterProvider = NotifierProvider<_InvoiceFilterNotifier, String>(
  _InvoiceFilterNotifier.new,
);

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBos = ref.watch(appSessionProvider).value?.isBos ?? false;
    final selectedInvoiceFilter = ref.watch(_invoiceFilterProvider);

    final tabs = <Tab>[
      const Tab(text: 'Riwayat Nota'),
      const Tab(text: 'Daftar Toko'),
      const Tab(text: 'Tagihan'),
      if (isBos) const Tab(text: 'Transfer'),
    ];

    final views = <Widget>[
      _InvoiceHistoryTab(
        selectedFilter: selectedInvoiceFilter,
        onSelectFilter: (v) =>
            ref.read(_invoiceFilterProvider.notifier).select(v),
      ),
      const StoreListTab(),
      const _ReceivablesQueueTab(),
      if (isBos) const BankTransferTab(),
    ];

    return DefaultTabController(
      key: ValueKey('tx_tabs_${isBos ? 'bos' : 'kru'}'),
      length: tabs.length,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.surface,
            child: ResponsiveContent(
              child: TabBar(
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primary,
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
                tabs: [
                  for (final t in tabs)
                    Tab(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(t.text ?? ''),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ResponsiveContent(
              child: TabBarView(children: views),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceHistoryTab extends ConsumerStatefulWidget {
  const _InvoiceHistoryTab({
    required this.selectedFilter,
    required this.onSelectFilter,
  });

  final String selectedFilter;
  final ValueChanged<String> onSelectFilter;

  @override
  ConsumerState<_InvoiceHistoryTab> createState() => _InvoiceHistoryTabState();
}

class _InvoiceHistoryTabState extends ConsumerState<_InvoiceHistoryTab> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final invoicesAsync = ref.watch(tripInvoicesProvider);

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama toko atau nomor nota...',
                    prefixIcon: Icon(Icons.search, size: 20),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              OutlinedButton.icon(
                onPressed: () => PdfExportHubSheet.show(context),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _HorizontalFilterStrip(
          filters: const ['Semua', 'Lunas', 'Belum Lunas', 'Direvisi'],
          selected: widget.selectedFilter,
          onSelect: widget.onSelectFilter,
        ),
        const Divider(height: 1),
        Expanded(
          child: invoicesAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat riwayat nota: $err',
              onRetry: () => ref.invalidate(tripInvoicesProvider),
            ),
            data: (items) {
              final filtered = items.where((inv) {
                final matchesFilter = switch (widget.selectedFilter) {
                  'Lunas' => inv.paymentStatus == 'paid',
                  'Belum Lunas' => inv.paymentStatus != 'paid',
                  'Direvisi' => inv.isRevised,
                  _ => true,
                };
                if (!matchesFilter) return false;
                if (_query.isEmpty) return true;
                return inv.storeName.toLowerCase().contains(_query) ||
                    inv.invoiceNo.toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum Ada Nota Penjualan',
                  description:
                      'Nota dari layanan toko (tombol Scan) akan tercatat otomatis di sini.',
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  84,
                ),
                children: [
                  ResponsiveGrid(
                    children: [
                      for (final inv in filtered)
                        AppCard(
                          onTap: () => context.push('/pos/receipt/${inv.id}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusPill(
                                    label: inv.invoiceNo,
                                    tone: StatusTone.primary,
                                    compact: true,
                                  ),
                                  if (inv.isRevised)
                                    const StatusPill(
                                      label: 'Direvisi',
                                      tone: StatusTone.warning,
                                      compact: true,
                                    ),
                                  StatusPill(
                                    label: inv.paymentMethod == 'bank_transfer'
                                        ? 'Transfer'
                                        : inv.paymentStatus == 'paid'
                                            ? 'Lunas'
                                            : inv.paymentStatus == 'partial'
                                                ? 'Sebagian'
                                                : 'Piutang',
                                    tone: inv.paymentStatus == 'paid'
                                        ? StatusTone.success
                                        : StatusTone.warning,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                inv.storeName,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _formatInvoiceSubtitle(inv),
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.metadata(context)
                                          .copyWith(
                                            fontFeatures: AppTypography.tabular,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  MoneyText(
                                    amount: inv.netPayable,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
  String _formatInvoiceSubtitle(TripInvoiceListItem inv) {
    final timeStr = inv.createdAt.length >= 16
        ? inv.createdAt.substring(11, 16)
        : '';
    final methodLabel = switch (inv.paymentMethod) {
      'cash' => 'Tunai',
      'bank_transfer' => 'Transfer',
      _ => 'Piutang',
    };
    final printLabel = inv.printedAt != null ? 'Sudah Dicetak' : 'Belum Dicetak';
    return timeStr.isNotEmpty
        ? '$timeStr • $methodLabel • $printLabel'
        : '$methodLabel • $printLabel';
  }
}

class _ReceivablesQueueTab extends ConsumerWidget {
  const _ReceivablesQueueTab();

  Future<void> _openPayReceivable(
    BuildContext context,
    WidgetRef ref,
    TripReceivableItem item,
    int tripId,
  ) async {
    final condition = await ref
        .read(posRepositoryProvider)
        .getStoreConditionById(item.storeId);
    if (condition == null || !context.mounted) return;

    final ok = await PosReceivableSheet.show(
      context,
      tripId: tripId,
      store: condition,
      entryMethod: 'manual_code',
      manualCodeReason: 'Dari Daftar Tagihan',
      startedAt: DateTime.now().toIso8601String(),
      initialInvoiceId: item.invoiceId,
    );
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pembayaran piutang berhasil dicatat.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receivablesAsync = ref.watch(allReceivablesProvider);
    final shellState = ref.watch(appSessionProvider).value;
    final trip = ref.watch(currentTripProvider).value;
    final isPrimary = shellState?.isPrimaryWriter ?? false;
    final isBos = shellState?.isBos ?? false;
    final canPay = isPrimary && ((trip != null && trip.isActive) || isBos);

    return receivablesAsync.when(
      loading: () => const AppLoadingView(),
      error: (err, _) => AppErrorView(
        message: 'Gagal memuat antrean tagihan: $err',
        onRetry: () => ref.invalidate(allReceivablesProvider),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const EmptyStateView(
            icon: Icons.check_circle_outline,
            title: 'Tidak Ada Tagihan Toko',
            description:
                'Semua tagihan toko sudah lunas. Nota kredit atau bayar sebagian akan muncul otomatis di sini.',
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            84,
          ),
          children: [
            ResponsiveGrid(
              children: [
                for (final item in items)
                  AppCard(
                    onTap: () =>
                        context.push('/pos/receipt/${item.invoiceId}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusPill(
                              label: item.invoiceNo,
                              tone: StatusTone.primary,
                              compact: true,
                            ),
                            StatusPill(
                              label: item.isOverdue
                                  ? 'Lewat ${item.daysUntilDue.abs()} Hari'
                                  : item.daysUntilDue == 0
                                      ? 'Jatuh Tempo Hari Ini'
                                      : item.isDueSoon
                                          ? 'Mendekati Tempo (${item.daysUntilDue}h)'
                                          : 'Tempo: ${item.dueDate ?? "-"}',
                              tone: item.isOverdue
                                  ? StatusTone.danger
                                  : item.isDueSoon
                                      ? StatusTone.warning
                                      : StatusTone.neutral,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          item.storeName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (item.dueDate != null)
                          Text(
                            'Jatuh tempo: ${item.dueDate}',
                            style: AppTypography.metadata(context),
                          ),
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Sisa Tagihan',
                                    style: AppTypography.metadata(context),
                                  ),
                                  MoneyText(
                                    amount: item.remainingDebt,
                                    color: AppColors.danger,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: canPay
                                  ? () => _openPayReceivable(
                                        context,
                                        ref,
                                        item,
                                        (trip != null && trip.isActive)
                                            ? trip.id
                                            : 0,
                                      )
                                  : null,
                              icon: const Icon(Icons.payments_outlined, size: 18),
                              label: const Text('Bayar'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HorizontalFilterStrip extends StatelessWidget {
  const _HorizontalFilterStrip({
    required this.filters,
    required this.selected,
    required this.onSelect,
  });

  final List<String> filters;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < filters.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              ChoiceChip(
                label: Text(filters[i]),
                selected: filters[i] == selected,
                onSelected: (_) => onSelect(filters[i]),
                selectedColor: AppColors.primaryContainer,
                backgroundColor: AppColors.canvas,
                side: BorderSide(
                  color: filters[i] == selected
                      ? AppColors.primary
                      : AppColors.border,
                ),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: filters[i] == selected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
