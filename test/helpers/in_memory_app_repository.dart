import 'package:doan_app_dacdoan/data/app_repository.dart';
import 'package:doan_app_dacdoan/data/seed_catalog.dart';
import 'package:doan_app_dacdoan/data/supabase_config.dart';
import 'package:doan_app_dacdoan/domain/models/address.dart';
import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/order.dart';
import 'package:doan_app_dacdoan/domain/models/restaurant.dart';
import 'package:doan_app_dacdoan/domain/models/user_account.dart';
import 'package:doan_app_dacdoan/domain/models/voucher.dart';
import 'package:doan_app_dacdoan/domain/services/auth_validator.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryUserRecord {
  _InMemoryUserRecord({
    required this.account,
    required this.password,
    required this.selectedAddressId,
    required this.addresses,
    required this.vouchers,
  });

  final UserAccount account;
  final String password;
  String selectedAddressId;
  List<DeliveryAddress> addresses;
  List<Voucher> vouchers;
  CartState cart = const CartState();
  List<FoodOrder> orders = const [];
  ThemeMode themeMode = ThemeMode.system;
  Set<DietaryTag> defaultDietaryTags = const {};
}

/// Pure in-memory [AppRepository] used for offline unit and widget tests.
class InMemoryAppRepository implements AppRepository {
  InMemoryAppRepository() {
    _seedDemoUser();
  }

  final Map<String, _InMemoryUserRecord> _users = {};
  String? _currentUserId;
  int _nextId = 1;

  void _seedDemoUser() {
    final now = DateTime.now();
    const demoId = 'usr_demo';
    _users[demoId] = _InMemoryUserRecord(
      account: UserAccount(
        id: demoId,
        fullName: SupabaseConfig.demoFullName,
        email: SupabaseConfig.demoEmail,
        phone: SupabaseConfig.demoPhone,
        createdAt: now,
      ),
      password: SupabaseConfig.demoPasswordHint,
      selectedAddressId: DeliveryAddress.defaultHome.id,
      addresses: List<DeliveryAddress>.from(DeliveryAddress.presets),
      vouchers: SeedCatalog.starterVouchers(now),
    );
  }

  @override
  Future<AppBootstrapData> loadBootstrapData() async {
    final current = _currentUserId != null ? _users[_currentUserId!] : null;
    final workspace = current != null
        ? await loadUserWorkspace(current.account.id)
        : UserWorkspaceSnapshot.empty;

    return AppBootstrapData(
      restaurants: SeedCatalog.restaurants,
      currentUser: current?.account,
      workspace: workspace,
      themeMode: workspace.themeMode,
      defaultDietaryTags: workspace.defaultDietaryTags,
    );
  }

  @override
  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  }) async {
    final validationError = AuthValidator.validateRegistration(
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
      confirmPassword: confirmPassword,
    );
    if (validationError != null) {
      return AuthResult.failure(validationError);
    }

    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = AuthValidator.normalizePhone(phone);

    for (final rec in _users.values) {
      if (rec.account.email == cleanEmail) {
        return const AuthResult.failure('Email này đã được đăng ký.');
      }
      if (rec.account.phone == cleanPhone) {
        return const AuthResult.failure('Số điện thoại này đã được đăng ký.');
      }
    }

    final now = DateTime.now();
    final userId = 'usr_${_nextId++}';
    final account = UserAccount(
      id: userId,
      fullName: fullName.trim(),
      email: cleanEmail,
      phone: cleanPhone,
      createdAt: now,
    );

    _users[userId] = _InMemoryUserRecord(
      account: account,
      password: password,
      selectedAddressId: DeliveryAddress.defaultHome.id,
      addresses: List<DeliveryAddress>.from(DeliveryAddress.presets),
      vouchers: SeedCatalog.starterVouchers(now),
    );
    _currentUserId = userId;
    return AuthResult.success(account);
  }

  @override
  Future<AuthResult> login({
    required String identifier,
    required String password,
  }) async {
    final cleanId = identifier.trim().toLowerCase();
    final cleanPhone = AuthValidator.normalizePhone(identifier);
    if (cleanId.isEmpty || password.isEmpty) {
      return const AuthResult.failure(
        'Vui lòng nhập Email / SĐT và mật khẩu.',
      );
    }

    final rec = _users.values
        .where(
          (u) => u.account.email == cleanId || u.account.phone == cleanPhone,
        )
        .firstOrNull;
    if (rec == null) {
      return const AuthResult.failure(
        'Tài khoản không tồn tại. Hãy kiểm tra lại hoặc đăng ký mới.',
      );
    }
    if (rec.password != password) {
      return const AuthResult.failure('Mật khẩu không chính xác.');
    }

    _currentUserId = rec.account.id;
    return AuthResult.success(rec.account);
  }

  @override
  Future<AuthResult> loginDemo() {
    return login(
      identifier: SupabaseConfig.demoEmail,
      password: SupabaseConfig.demoPasswordHint,
    );
  }

  @override
  Future<void> logout() async {
    _currentUserId = null;
  }

  @override
  Future<List<Restaurant>> loadRestaurants() async => SeedCatalog.restaurants;

  @override
  Future<UserWorkspaceSnapshot> loadUserWorkspace(String userId) async {
    final rec = _users[userId];
    if (rec == null) return UserWorkspaceSnapshot.empty;

    final selected = rec.addresses
        .where((a) => a.id == rec.selectedAddressId)
        .firstOrNull ??
        rec.addresses.first;

    final spent = rec.orders.fold<int>(0, (s, o) => s + o.grandTotalVnd);
    final saved = rec.orders.fold<int>(0, (s, o) => s + o.discountVnd);

    return UserWorkspaceSnapshot(
      cart: rec.cart,
      orders: List<FoodOrder>.from(rec.orders),
      vouchers: List<Voucher>.from(rec.vouchers),
      selectedAddress: selected,
      savedAddresses: List<DeliveryAddress>.from(rec.addresses),
      stats: UserSpendingStats(
        totalOrders: rec.orders.length,
        totalSpentVnd: spent,
        totalSavedVnd: saved,
      ),
      themeMode: rec.themeMode,
      defaultDietaryTags: Set<DietaryTag>.from(rec.defaultDietaryTags),
    );
  }

  @override
  Future<void> selectAddress(String userId, String addressId) async {
    final rec = _users[userId];
    if (rec == null) return;
    rec.selectedAddressId = addressId;
  }

  @override
  Future<void> insertCustomAddress(
    String userId,
    DeliveryAddress address,
  ) async {
    final rec = _users[userId];
    if (rec == null) return;
    rec.addresses = [
      address,
      ...rec.addresses.where((a) => a.id != address.id),
    ];
    rec.selectedAddressId = address.id;
  }

  @override
  Future<void> upsertVoucher(String userId, Voucher v) async {
    final rec = _users[userId];
    if (rec == null) return;
    rec.vouchers = [v, ...rec.vouchers.where((e) => e.id != v.id)];
  }

  @override
  Future<void> markVouchersUsed(String userId, List<String> voucherIds) async {
    final rec = _users[userId];
    if (rec == null || voucherIds.isEmpty) return;
    final idSet = voucherIds.toSet();
    rec.vouchers = [
      for (final v in rec.vouchers)
        if (idSet.contains(v.id)) v.copyWith(isUsed: true) else v,
    ];
  }

  @override
  Future<void> saveCart(String userId, CartState cart) async {
    final rec = _users[userId];
    if (rec == null) return;
    rec.cart = cart;
  }

  @override
  Future<void> insertOrder(String userId, FoodOrder order) async {
    final rec = _users[userId];
    if (rec == null) return;
    rec.orders = [order, ...rec.orders];
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    DateTime? packedAt,
  }) async {
    for (final rec in _users.values) {
      rec.orders = [
        for (final o in rec.orders)
          if (o.id == orderId)
            o.copyWith(status: status, packedAt: packedAt ?? o.packedAt)
          else
            o,
      ];
    }
  }

  @override
  Future<void> insertOrderIssueReport(
    String orderId,
    OrderIssueReport report,
  ) async {
    for (final rec in _users.values) {
      rec.orders = [
        for (final o in rec.orders)
          if (o.id == orderId) o.copyWith(issueReport: report) else o,
      ];
    }
  }

  @override
  Future<void> updateOrderMemberPaid({
    required String orderId,
    required String memberName,
    required bool isPaid,
  }) async {
    for (final rec in _users.values) {
      rec.orders = [
        for (final o in rec.orders)
          if (o.id == orderId)
            o.copyWith(
              memberSplits: [
                for (final s in o.memberSplits)
                  if (s.memberName == memberName)
                    s.copyWith(isPaid: isPaid)
                  else
                    s,
              ],
            )
          else
            o,
      ];
    }
  }

  @override
  Future<void> saveThemeMode(String? userId, ThemeMode mode) async {
    if (userId == null) return;
    final rec = _users[userId];
    if (rec == null) return;
    rec.themeMode = mode;
  }

  @override
  Future<void> saveDefaultDietaryTags(
    String? userId,
    Set<DietaryTag> tags,
  ) async {
    if (userId == null) return;
    final rec = _users[userId];
    if (rec == null) return;
    rec.defaultDietaryTags = Set<DietaryTag>.from(tags);
  }
}
