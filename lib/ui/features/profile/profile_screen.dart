import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/restaurant.dart';
import '../../../domain/models/voucher.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/address_picker_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vouchers = ref.watch(voucherWalletProvider);
    final themeMode = ref.watch(themeModeProvider);
    final filter = ref.watch(homeFilterProvider);
    final user = ref.watch(authProvider).user;
    final stats = ref.watch(userSpendingStatsProvider);
    final address = ref.watch(deliveryAddressProvider).selected;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final activeVouchers = vouchers.where((v) => !v.isUsed).toList();
    final usedVouchers = vouchers.where((v) => v.isUsed).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tài khoản & Ví mã'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Đăng xuất tài khoản?'),
                  content: const Text(
                    'Toàn bộ đơn hàng, địa chỉ và ví mã của bạn đã được đồng bộ an toàn lên Supabase.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Ở lại'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Đăng xuất'),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                await ref.read(authProvider.notifier).logout();
              }
            },
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Đăng xuất'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: cs.primaryContainer,
                child: Text(
                  user?.initials ?? 'BN',
                  style: textTheme.titleMedium?.copyWith(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: Text(
                user?.fullName ?? 'Người dùng BếpNhanh',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                user != null
                    ? '${user.email} · ${user.phone}'
                    : '${stats.totalOrders} đơn đã đặt · ${activeVouchers.length} mã khả dụng',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Supabase Spending & Savings Summary Card.
          Card(
            color: cs.primaryContainer.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: _StatItem(
                      label: 'Đơn đã đặt',
                      value: '${stats.totalOrders}',
                    ),
                  ),
                  Expanded(
                    child: _StatItem(
                      label: 'Tổng chi tiêu',
                      value: formatVnd(stats.totalSpentVnd),
                    ),
                  ),
                  Expanded(
                    child: _StatItem(
                      label: 'Đã tiết kiệm',
                      value: formatVnd(stats.totalSavedVnd),
                      highlight: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Card(
            child: ListTile(
              leading: Icon(Icons.location_on_rounded, color: cs.primary),
              title: Text(
                'Địa chỉ nhận hàng · ${address.label}',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(address.fullAddress),
              trailing: TextButton(
                onPressed: () => showAddressPickerSheet(context),
                child: const Text('Đổi'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Theme Mode Switcher.
          Text(
            'Giao diện hiển thị',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_outlined),
                label: Text('Hệ thống'),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_outlined),
                label: Text('Sáng'),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_outlined),
                label: Text('Tối'),
              ),
            ],
            selected: {themeMode},
            onSelectionChanged: (selection) => ref
                .read(themeModeProvider.notifier)
                .setThemeMode(selection.first),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Saved Default Dietary Preferences.
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bộ lọc dinh dưỡng mặc định',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await ref
                      .read(homeFilterProvider.notifier)
                      .saveCurrentTagsAsDefault();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã lưu bộ lọc dinh dưỡng mặc định!'),
                      ),
                    );
                  }
                },
                child: const Text('Lưu mặc định'),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: DietaryTag.values.map((tag) {
              return FilterChip(
                label: Text(tag.labelVi),
                selected: filter.selectedTags.contains(tag),
                onSelected: (_) =>
                    ref.read(homeFilterProvider.notifier).toggleTag(tag),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Voucher Wallet (includes Instant Compensation Vouchers!).
          Text(
            'Ví mã giảm giá (${activeVouchers.length} khả dụng)',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'BếpNhanh tự động cộng dồn & chọn tổ hợp giảm sâu nhất khi đặt món.',
            style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          ...activeVouchers.map((v) => _VoucherCard(voucher: v)),
          if (usedVouchers.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Đã sử dụng (${usedVouchers.length})',
              style: textTheme.titleSmall?.copyWith(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...usedVouchers.map((v) => _VoucherCard(voucher: v)),
          ],
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: highlight ? cs.primary : cs.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({required this.voucher});

  final Voucher voucher;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Opacity(
        opacity: voucher.isUsed ? 0.55 : 1.0,
        child: Card(
          color: voucher.isCompensation
              ? cs.secondaryContainer.withValues(alpha: 0.45)
              : cs.surfaceContainerLowest,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: voucher.isCompensation
                            ? cs.secondary
                            : cs.primary,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        voucher.code,
                        style: textTheme.labelSmall?.copyWith(
                          color: voucher.isCompensation
                              ? cs.onSecondary
                              : cs.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        voucher.stackable ? 'Cộng dồn được' : 'Độc quyền',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '· ${voucher.category.labelVi}',
                      style: textTheme.labelSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  voucher.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${voucher.description} (Đơn tối thiểu ${formatVnd(voucher.minOrderVnd)})',
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

