import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/app_repository.dart';
import '../../domain/models/address.dart';
import '../../domain/models/cart.dart';
import '../../domain/models/group_order.dart';
import '../../domain/models/order.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/restaurant.dart';
import '../../domain/models/user_account.dart';
import '../../domain/models/voucher.dart';
import '../../domain/services/delivery_route_engine.dart';
import '../../domain/services/price_calculator.dart';
import '../../domain/services/split_bill_calculator.dart';
import '../../domain/services/vietqr_builder.dart';
import '../../domain/services/voucher_optimizer.dart';

final appRepositoryProvider = Provider<AppRepository>(
  (ref) => throw UnimplementedError('Override appRepositoryProvider in main'),
);

final bootstrapDataProvider = Provider<AppBootstrapData>(
  (ref) => throw UnimplementedError('Override bootstrapDataProvider in main'),
);

final priceCalculatorProvider = Provider<PriceCalculator>(
  (ref) => const PriceCalculator(),
);

final voucherOptimizerProvider = Provider<VoucherOptimizer>(
  (ref) => const VoucherOptimizer(),
);

final splitBillCalculatorProvider = Provider<SplitBillCalculator>(
  (ref) => const SplitBillCalculator(),
);

final deliveryRouteEngineProvider = Provider<DeliveryRouteEngine>(
  (ref) => const DeliveryRouteEngine(),
);

final vietQrBuilderProvider = Provider<VietQrBuilder>(
  (ref) => const VietQrBuilder(),
);

final restaurantsProvider = Provider<List<Restaurant>>(
  (ref) => ref.watch(bootstrapDataProvider).restaurants,
);

// -----------------------------------------------------------------------------
// Auth Session State (backed by Supabase Auth + `profiles`)
// -----------------------------------------------------------------------------

class AuthState {
  const AuthState({
    required this.user,
    required this.workspace,
  });

  final UserAccount? user;
  final UserWorkspaceSnapshot workspace;

  bool get isAuthenticated => user != null;
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final boot = ref.watch(bootstrapDataProvider);
    return AuthState(user: boot.currentUser, workspace: boot.workspace);
  }

  Future<AuthResult> login({
    required String identifier,
    required String password,
  }) async {
    final repo = ref.read(appRepositoryProvider);
    final result = await repo.login(identifier: identifier, password: password);
    if (result.isSuccess) {
      final workspace = await repo.loadUserWorkspace(result.user!.id);
      state = AuthState(user: result.user, workspace: workspace);
    }
    return result;
  }

  Future<AuthResult> loginDemo() async {
    final repo = ref.read(appRepositoryProvider);
    final result = await repo.loginDemo();
    if (result.isSuccess) {
      final workspace = await repo.loadUserWorkspace(result.user!.id);
      state = AuthState(user: result.user, workspace: workspace);
    }
    return result;
  }

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  }) async {
    final repo = ref.read(appRepositoryProvider);
    final result = await repo.register(
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
      confirmPassword: confirmPassword,
    );
    if (result.isSuccess) {
      final workspace = await repo.loadUserWorkspace(result.user!.id);
      state = AuthState(user: result.user, workspace: workspace);
    }
    return result;
  }

  Future<void> logout() async {
    await ref.read(appRepositoryProvider).logout();
    state = const AuthState(
      user: null,
      workspace: UserWorkspaceSnapshot.empty,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

// -----------------------------------------------------------------------------
// Delivery Addresses (Supabase `delivery_addresses`, per user)
// -----------------------------------------------------------------------------

class DeliveryAddressState {
  const DeliveryAddressState({
    required this.selected,
    required this.savedAddresses,
  });

  final DeliveryAddress selected;
  final List<DeliveryAddress> savedAddresses;

  DeliveryAddressState copyWith({
    DeliveryAddress? selected,
    List<DeliveryAddress>? savedAddresses,
  }) {
    return DeliveryAddressState(
      selected: selected ?? this.selected,
      savedAddresses: savedAddresses ?? this.savedAddresses,
    );
  }
}

class DeliveryAddressNotifier extends Notifier<DeliveryAddressState> {
  @override
  DeliveryAddressState build() {
    final workspace = ref.watch(authProvider.select((s) => s.workspace));
    return DeliveryAddressState(
      selected: workspace.selectedAddress,
      savedAddresses: workspace.savedAddresses,
    );
  }

  Future<void> selectAddress(DeliveryAddress address) async {
    state = state.copyWith(selected: address);
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref.read(appRepositoryProvider).selectAddress(userId, address.id);
    }
  }

  Future<DeliveryAddress> addCustomAddress({
    required String label,
    required String streetAddress,
    required String district,
    String? note,
  }) async {
    final center = DeliveryAddress.districtCenters[district] ??
        (lat: DeliveryAddress.defaultHome.lat, lng: DeliveryAddress.defaultHome.lng);
    final trimmedStreet = streetAddress.trim();
    final full = trimmedStreet.toLowerCase().contains(district.toLowerCase())
        ? trimmedStreet
        : '$trimmedStreet, $district, TP.HCM';

    final created = DeliveryAddress(
      id: 'addr_custom_${DateTime.now().millisecondsSinceEpoch}',
      label: label.trim().isEmpty ? 'Địa chỉ mới' : label.trim(),
      fullAddress: full,
      district: district,
      lat: center.lat,
      lng: center.lng,
      note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
    );

    final updatedList = [created, ...state.savedAddresses];
    state = DeliveryAddressState(
      selected: created,
      savedAddresses: updatedList,
    );
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref
          .read(appRepositoryProvider)
          .insertCustomAddress(userId, created);
    }
    return created;
  }
}

final deliveryAddressProvider =
    NotifierProvider<DeliveryAddressNotifier, DeliveryAddressState>(
  DeliveryAddressNotifier.new,
);

// -----------------------------------------------------------------------------
// Home Filters (Supabase `profiles.default_dietary_tags`, per user)
// -----------------------------------------------------------------------------

class HomeFilterState {
  const HomeFilterState({
    this.query = '',
    this.selectedTags = const {},
    this.isRaining = false,
    this.isPeakHour = false,
  });

  final String query;
  final Set<DietaryTag> selectedTags;
  final bool isRaining;
  final bool isPeakHour;

  HomeFilterState copyWith({
    String? query,
    Set<DietaryTag>? selectedTags,
    bool? isRaining,
    bool? isPeakHour,
  }) {
    return HomeFilterState(
      query: query ?? this.query,
      selectedTags: selectedTags ?? this.selectedTags,
      isRaining: isRaining ?? this.isRaining,
      isPeakHour: isPeakHour ?? this.isPeakHour,
    );
  }
}

class HomeFilterNotifier extends Notifier<HomeFilterState> {
  @override
  HomeFilterState build() {
    final defaults = ref.watch(
      authProvider.select((s) => s.workspace.defaultDietaryTags),
    );
    return HomeFilterState(selectedTags: defaults);
  }

  void setQuery(String value) => state = state.copyWith(query: value);

  void toggleTag(DietaryTag tag) {
    final next = Set<DietaryTag>.from(state.selectedTags);
    if (!next.add(tag)) next.remove(tag);
    state = state.copyWith(selectedTags: next);
  }

  void clearFilters() => state = state.copyWith(query: '', selectedTags: {});

  void toggleRain() => state = state.copyWith(isRaining: !state.isRaining);

  void togglePeakHour() =>
      state = state.copyWith(isPeakHour: !state.isPeakHour);

  Future<void> saveCurrentTagsAsDefault() async {
    final userId = ref.read(authProvider).user?.id;
    await ref
        .read(appRepositoryProvider)
        .saveDefaultDietaryTags(userId, state.selectedTags);
  }
}

final homeFilterProvider =
    NotifierProvider<HomeFilterNotifier, HomeFilterState>(
  HomeFilterNotifier.new,
);

final filteredRestaurantsProvider = Provider<List<Restaurant>>((ref) {
  final restaurants = ref.watch(restaurantsProvider);
  final filter = ref.watch(homeFilterProvider);
  final query = filter.query.trim().toLowerCase();

  return restaurants.where((restaurant) {
    if (query.isNotEmpty) {
      final matchesName = restaurant.name.toLowerCase().contains(query);
      final matchesCategory = restaurant.category.toLowerCase().contains(query);
      final matchesDish = restaurant.menu.any(
        (dish) => dish.name.toLowerCase().contains(query),
      );
      if (!matchesName && !matchesCategory && !matchesDish) return false;
    }
    for (final tag in filter.selectedTags) {
      if (!restaurant.matchesTag(tag)) return false;
    }
    return true;
  }).toList();
});

// -----------------------------------------------------------------------------
// Voucher Wallet (Supabase `vouchers`, per user)
// -----------------------------------------------------------------------------

class VoucherWalletNotifier extends Notifier<List<Voucher>> {
  @override
  List<Voucher> build() => ref.watch(authProvider.select((s) => s.workspace.vouchers));

  Future<void> addVoucher(Voucher voucher) async {
    state = [voucher, ...state];
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref.read(appRepositoryProvider).upsertVoucher(userId, voucher);
    }
  }

  Future<void> markUsed(List<String> voucherIds) async {
    if (voucherIds.isEmpty) return;
    final idSet = voucherIds.toSet();
    state = [
      for (final v in state)
        if (idSet.contains(v.id)) v.copyWith(isUsed: true) else v,
    ];
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref
          .read(appRepositoryProvider)
          .markVouchersUsed(userId, voucherIds);
    }
  }
}

final voucherWalletProvider =
    NotifierProvider<VoucherWalletNotifier, List<Voucher>>(
  VoucherWalletNotifier.new,
);

// -----------------------------------------------------------------------------
// Group Cart (Supabase `cart_sessions` + `cart_items`, per user)
// -----------------------------------------------------------------------------

class CartNotifier extends Notifier<CartState> {
  @override
  CartState build() => ref.watch(authProvider.select((s) => s.workspace.cart));

  Future<void> _persist() async {
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref.read(appRepositoryProvider).saveCart(userId, state);
    }
  }

  bool hasDifferentRestaurant(String restaurantId) =>
      state.restaurantId != null &&
      state.items.isNotEmpty &&
      state.restaurantId != restaurantId;

  bool addItem(
    Restaurant restaurant,
    MenuItem dish, {
    String? memberName,
  }) {
    if (hasDifferentRestaurant(restaurant.id)) return false;
    final targetMember = memberName ?? state.activeMember;
    final members = state.members.contains(targetMember)
        ? state.members
        : [...state.members, targetMember];

    final existingIndex = state.items.indexWhere(
      (item) => item.menuItemId == dish.id && item.memberName == targetMember,
    );

    final updatedItems = List<CartItem>.from(state.items);
    if (existingIndex >= 0) {
      final current = updatedItems[existingIndex];
      updatedItems[existingIndex] = current.copyWith(
        quantity: current.quantity + 1,
      );
    } else {
      updatedItems.add(
        CartItem(
          id: '${dish.id}::$targetMember',
          restaurantId: restaurant.id,
          menuItemId: dish.id,
          name: dish.name,
          unitPriceVnd: dish.priceVnd,
          quantity: 1,
          memberName: targetMember,
        ),
      );
    }

    final validMode =
        (!restaurant.supportsPickup && state.deliveryMode == DeliveryMode.pickup)
            ? DeliveryMode.standard
            : state.deliveryMode;

    state = state.copyWith(
      restaurantId: restaurant.id,
      items: updatedItems,
      members: members,
      deliveryMode: validMode,
    );
    _persist();
    return true;
  }

  void switchRestaurantAndAdd(
    Restaurant restaurant,
    MenuItem dish, {
    String? memberName,
  }) {
    final targetMember = memberName ?? state.activeMember;
    state = CartState(
      restaurantId: restaurant.id,
      items: [
        CartItem(
          id: '${dish.id}::$targetMember',
          restaurantId: restaurant.id,
          menuItemId: dish.id,
          name: dish.name,
          unitPriceVnd: dish.priceVnd,
          quantity: 1,
          memberName: targetMember,
        ),
      ],
      deliveryMode: DeliveryMode.standard,
      members: state.members,
      activeMember: state.activeMember,
      paymentMethod: state.paymentMethod,
      selectedBankCode: state.selectedBankCode,
      groupRoom: state.groupRoom,
    );
    _persist();
  }

  void updateQuantity(String cartItemId, int delta) {
    final updated = <CartItem>[];
    for (final item in state.items) {
      if (item.id != cartItemId) {
        updated.add(item);
      } else {
        final nextQty = item.quantity + delta;
        if (nextQty > 0) updated.add(item.copyWith(quantity: nextQty));
      }
    }
    state = updated.isEmpty
        ? state.copyWith(clearRestaurantId: true, items: const [])
        : state.copyWith(items: updated);
    _persist();
  }

  void reassignMember(String cartItemId, String newMember) {
    final index = state.items.indexWhere((e) => e.id == cartItemId);
    if (index < 0) return;
    final target = state.items[index];
    if (target.memberName == newMember) return;

    final updated = List<CartItem>.from(state.items)..removeAt(index);
    final mergeIndex = updated.indexWhere(
      (e) => e.menuItemId == target.menuItemId && e.memberName == newMember,
    );
    if (mergeIndex >= 0) {
      updated[mergeIndex] = updated[mergeIndex].copyWith(
        quantity: updated[mergeIndex].quantity + target.quantity,
      );
    } else {
      updated.add(
        CartItem(
          id: '${target.menuItemId}::$newMember',
          restaurantId: target.restaurantId,
          menuItemId: target.menuItemId,
          name: target.name,
          unitPriceVnd: target.unitPriceVnd,
          quantity: target.quantity,
          memberName: newMember,
          note: target.note,
        ),
      );
    }
    state = state.copyWith(items: updated);
    _persist();
  }

  void setActiveMember(String member) {
    if (!state.members.contains(member)) return;
    state = state.copyWith(activeMember: member);
    _persist();
  }

  void addCustomMember(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return;
    if (state.members.contains(trimmed)) {
      state = state.copyWith(activeMember: trimmed);
      _persist();
      return;
    }
    state = state.copyWith(
      members: [...state.members, trimmed],
      activeMember: trimmed,
    );
    _persist();
  }

  void removeMember(String memberName) {
    if (memberName == 'Tôi' || !state.members.contains(memberName)) return;
    final remaining = state.members.where((m) => m != memberName).toList();
    final updatedItems = <CartItem>[];
    for (final item in state.items) {
      if (item.memberName != memberName) {
        updatedItems.add(item);
      } else {
        final idx = updatedItems.indexWhere(
          (e) => e.menuItemId == item.menuItemId && e.memberName == 'Tôi',
        );
        if (idx >= 0) {
          updatedItems[idx] = updatedItems[idx].copyWith(
            quantity: updatedItems[idx].quantity + item.quantity,
          );
        } else {
          updatedItems.add(
            CartItem(
              id: '${item.menuItemId}::Tôi',
              restaurantId: item.restaurantId,
              menuItemId: item.menuItemId,
              name: item.name,
              unitPriceVnd: item.unitPriceVnd,
              quantity: item.quantity,
              memberName: 'Tôi',
              note: item.note,
            ),
          );
        }
      }
    }
    state = state.copyWith(
      members: remaining,
      activeMember:
          state.activeMember == memberName ? 'Tôi' : state.activeMember,
      items: updatedItems,
    );
    _persist();
  }

  GroupRoomInfo startGroupRoom({required String roomName}) {
    final codeSuffix =
        DateTime.now().millisecondsSinceEpoch.toString().substring(9);
    final info = GroupRoomInfo(
      roomName: roomName.trim().isEmpty ? 'Ăn chung nhóm' : roomName.trim(),
      inviteCode: state.groupRoom?.inviteCode ?? 'NHOM-$codeSuffix',
      hostName: 'Tôi',
    );
    state = state.copyWith(groupRoom: info);
    _persist();
    return info;
  }

  void closeGroupRoom() {
    state = state.copyWith(clearGroupRoom: true, activeMember: 'Tôi');
    _persist();
  }

  void setDeliveryMode(DeliveryMode mode) {
    state = state.copyWith(deliveryMode: mode);
    _persist();
  }

  void setPaymentMethod(PaymentMethod method) {
    state = state.copyWith(paymentMethod: method);
    _persist();
  }

  void setSelectedBankCode(String bankCode) {
    state = state.copyWith(selectedBankCode: bankCode);
    _persist();
  }

  void setHybridBankAmountVnd(int? amountVnd) {
    state = amountVnd == null
        ? state.copyWith(clearHybridBankAmount: true)
        : state.copyWith(hybridBankAmountVnd: amountVnd);
    _persist();
  }

  void toggleSplitDeliveryEqually() {
    state = state.copyWith(splitDeliveryEqually: !state.splitDeliveryEqually);
    _persist();
  }

  void clearCart() {
    state = CartState(
      members: state.members,
      activeMember: state.activeMember,
      paymentMethod: state.paymentMethod,
      selectedBankCode: state.selectedBankCode,
    );
    _persist();
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(
  CartNotifier.new,
);

class CartPricingSnapshot {
  const CartPricingSnapshot({
    required this.restaurant,
    required this.breakdown,
    required this.voucherResult,
    required this.modeQuotes,
    required this.splitBill,
  });

  final Restaurant restaurant;
  final PriceBreakdown breakdown;
  final VoucherOptimizationResult voucherResult;
  final List<PriceBreakdown> modeQuotes;
  final SplitBillSummary splitBill;
}

final cartPricingProvider = Provider<CartPricingSnapshot?>((ref) {
  final cart = ref.watch(cartProvider);
  if (cart.isEmpty || cart.restaurantId == null) return null;

  final restaurants = ref.watch(restaurantsProvider);
  final restaurant =
      restaurants.where((r) => r.id == cart.restaurantId).firstOrNull;
  if (restaurant == null) return null;

  final filter = ref.watch(homeFilterProvider);
  final vouchers = ref.watch(voucherWalletProvider);
  final address = ref.watch(deliveryAddressProvider).selected;
  final routeEngine = ref.watch(deliveryRouteEngineProvider);
  final priceCalc = ref.watch(priceCalculatorProvider);
  final optimizer = ref.watch(voucherOptimizerProvider);
  final splitCalc = ref.watch(splitBillCalculatorProvider);

  final liveDistanceKm = routeEngine.distanceKmTo(
    restaurantId: restaurant.id,
    address: address,
    fallbackKm: restaurant.distanceKm,
  );
  final context = PricingContext(
    distanceKm: liveDistanceKm,
    isRaining: filter.isRaining,
    isPeakHour: filter.isPeakHour,
  );
  final now = DateTime.now();

  final mode =
      (!restaurant.supportsPickup && cart.deliveryMode == DeliveryMode.pickup)
          ? DeliveryMode.standard
          : cart.deliveryMode;

  final isPickup = mode == DeliveryMode.pickup;
  final shippingFee =
      isPickup ? 0 : priceCalc.calculateStandardShippingVnd(context.distanceKm);
  final priorityFee =
      mode == DeliveryMode.priority ? PriceCalculator.priorityUpgradeVnd : 0;
  final surcharge = priceCalc.calculateSurcharge(mode: mode, context: context);

  final voucherResult = optimizer.optimize(
    foodSubtotalVnd: cart.foodSubtotalVnd,
    shippingAndPriorityFeeVnd: shippingFee + priorityFee,
    surchargeVnd: surcharge.feeVnd,
    deliveryMode: mode,
    restaurantId: restaurant.id,
    vouchers: vouchers,
    now: now,
    isCashlessPayment: cart.paymentMethod.isCashless,
  );

  final breakdown = priceCalc.calculateBreakdown(
    foodSubtotalVnd: cart.foodSubtotalVnd,
    baseEtaMinutes: restaurant.baseEtaMinutes,
    mode: mode,
    context: context,
    voucherResult: voucherResult,
  );

  final modeQuotes = priceCalc.compareDeliveryModes(
    foodSubtotalVnd: cart.foodSubtotalVnd,
    baseEtaMinutes: restaurant.baseEtaMinutes,
    restaurantId: restaurant.id,
    context: context,
    availableVouchers: vouchers,
    optimizer: optimizer,
    now: now,
    supportsPickup: restaurant.supportsPickup,
    isCashlessPayment: cart.paymentMethod.isCashless,
  );

  final splitBill = splitCalc.calculate(
    items: cart.items,
    breakdown: breakdown,
    splitDeliveryEqually: cart.splitDeliveryEqually,
  );

  return CartPricingSnapshot(
    restaurant: restaurant,
    breakdown: breakdown,
    voucherResult: voucherResult,
    modeQuotes: modeQuotes,
    splitBill: splitBill,
  );
});

// -----------------------------------------------------------------------------
// Orders (Supabase `orders`, `order_items`, `order_member_splits`, `order_issue_reports`)
// -----------------------------------------------------------------------------

final orderAutoProgressIntervalProvider = Provider<Duration?>(
  (ref) => const Duration(seconds: 8),
);

class OrdersNotifier extends Notifier<List<FoodOrder>> {
  final Map<String, Timer> _timers = {};
  bool _disposed = false;

  @override
  List<FoodOrder> build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    });

    final orders = ref.watch(authProvider.select((s) => s.workspace.orders));
    for (final order in orders) {
      if (order.status.isActive) {
        _scheduleNextStep(order.id);
      }
    }
    return orders;
  }

  void _scheduleNextStep(String orderId) {
    _timers.remove(orderId)?.cancel();
    final interval = ref.read(orderAutoProgressIntervalProvider);
    if (interval == null || _disposed) return;

    _timers[orderId] = Timer(interval, () {
      if (_disposed) return;
      advanceOrderStatus(orderId);
    });
  }

  Future<FoodOrder> placeOrder(
    CartPricingSnapshot pricing,
    CartState cart, {
    PaymentInfo? payment,
  }) async {
    final now = DateTime.now();
    final orderId = 'BN${now.millisecondsSinceEpoch.toString().substring(7)}';
    final b = pricing.breakdown;
    final resolvedPayment = payment ??
        PaymentInfo(
          method: cart.paymentMethod,
          isPaid: cart.paymentMethod.isCashless,
          bankCode:
              cart.paymentMethod.isCashless ? cart.selectedBankCode : null,
          bankName: cart.paymentMethod.isCashless
              ? VietnameseBank.byCode(cart.selectedBankCode).shortName
              : null,
          transferReference:
              cart.paymentMethod.isCashless ? 'BEPNHANH $orderId' : null,
          paidAt: cart.paymentMethod.isCashless ? now : null,
        );

    final deliveryAddress = ref.read(deliveryAddressProvider).selected;
    final splits = pricing.splitBill.shares
        .map(
          (share) => OrderMemberSplit.fromShare(
            share,
            isPaid: share.memberName == 'Tôi',
          ),
        )
        .toList();

    final order = FoodOrder(
      id: orderId,
      restaurantId: pricing.restaurant.id,
      restaurantName: pricing.restaurant.name,
      createdAt: now,
      deliveryMode: b.deliveryMode,
      status: OrderStatus.confirmed,
      batching: BatchingInfo.forDeliveryMode(b.deliveryMode),
      items: List<CartItem>.from(cart.items),
      foodSubtotalVnd: b.foodSubtotalVnd,
      shippingFeeVnd: b.shippingFeeVnd,
      priorityFeeVnd: b.priorityFeeVnd,
      surchargeVnd: b.surchargeVnd,
      discountVnd: b.totalDiscountVnd,
      grandTotalVnd: b.grandTotalVnd,
      etaMinutes: b.etaMinutes,
      appliedVoucherCodes:
          pricing.voucherResult.selectedVouchers.map((v) => v.code).toList(),
      payment: resolvedPayment,
      deliveryAddress: deliveryAddress,
      groupRoomName: cart.groupRoom?.roomName,
      groupInviteCode: cart.groupRoom?.inviteCode,
      memberSplits: splits,
      surchargeReason: b.surchargeReason,
    );

    state = [order, ...state];
    final userId = ref.read(authProvider).user?.id;
    if (userId != null) {
      await ref.read(appRepositoryProvider).insertOrder(userId, order);
    }

    await ref.read(voucherWalletProvider.notifier).markUsed(
          pricing.voucherResult.selectedVouchers.map((v) => v.id).toList(),
        );
    ref.read(cartProvider.notifier).clearCart();
    _scheduleNextStep(order.id);
    return order;
  }

  Future<void> advanceOrderStatus(String orderId) async {
    final now = DateTime.now();
    OrderStatus? nextStatus;
    DateTime? updatedPackedAt;
    state = [
      for (final order in state)
        if (order.id == orderId && order.status.next != null)
          () {
            nextStatus = order.status.next;
            updatedPackedAt = nextStatus == OrderStatus.pickingUp
                ? (order.packedAt ?? now)
                : order.packedAt;
            return order.copyWith(
              status: nextStatus,
              packedAt: updatedPackedAt,
            );
          }()
        else
          order,
    ];
    if (nextStatus != null) {
      await ref.read(appRepositoryProvider).updateOrderStatus(
            orderId: orderId,
            status: nextStatus!,
            packedAt: updatedPackedAt,
          );
    }
    if (nextStatus != null && nextStatus!.isActive) {
      _scheduleNextStep(orderId);
    } else {
      _timers.remove(orderId)?.cancel();
    }
  }

  Future<Voucher?> reportFoodCondition({
    required String orderId,
    required IssueType type,
    required String note,
  }) async {
    final existing = state.where((o) => o.id == orderId).firstOrNull;
    if (existing == null || existing.issueReport != null) return null;

    final now = DateTime.now();
    final voucher = FoodOrder.buildCompensationVoucher(
      type: type,
      orderId: orderId,
      now: now,
    );
    final report = OrderIssueReport(
      type: type,
      note: note.trim(),
      reportedAt: now,
      issuedVoucherCode: voucher.code,
      compensationVnd: voucher.flatDiscountVnd ?? type.compensationVnd,
    );

    state = [
      for (final order in state)
        if (order.id == orderId) order.copyWith(issueReport: report) else order,
    ];
    await ref
        .read(appRepositoryProvider)
        .insertOrderIssueReport(orderId, report);
    await ref.read(voucherWalletProvider.notifier).addVoucher(voucher);
    return voucher;
  }

  Future<void> toggleMemberPaid(String orderId, String memberName) async {
    bool? nextPaid;
    state = [
      for (final order in state)
        if (order.id == orderId)
          order.copyWith(
            memberSplits: [
              for (final split in order.memberSplits)
                if (split.memberName == memberName)
                  () {
                    nextPaid = !split.isPaid;
                    return split.copyWith(isPaid: nextPaid);
                  }()
                else
                  split,
            ],
          )
        else
          order,
    ];
    if (nextPaid != null) {
      await ref.read(appRepositoryProvider).updateOrderMemberPaid(
            orderId: orderId,
            memberName: memberName,
            isPaid: nextPaid!,
          );
    }
  }
}

final ordersProvider = NotifierProvider<OrdersNotifier, List<FoodOrder>>(
  OrdersNotifier.new,
);

/// Derived spending & voucher savings summary synced with orders in Supabase.
final userSpendingStatsProvider = Provider<UserSpendingStats>((ref) {
  final orders = ref.watch(ordersProvider);
  final spent = orders.fold<int>(0, (sum, o) => sum + o.grandTotalVnd);
  final saved = orders.fold<int>(0, (sum, o) => sum + o.discountVnd);
  return UserSpendingStats(
    totalOrders: orders.length,
    totalSpentVnd: spent,
    totalSavedVnd: saved,
  );
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(
        authProvider.select((s) => s.workspace.themeMode),
      );

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final userId = ref.read(authProvider).user?.id;
    await ref.read(appRepositoryProvider).saveThemeMode(userId, mode);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
