import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/router/app_router.dart';
import 'master_providers.dart';

class MasterHubScreen extends ConsumerWidget {
  const MasterHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warehouses = ref.watch(warehousesProvider).value ?? const [];
    final products = ref.watch(productsProvider).value ?? const [];
    final bsCategories = ref.watch(bsCategoriesProvider).value ?? const [];
    final vehicles = ref.watch(vehiclesProvider).value ?? const [];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: const Text(
          'Data Master',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: ResponsiveContent(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            ResponsiveGrid(
              children: [
                _MasterTileCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Produk Snack',
                  subtitle: 'Rasio Bal/Pak, harga jual & modal per Pak',
                  countLabel: '${products.length} produk',
                  onTap: () => context.push(AppRoutes.masterProducts),
                ),
                _MasterTileCard(
                  icon: Icons.assignment_return_outlined,
                  title: 'Kategori BS',
                  subtitle: 'Jenis barang rusak & nilai potongan per satuan',
                  countLabel: '${bsCategories.length} kategori',
                  onTap: () => context.push(AppRoutes.masterBsCategories),
                ),
                _MasterTileCard(
                  icon: Icons.local_shipping_outlined,
                  title: 'Armada Mobil',
                  subtitle: 'Daftar mobil konvoi & validasi plat unik',
                  countLabel: '${vehicles.length} mobil',
                  onTap: () => context.push(AppRoutes.masterVehicles),
                ),
                _MasterTileCard(
                  icon: Icons.warehouse_outlined,
                  title: 'Gudang Pemasok',
                  subtitle: 'Daftar pabrik/gudang asal barang & BS',
                  countLabel: '${warehouses.length} gudang',
                  onTap: () => context.push(AppRoutes.masterWarehouses),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MasterTileCard extends StatelessWidget {
  const _MasterTileCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.countLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String countLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.metadata(context)),
                const SizedBox(height: 8),
                StatusPill(
                  label: countLabel,
                  tone: StatusTone.primary,
                  compact: true,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}
