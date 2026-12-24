import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/restaurant.dart';
import '../../../domain/services/price_calculator.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/address_picker_sheet.dart';
import '../../core/widgets/food_widgets.dart';
import '../group/group_room_sheet.dart';
import 'restaurant_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(homeFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(homeFilterProvider);
    final restaurants = ref.watch(filteredRestaurantsProvider);
    final address = ref.watch(deliveryAddressProvider).selected;
    final cart = ref.watch(cartProvider);
    final routeEngine = ref.watch(deliveryRouteEngineProvider);
    final priceCalc = ref.watch(priceCalculatorProvider);
    final activeOrders =
        ref.watch(ordersProvider).where((o) => o.status.isActive).toList();
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => showAddressPickerSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(AppRadius.md),
                              ),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Giao tới · ${address.label}',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: cs.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    address.fullAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHigh,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Đổi',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: cs.primary,
                                    ),
                                  ),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: cs.primary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Clean Food-First Search Bar (no ad carousels or super-app clutter).
                    TextField(
                      controller: _searchController,
                      onChanged: (v) =>
                          ref.read(homeFilterProvider.notifier).setQuery(v),
                      decoration: InputDecoration(
                        hintText: 'Tìm phở, cơm tấm, eat clean, trà sữa...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: filter.query.isNotEmpty
                            ? IconButton(
                                tooltip: 'Xóa tìm kiếm',
                                onPressed: () {
                                  _searchController.clear();
                                  ref
                                      .read(homeFilterProvider.notifier)
                                      .setQuery('');
                                },
                                icon: const Icon(Icons.close_rounded),
                              )
                            : null,
                        filled: true,
                        fillColor: cs.surfaceContainerLowest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(color: cs.outlineVariant),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(color: cs.outlineVariant),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.md,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // 1-Tap Dietary & Budget Quick Filters right on Home.
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: DietaryTag.values.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final tag = DietaryTag.values[index];
                          final selected = filter.selectedTags.contains(tag);
                          return FilterChip(
                            label: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                tag.labelVi,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                              ),
                            ),
                            selected: selected,
                            onSelected: (_) => ref
                                .read(homeFilterProvider.notifier)
                                .toggleTag(tag),
                            showCheckmark: true,
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // Live Transparent Surge Simulator strip.
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Icon(
                            Icons.visibility_outlined,
                            size: 18,
                            color: cs.primary,
                          ),
                          Text(
                            'Minh bạch phụ phí:',
                            style: textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          FilterChip(
                            avatar: const Icon(Icons.water_drop_outlined, size: 16),
                            label: const Text('Trời mưa (+6k)'),
                            selected: filter.isRaining,
                            onSelected: (_) => ref
                                .read(homeFilterProvider.notifier)
                                .toggleRain(),
                          ),
                          FilterChip(
                            avatar: const Icon(Icons.schedule_outlined, size: 16),
                            label: const Text('Cao điểm (+5k)'),
                            selected: filter.isPeakHour,
                            onSelected: (_) => ref
                                .read(homeFilterProvider.notifier)
                                .togglePeakHour(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    // Group Order Room Entry Card.
                    Card(
                      color: cart.isGroupActive
                          ? cs.primaryContainer.withValues(alpha: 0.55)
                          : cs.surfaceContainerLowest,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        onTap: () => showGroupRoomSheet(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: cs.primaryContainer,
                                child: Icon(
                                  Icons.groups_rounded,
                                  size: 20,
                                  color: cs.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cart.isGroupActive
                                          ? 'Đang đặt nhóm: ${cart.groupRoom!.roomName}'
                                          : 'Đặt hàng nhóm · Chia tiền tự động',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      cart.isGroupActive
                                          ? 'Mã ${cart.groupRoom!.inviteCode} · ${cart.members.length} thành viên · Đang chọn cho ${cart.activeMember}'
                                          : 'Tạo phòng mời bạn bè, tự chia ship/mã giảm & tạo QR thu tiền riêng',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: () => showGroupRoomSheet(context),
                                child: Text(
                                  cart.isGroupActive ? 'Quản lý' : 'Tạo nhóm',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (activeOrders.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _ActiveOrderBanner(
                        restaurantName: activeOrders.first.restaurantName,
                        statusLabel: activeOrders.first.status.labelVi,
                        batchSummary: activeOrders.first.batching.summaryVi,
                        eta: formatEta(activeOrders.first.etaMinutes),
                        onTap: () =>
                            context.push('/order/${activeOrders.first.id}'),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Quán ngon gần bạn (${restaurants.length})',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (filter.selectedTags.isNotEmpty ||
                            filter.query.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              ref
                                  .read(homeFilterProvider.notifier)
                                  .clearFilters();
                            },
                            child: const Text('Đặt lại lọc'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (restaurants.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateView(
                  icon: Icons.restaurant_menu_rounded,
                  title: 'Chưa tìm thấy quán khớp bộ lọc',
                  subtitle:
                      'Thử bỏ bớt một tiêu chí dinh dưỡng hoặc đổi từ khóa tìm kiếm.',
                  actionLabel: 'Xóa bộ lọc',
                  onAction: () {
                    _searchController.clear();
                    ref.read(homeFilterProvider.notifier).clearFilters();
                  },
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.crossAxisExtent;
                    final columns = width >= 960
                        ? 3
                        : width >= 600
                            ? 2
                            : 1;

                    if (columns == 1) {
                      return SliverList.separated(
                        itemCount: restaurants.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final r = restaurants[index];
                          final liveKm = routeEngine.distanceKmTo(
                            restaurantId: r.id,
                            address: address,
                            fallbackKm: r.distanceKm,
                          );
                          final est = priceCalc.estimateAllInForDish(
                            dishPriceVnd: r.lowestDishPriceVnd,
                            context: PricingContext(
                              distanceKm: liveKm,
                              isRaining: filter.isRaining,
                              isPeakHour: filter.isPeakHour,
                            ),
                          );
                          return RestaurantCard(
                            restaurant: r,
                            distanceKm: liveKm,
                            estimate: est,
                            onTap: () => context.push('/restaurant/${r.id}'),
                          ).animate().fadeIn(
                                duration: 180.ms,
                                delay: (index * 30).ms,
                              );
                        },
                      );
                    }

                    return SliverGrid.builder(
                      itemCount: restaurants.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        mainAxisExtent: 288,
                      ),
                      itemBuilder: (context, index) {
                        final r = restaurants[index];
                        final liveKm = routeEngine.distanceKmTo(
                          restaurantId: r.id,
                          address: address,
                          fallbackKm: r.distanceKm,
                        );
                        final est = priceCalc.estimateAllInForDish(
                          dishPriceVnd: r.lowestDishPriceVnd,
                          context: PricingContext(
                            distanceKm: liveKm,
                            isRaining: filter.isRaining,
                            isPeakHour: filter.isPeakHour,
                          ),
                        );
                        return RestaurantCard(
                          restaurant: r,
                          distanceKm: liveKm,
                          estimate: est,
                          onTap: () => context.push('/restaurant/${r.id}'),
                        ).animate().fadeIn(
                              duration: 180.ms,
                              delay: (index * 30).ms,
                            );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActiveOrderBanner extends StatelessWidget {
  const _ActiveOrderBanner({
    required this.restaurantName,
    required this.statusLabel,
    required this.batchSummary,
    required this.eta,
    required this.onTap,
  });

  final String restaurantName;
  final String statusLabel;
  final String batchSummary;
  final String eta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: cs.primaryContainer,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(
                Icons.delivery_dining_rounded,
                size: 28,
                color: cs.onPrimaryContainer,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$statusLabel · $restaurantName ($eta)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      batchSummary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onPrimaryContainer,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

