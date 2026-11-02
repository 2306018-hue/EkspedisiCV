import 'package:flutter/material.dart';

import '../../../../core/design_system/design_system.dart';

enum MasterStatusFilter { all, active, inactive }

/// Reusable search + Semua|Aktif|Nonaktif filter strip + Mode Lihat notice
/// shared across all 4 Master Data screens.
class MasterSearchFilterBar extends StatelessWidget {
  const MasterSearchFilterBar({
    super.key,
    required this.hintText,
    required this.onQueryChanged,
    required this.statusFilter,
    required this.onStatusChanged,
    required this.isPrimaryWriter,
  });

  final String hintText;
  final ValueChanged<String> onQueryChanged;
  final MasterStatusFilter statusFilter;
  final ValueChanged<MasterStatusFilter> onStatusChanged;
  final bool isPrimaryWriter;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surface,
      child: ResponsiveContent(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isPrimaryWriter) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(
                      AppSpacing.controlRadius,
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Mode Lihat aktif: perubahan Data Master dikunci ke HP Utama.',
                          style: TextStyle(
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
              TextField(
                onChanged: (v) => onQueryChanged(v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: hintText,
                  prefixIcon: const Icon(Icons.search, size: 20),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'Semua',
                      selected: statusFilter == MasterStatusFilter.all,
                      onTap: () => onStatusChanged(MasterStatusFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Aktif',
                      selected: statusFilter == MasterStatusFilter.active,
                      onTap: () => onStatusChanged(MasterStatusFilter.active),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Nonaktif',
                      selected: statusFilter == MasterStatusFilter.inactive,
                      onTap: () => onStatusChanged(MasterStatusFilter.inactive),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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

bool matchesMasterStatusFilter(bool isActive, MasterStatusFilter filter) {
  return switch (filter) {
    MasterStatusFilter.all => true,
    MasterStatusFilter.active => isActive,
    MasterStatusFilter.inactive => !isActive,
  };
}
