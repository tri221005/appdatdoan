import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_screen.dart';
import '../features/cart/cart_screen.dart';
import '../features/checkout/checkout_screen.dart';
import '../features/home/home_screen.dart';
import '../features/orders/order_tracking_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/restaurant/restaurant_detail_screen.dart';
import 'providers.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final navigatorKey = GlobalKey<NavigatorState>();
  final authNotifier = ValueNotifier<bool>(
    ref.read(authProvider).isAuthenticated,
  );

  ref.listen<bool>(
    authProvider.select((s) => s.isAuthenticated),
    (_, isAuth) => authNotifier.value = isAuth,
  );
  ref.onDispose(authNotifier.dispose);

  final router = GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: authNotifier.value ? '/home' : '/auth',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final isLoggedIn = authNotifier.value;
      final onAuthPage = state.matchedLocation == '/auth';
      if (!isLoggedIn && !onAuthPage) return '/auth';
      if (isLoggedIn && onAuthPage) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => const CartScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/orders',
                builder: (context, state) => const OrdersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: navigatorKey,
        path: '/restaurant/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return RestaurantDetailScreen(restaurantId: id);
        },
      ),
      GoRoute(
        parentNavigatorKey: navigatorKey,
        path: '/checkout',
        builder: (context, state) => const CheckoutScreen(),
      ),
      GoRoute(
        parentNavigatorKey: navigatorKey,
        path: '/order/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return OrderTrackingScreen(orderId: id);
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onSelectTab(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartQty = ref.watch(cartProvider.select((c) => c.totalQuantity));
    final hasActiveOrder = ref.watch(
      ordersProvider.select((list) => list.any((o) => o.status.isActive)),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 600;
        final isExtended = constraints.maxWidth >= 900;

        if (isCompact) {
          return Scaffold(
            body: navigationShell,
            bottomNavigationBar: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelectTab,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded),
                  label: 'Khám phá',
                ),
                NavigationDestination(
                  icon: Badge.count(
                    count: cartQty,
                    isLabelVisible: cartQty > 0,
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                  selectedIcon: Badge.count(
                    count: cartQty,
                    isLabelVisible: cartQty > 0,
                    child: const Icon(Icons.shopping_bag_rounded),
                  ),
                  label: 'Giỏ nhóm',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: hasActiveOrder,
                    child: const Icon(Icons.receipt_long_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: hasActiveOrder,
                    child: const Icon(Icons.receipt_long_rounded),
                  ),
                  label: 'Đơn hàng',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Tài khoản',
                ),
              ],
            ),
          );
        }

        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onSelectTab,
                  extended: isExtended,
                  labelType: isExtended
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.explore_outlined),
                      selectedIcon: Icon(Icons.explore_rounded),
                      label: Text('Khám phá'),
                    ),
                    NavigationRailDestination(
                      icon: Badge.count(
                        count: cartQty,
                        isLabelVisible: cartQty > 0,
                        child: const Icon(Icons.shopping_bag_outlined),
                      ),
                      selectedIcon: Badge.count(
                        count: cartQty,
                        isLabelVisible: cartQty > 0,
                        child: const Icon(Icons.shopping_bag_rounded),
                      ),
                      label: const Text('Giỏ nhóm'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: hasActiveOrder,
                        child: const Icon(Icons.receipt_long_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: hasActiveOrder,
                        child: const Icon(Icons.receipt_long_rounded),
                      ),
                      label: const Text('Đơn hàng'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.person_outline_rounded),
                      selectedIcon: Icon(Icons.person_rounded),
                      label: Text('Tài khoản'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          ),
        );
      },
    );
  }
}
