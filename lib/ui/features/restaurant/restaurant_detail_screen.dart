import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/cart.dart';
import '../../../domain/models/restaurant.dart';
import '../../../domain/services/price_calculator.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';

class RestaurantDetailScreen extends ConsumerWidget {
  const RestaurantDetailScreen({
    super.key,
    required this.restaurantId,
  });

  final String restaurantId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurants = ref.watch(restaurantsProvider);
    final restaurant =
        restaurants.where((r) => r.id == restaurantId).firstOrNull;
    if (restaurant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết quán')),
        body: EmptyStateView(
          icon: Icons.storefront_outlined,
          title: 'Không tìm thấy quán',
          subtitle: 'Quán này không còn trong danh sách.',
          actionLabel: 'Quay lại',
          onAction: () => context.pop(),
        ),
      );
    }

    final filter = ref.watch(homeFilterProvider);
    final cart = ref.watch(cartProvider);
    final pricing = ref.watch(cartPricingProvider);
    final address = ref.watch(deliveryAddressProvider).selected;
    final routeEngine = ref.watch(deliveryRouteEngineProvider);
    final priceCalc = ref.watch(priceCalculatorProvider);
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final liveDistanceKm = routeEngine.distanceKmTo(
      restaurantId: restaurant.id,
      address: address,
      fallbackKm: restaurant.distanceKm,
    );
    final ctx = PricingContext(
      distanceKm: liveDistanceKm,
      isRaining: filter.isRaining,
      isPeakHour: filter.isPeakHour,
    );
    final standardShip = priceCalc.calculateStandardShippingVnd(ctx.distanceKm);
    final surcharge = priceCalc.calculateSurcharge(
      mode: DeliveryMode.standard,
      context: ctx,
    );

    final sameRestaurantCart = cart.restaurantId == restaurant.id && !cart.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(restaurant.name),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    'Đặt cho:',
                    style: textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ...cart.members.map((member) {
                    final selected = cart.activeMember == member;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(member),
                        selected: selected,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => ref
                            .read(cartProvider.notifier)
                            .setActiveMember(member),
                      ),
                    );
                  }),
                  ActionChip(
                    avatar: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                    label: const Text('Thêm bạn'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showAddMemberDialog(context, ref),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FoodArtBanner(
                    accentColorValue: restaurant.accentColorValue,
                    emoji: restaurant.emoji,
                    category: restaurant.category,
                    height: 132,
                    badgeText: restaurant.supportsPickup
                        ? 'Hỗ trợ tự đến lấy (0đ ship)'
                        : 'Chỉ giao tận nơi',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Icon(Icons.star_rounded, size: 18, color: cs.secondary),
                      const SizedBox(width: 4),
                      Text(
                        '${restaurant.rating} (${restaurant.reviewCount}+)',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        formatEta(restaurant.baseEtaMinutes),
                        style: textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          restaurant.district,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Upfront Transparent Fee Box.
                  Card(
                    color: cs.primaryContainer.withValues(alpha: 0.45),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                size: 18,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Công khai phí giao trước khi chọn món',
                                  style: textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '• Phí giao chuẩn (${formatDistanceKm(liveDistanceKm)} tới ${address.label}): ${formatVnd(standardShip)}\n'
                            '• Phí nền tảng & đóng gói: 0đ (không cộng phí ẩn)\n'
                            '• Giao ưu tiên 0 ghép đơn: +${formatVnd(PriceCalculator.priorityUpgradeVnd)}'
                            '${restaurant.supportsPickup ? ' · Tự lấy: 0đ' : ''}',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurface,
                              height: 1.45,
                            ),
                          ),
                          if (surcharge.reason != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              '• Phụ phí hiện tại: ${surcharge.reason}',
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Thực đơn (${restaurant.menu.length} món)',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              108,
            ),
            sliver: SliverList.separated(
              itemCount: restaurant.menu.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final dish = restaurant.menu[index];
                final qtyForActiveMember = cart.items
                    .where(
                      (i) =>
                          i.menuItemId == dish.id &&
                          i.memberName == cart.activeMember,
                    )
                    .fold<int>(0, (sum, i) => sum + i.quantity);

                return _DishTile(
                  dish: dish,
                  activeMember: cart.activeMember,
                  quantityForActiveMember: qtyForActiveMember,
                  onAdd: () => _handleAddDish(context, ref, restaurant, dish),
                  onDecrement: qtyForActiveMember > 0
                      ? () => ref
                          .read(cartProvider.notifier)
                          .updateQuantity('${dish.id}::${cart.activeMember}', -1)
                      : null,
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: sameRestaurantCart && pricing != null
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: FilledButton(
                  onPressed: () => context.go('/cart'),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Giỏ nhóm (${cart.totalQuantity} món)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (pricing.breakdown.totalDiscountVnd > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius:
                                BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            '-${formatVnd(pricing.breakdown.totalDiscountVnd)}',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.onPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      VndPriceText(
                        pricing.breakdown.grandTotalVnd,
                        style: textTheme.titleSmall?.copyWith(
                          color: cs.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _handleAddDish(
    BuildContext context,
    WidgetRef ref,
    Restaurant restaurant,
    MenuItem dish,
  ) async {
    final added = ref.read(cartProvider.notifier).addItem(restaurant, dish);
    if (added) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đổi quán trong giỏ hàng?'),
        content: const Text(
          'Giỏ hiện đang có món của quán khác. Bạn muốn tạo giỏ mới từ quán này không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Giữ giỏ cũ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Tạo giỏ mới'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      ref.read(cartProvider.notifier).switchRestaurantAndAdd(restaurant, dish);
    }
  }

  Future<void> _showAddMemberDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm người đặt chung'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Tên thành viên',
            hintText: 'Ví dụ: An, Hùng, Trang...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      ref.read(cartProvider.notifier).addCustomMember(name);
    }
  }
}

class _DishTile extends StatelessWidget {
  const _DishTile({
    required this.dish,
    required this.activeMember,
    required this.quantityForActiveMember,
    required this.onAdd,
    required this.onDecrement,
  });

  final MenuItem dish;
  final String activeMember;
  final int quantityForActiveMember;
  final VoidCallback onAdd;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(dish.emoji, style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dish.name,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (dish.isSignature)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.secondaryContainer,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'Bán chạy',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dish.description,
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${dish.calories} kcal · ~${dish.prepMinutes}p',
                        style: textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      ...dish.dietaryTags.take(2).map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                tag.labelVi,
                                style: textTheme.labelSmall?.copyWith(
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: VndPriceText(
                          dish.priceVnd,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (quantityForActiveMember == 0)
                        Flexible(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: onAdd,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              'Thêm ($activeMember)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.outlined(
                              tooltip: 'Giảm số lượng',
                              onPressed: onDecrement,
                              icon: const Icon(Icons.remove_rounded),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '$quantityForActiveMember',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton.filled(
                              tooltip: 'Tăng số lượng',
                              onPressed: onAdd,
                              icon: const Icon(Icons.add_rounded),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

