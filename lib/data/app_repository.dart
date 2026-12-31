import 'package:material_ui/material_ui.dart';

import '../domain/models/address.dart';
import '../domain/models/cart.dart';
import '../domain/models/order.dart';
import '../domain/models/restaurant.dart';
import '../domain/models/user_account.dart';
import '../domain/models/voucher.dart';

class UserWorkspaceSnapshot {
  const UserWorkspaceSnapshot({
    required this.cart,
    required this.orders,
    required this.vouchers,
    required this.selectedAddress,
    required this.savedAddresses,
    required this.stats,
    this.themeMode = ThemeMode.system,
    this.defaultDietaryTags = const {},
  });

  static const empty = UserWorkspaceSnapshot(
    cart: CartState(),
    orders: [],
    vouchers: [],
    selectedAddress: DeliveryAddress.defaultHome,
    savedAddresses: DeliveryAddress.presets,
    stats: UserSpendingStats.empty,
    themeMode: ThemeMode.system,
    defaultDietaryTags: {},
  );

  final CartState cart;
  final List<FoodOrder> orders;
  final List<Voucher> vouchers;
  final DeliveryAddress selectedAddress;
  final List<DeliveryAddress> savedAddresses;
  final UserSpendingStats stats;
  final ThemeMode themeMode;
  final Set<DietaryTag> defaultDietaryTags;
}

class AppBootstrapData {
  const AppBootstrapData({
    required this.restaurants,
    required this.currentUser,
    required this.workspace,
    required this.themeMode,
    required this.defaultDietaryTags,
  });

  final List<Restaurant> restaurants;
  final UserAccount? currentUser;
  final UserWorkspaceSnapshot workspace;
  final ThemeMode themeMode;
  final Set<DietaryTag> defaultDietaryTags;
}

class CatalogNotSeededException implements Exception {
  const CatalogNotSeededException();

  @override
  String toString() =>
      'Bảng restaurants trên Supabase đang trống. Hãy chạy supabase/schema.sql và supabase/seed.sql trong SQL Editor.';
}

/// Unified repository contract for Auth, Catalog, Cart, Orders, Vouchers,
/// Addresses, and User Preferences.
abstract interface class AppRepository {
  Future<AppBootstrapData> loadBootstrapData();

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  });

  Future<AuthResult> login({
    required String identifier,
    required String password,
  });

  Future<AuthResult> loginDemo();

  Future<void> logout();

  Future<List<Restaurant>> loadRestaurants();

  Future<UserWorkspaceSnapshot> loadUserWorkspace(String userId);

  Future<void> selectAddress(String userId, String addressId);

  Future<void> insertCustomAddress(String userId, DeliveryAddress address);

  Future<void> upsertVoucher(String userId, Voucher v);

  Future<void> markVouchersUsed(String userId, List<String> voucherIds);

  Future<void> saveCart(String userId, CartState cart);

  Future<void> insertOrder(String userId, FoodOrder order);

  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    DateTime? packedAt,
  });

  Future<void> insertOrderIssueReport(
    String orderId,
    OrderIssueReport report,
  );

  Future<void> updateOrderMemberPaid({
    required String orderId,
    required String memberName,
    required bool isPaid,
  });

  Future<void> saveThemeMode(String? userId, ThemeMode mode);

  Future<void> saveDefaultDietaryTags(String? userId, Set<DietaryTag> tags);
}
