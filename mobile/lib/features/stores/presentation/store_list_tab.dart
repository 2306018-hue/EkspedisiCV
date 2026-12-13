import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../shell/app_session_provider.dart';
import '../domain/store_entities.dart';
import 'store_form_sheet.dart';
import 'store_providers.dart';

enum _StoreFilter { all, hasDebt, hasDeposit }

class StoreListTab extends ConsumerStatefulWidget {
  const StoreListTab({super.key});

  @override
  ConsumerState<StoreListTab> createState() => _StoreListTabState();
}

class _StoreListTabState extends ConsumerState<StoreListTab> {
  String _query = '';
  _StoreFilter _filter = _StoreFilter.all;

  @override
  Widget build(BuildContext context) {
    final storesAsync = ref.watch(storesProvider);
    final isPrimaryWriter =
        ref.watch(appSessionProvider).value?.isPrimaryWriter ?? true;
    final anyHasDeposit = storesAsync.value?.any((s) => s.hasDeposit) ?? false;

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
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama toko, pemilik, atau kode...',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: isPrimaryWriter
                          ? () => StoreFormSheet.show(context)
                          : null,
                      icon: Icon(
                        isPrimaryWriter ? Icons.add : Icons.lock_outline,
                        size: 18,
                      ),
                      label: const Text(
                        'Toko',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.border,
                        disabledForegroundColor: AppColors.textSecondary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.controlRadius,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'Semua',
                        selected: _filter == _StoreFilter.all,
                        onTap: () => setState(() => _filter = _StoreFilter.all),
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Ada Hutang',
                        selected: _filter == _StoreFilter.hasDebt,
                        onTap: () =>
                            setState(() => _filter = _StoreFilter.hasDebt),
                      ),
                      if (anyHasDeposit) ...[
                        const SizedBox(width: 8),
                        _FilterChip(
                          label: 'Ada Deposit',
                          selected: _filter == _StoreFilter.hasDeposit,
                          onTap: () =>
                              setState(() => _filter = _StoreFilter.hasDeposit),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: storesAsync.when(
            loading: () => const AppLoadingView(),
            error: (err, _) => AppErrorView(
              message: 'Gagal memuat daftar toko: $err',
              onRetry: () => ref.invalidate(storesProvider),
            ),
            data: (stores) {
              final filtered = stores.where((s) {
                if (_filter == _StoreFilter.hasDebt && !s.hasDebt) return false;
                if (_filter == _StoreFilter.hasDeposit && !s.hasDeposit) {
                  return false;
                }
                if (_query.isEmpty) return true;
                return s.name.toLowerCase().contains(_query) ||
                    s.code.toLowerCase().contains(_query) ||
                    (s.ownerName ?? '').toLowerCase().contains(_query);
              }).toList();

              if (filtered.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.storefront_outlined,
                  title: 'Toko Tidak Ditemukan',
                  description:
                      'Ubah kata kunci pencarian/filter atau tambah toko baru.',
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
                      for (final store in filtered)
                        _StoreCard(
                          store: store,
                          onTap: () => context.push('/stores/${store.id}'),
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
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({required this.store, required this.onTap});

  final StoreEntity store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: StatusPill(
                  label: store.code,
                  tone: StatusTone.primary,
                  compact: true,
                ),
              ),
              const SizedBox(width: 8),
              if (!store.isActive)
                const StatusPill(
                  label: 'Nonaktif',
                  tone: StatusTone.neutral,
                  compact: true,
                )
              else
                const Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            store.name,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (store.ownerName != null && store.ownerName!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Pemilik: ${store.ownerName}',
              style: AppTypography.metadata(context),
            ),
          ],
          if (store.address != null && store.address!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              store.address!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.metadata(context),
            ),
          ],
          if (store.hasDebt || store.hasDeposit) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (store.hasDebt)
                  StatusPill(
                    label: 'Hutang: ${formatRupiah(store.outstandingDebt)}',
                    tone: StatusTone.danger,
                    compact: true,
                  ),
                if (store.hasDeposit)
                  StatusPill(
                    label: 'Deposit: ${formatRupiah(store.depositBalance)}',
                    tone: StatusTone.success,
                    compact: true,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.primaryContainer,
      backgroundColor: AppColors.canvas,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }
}
