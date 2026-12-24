import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/order.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    final textTheme = Theme.of(context).textTheme;

    if (orders.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đơn hàng của bạn')),
        body: EmptyStateView(
          icon: Icons.delivery_dining_outlined,
          title: 'Chưa có đơn hàng nào',
          subtitle:
              'Khi đặt món, bạn sẽ theo dõi minh bạch trạng thái ghép đơn, độ nóng món ăn và báo cáo sự cố 1 chạm tại đây.',
          actionLabel: 'Đặt món ngay',
          onAction: () => context.go('/home'),
        ),
      );
    }

    final active = orders.where((o) => o.status.isActive).toList();
    final history = orders.where((o) => !o.status.isActive).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Đơn hàng của bạn')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          if (active.isNotEmpty) ...[
            Text(
              'Đang giao (${active.length})',
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...active.map((o) => _OrderCard(order: o)),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (history.isNotEmpty) ...[
            Text(
              'Lịch sử đơn (${history.length})',
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...history.map((o) => _OrderCard(order: o)),
          ],
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final FoodOrder order;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isActive = order.status.isActive;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => context.push('/order/${order.id}'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.restaurantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? cs.primaryContainer
                            : cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        order.status.labelVi,
                        style: textTheme.labelSmall?.copyWith(
                          color: isActive
                              ? cs.onPrimaryContainer
                              : cs.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Mã #${order.id} · ${order.deliveryMode.labelVi} · ${formatEta(order.etaMinutes)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  order.batching.summaryVi,
                  style: textTheme.bodySmall?.copyWith(
                    color: order.batching.extraStopsCount == 0
                        ? cs.primary
                        : cs.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Divider(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${order.items.fold<int>(0, (s, i) => s + i.quantity)} món'
                      '${order.discountVnd > 0 ? ' · Đã giảm ${formatVnd(order.discountVnd)}' : ''}',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    VndPriceText(
                      order.grandTotalVnd,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

