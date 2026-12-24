import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/models/address.dart';
import '../domain/models/cart.dart';
import '../domain/models/group_order.dart';
import '../domain/models/order.dart';
import '../domain/models/payment.dart';
import '../domain/models/restaurant.dart';
import '../domain/models/user_account.dart';
import '../domain/models/voucher.dart';
import '../domain/services/password_hasher.dart';
import 'app_database.dart';

class UserWorkspaceSnapshot {
  const UserWorkspaceSnapshot({
    required this.cart,
    required this.orders,
    required this.vouchers,
    required this.selectedAddress,
    required this.savedAddresses,
    required this.stats,
  });

  static const empty = UserWorkspaceSnapshot(
    cart: CartState(),
    orders: [],
    vouchers: [],
    selectedAddress: DeliveryAddress.defaultHome,
    savedAddresses: DeliveryAddress.presets,
    stats: UserSpendingStats.empty,
  );

  final CartState cart;
  final List<FoodOrder> orders;
  final List<Voucher> vouchers;
  final DeliveryAddress selectedAddress;
  final List<DeliveryAddress> savedAddresses;
  final UserSpendingStats stats;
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

/// Unified SQLite-backed repository for Auth, Catalog, Cart, Orders, Vouchers,
/// Addresses, and User Preferences.
class AppRepository {
  const AppRepository(
    this._database, {
    this.hasher = const PasswordHasher(),
  });

  final AppDatabase _database;
  final PasswordHasher hasher;

  Database get _db => _database.db;

  static const _kCurrentUserId = 'current_user_id';
  static const _kThemeMode = 'theme_mode';
  static const _kDefaultDietary = 'default_dietary_tags';

  Future<AppBootstrapData> loadBootstrapData() async {
    final restaurants = await loadRestaurants();
    final currentUserId = await _getSetting(_kCurrentUserId);
    final currentUser = currentUserId != null
        ? await findUserById(currentUserId)
        : null;
    final workspace = currentUser != null
        ? await loadUserWorkspace(currentUser.id)
        : UserWorkspaceSnapshot.empty;

    final themeRaw = await _getSetting(_kThemeMode);
    final themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeRaw,
      orElse: () => ThemeMode.system,
    );

    final tagsRaw = await _getSetting(_kDefaultDietary);
    final defaultTags = <DietaryTag>{};
    if (tagsRaw != null && tagsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(tagsRaw) as List<dynamic>;
        for (final name in decoded) {
          final match =
              DietaryTag.values.where((t) => t.name == name).firstOrNull;
          if (match != null) defaultTags.add(match);
        }
      } catch (_) {}
    }

    return AppBootstrapData(
      restaurants: restaurants,
      currentUser: currentUser,
      workspace: workspace,
      themeMode: themeMode,
      defaultDietaryTags: defaultTags,
    );
  }

  // ---------------------------------------------------------------------------
  // Auth (SQLite `users` + PBKDF2-HMAC-SHA256)
  // ---------------------------------------------------------------------------

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  }) async {
    final validationError = PasswordHasher.validateRegistration(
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
    final cleanPhone = phone.replaceAll(RegExp(r'[\s\-]'), '');
    final existing = await _db.query(
      'users',
      where: 'email = ? OR phone = ?',
      whereArgs: [cleanEmail, cleanPhone],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final row = existing.first;
      if (row['email'] == cleanEmail) {
        return const AuthResult.failure('Email này đã được đăng ký.');
      }
      return const AuthResult.failure('Số điện thoại này đã được đăng ký.');
    }

    final now = DateTime.now();
    final userId = 'usr_${now.millisecondsSinceEpoch}';
    final passwordHash = hasher.hashPassword(password);

    await _db.transaction((txn) async {
      await txn.insert('users', {
        'id': userId,
        'full_name': fullName.trim(),
        'email': cleanEmail,
        'phone': cleanPhone,
        'password_hash': passwordHash,
        'created_at': now.toIso8601String(),
      });
      await AppDatabase.seedUserDefaultsTxn(txn, userId: userId, now: now);
      await txn.insert(
        'app_settings',
        {'key': _kCurrentUserId, 'value': userId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    return AuthResult.success(
      UserAccount(
        id: userId,
        fullName: fullName.trim(),
        email: cleanEmail,
        phone: cleanPhone,
        createdAt: now,
      ),
    );
  }

  Future<AuthResult> login({
    required String identifier,
    required String password,
  }) async {
    final cleanId = identifier.trim().toLowerCase();
    final cleanPhone = identifier.replaceAll(RegExp(r'[\s\-]'), '');
    if (cleanId.isEmpty || password.isEmpty) {
      return const AuthResult.failure(
        'Vui lòng nhập Email / SĐT và mật khẩu.',
      );
    }

    final rows = await _db.query(
      'users',
      where: 'email = ? OR phone = ?',
      whereArgs: [cleanId, cleanPhone],
      limit: 1,
    );
    if (rows.isEmpty) {
      return const AuthResult.failure(
        'Tài khoản không tồn tại. Hãy kiểm tra lại hoặc đăng ký mới.',
      );
    }

    final row = rows.first;
    final storedHash = row['password_hash'] as String;
    if (!hasher.verifyPassword(password, storedHash)) {
      return const AuthResult.failure('Mật khẩu không chính xác.');
    }

    final user = _userFromRow(row);
    await _setSetting(_kCurrentUserId, user.id);
    return AuthResult.success(user);
  }

  Future<void> logout() async {
    await _db.delete(
      'app_settings',
      where: 'key = ?',
      whereArgs: [_kCurrentUserId],
    );
  }

  Future<UserAccount?> findUserById(String userId) async {
    final rows = await _db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _userFromRow(rows.first);
  }

  UserAccount _userFromRow(Map<String, Object?> row) {
    return UserAccount(
      id: row['id'] as String,
      fullName: row['full_name'] as String,
      email: row['email'] as String,
      phone: row['phone'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  // ---------------------------------------------------------------------------
  // Catalog (SQLite `restaurants` + `menu_items`)
  // ---------------------------------------------------------------------------

  Future<List<Restaurant>> loadRestaurants() async {
    final resRows = await _db.query('restaurants');
    final menuRows = await _db.query('menu_items');

    final menuByRes = <String, List<MenuItem>>{};
    for (final row in menuRows) {
      final resId = row['restaurant_id'] as String;
      final tagNames =
          (jsonDecode(row['dietary_tags_json'] as String) as List<dynamic>)
              .map((e) => e.toString());
      final tags = tagNames
          .map((n) => DietaryTag.values.where((t) => t.name == n).firstOrNull)
          .whereType<DietaryTag>()
          .toSet();

      menuByRes.putIfAbsent(resId, () => []).add(
            MenuItem(
              id: row['id'] as String,
              restaurantId: resId,
              name: row['name'] as String,
              description: row['description'] as String,
              emoji: row['emoji'] as String,
              priceVnd: (row['price_vnd'] as num).toInt(),
              prepMinutes: (row['prep_minutes'] as num).toInt(),
              dietaryTags: tags,
              calories: (row['calories'] as num).toInt(),
              isSignature: (row['is_signature'] as num).toInt() == 1,
            ),
          );
    }

    return resRows.map((row) {
      final id = row['id'] as String;
      final tagNames =
          (jsonDecode(row['tags_json'] as String) as List<dynamic>)
              .map((e) => e.toString());
      final tags = tagNames
          .map((n) => DietaryTag.values.where((t) => t.name == n).firstOrNull)
          .whereType<DietaryTag>()
          .toSet();

      return Restaurant(
        id: id,
        name: row['name'] as String,
        category: row['category'] as String,
        district: row['district'] as String,
        emoji: row['emoji'] as String,
        rating: (row['rating'] as num).toDouble(),
        distanceKm: (row['distance_km'] as num).toDouble(),
        reviewCount: (row['review_count'] as num).toInt(),
        baseEtaMinutes: (row['base_eta_minutes'] as num).toInt(),
        tags: tags,
        supportsPickup: (row['supports_pickup'] as num).toInt() == 1,
        accentColorValue: (row['accent_color_value'] as num).toInt(),
        menu: menuByRes[id] ?? const [],
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // User Workspace Loader
  // ---------------------------------------------------------------------------

  Future<UserWorkspaceSnapshot> loadUserWorkspace(String userId) async {
    final cart = await loadCart(userId);
    final orders = await loadOrders(userId);
    final vouchers = await loadVouchers(userId);
    final addresses = await loadAddresses(userId);
    final stats = await getUserSpendingStats(userId);

    return UserWorkspaceSnapshot(
      cart: cart,
      orders: orders,
      vouchers: vouchers,
      selectedAddress: addresses.selected,
      savedAddresses: addresses.all,
      stats: stats,
    );
  }

  // ---------------------------------------------------------------------------
  // Addresses (SQLite `delivery_addresses`)
  // ---------------------------------------------------------------------------

  Future<({DeliveryAddress selected, List<DeliveryAddress> all})> loadAddresses(
    String userId,
  ) async {
    final rows = await _db.query(
      'delivery_addresses',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'sort_order ASC',
    );
    if (rows.isEmpty) {
      return (
        selected: DeliveryAddress.defaultHome,
        all: DeliveryAddress.presets,
      );
    }

    DeliveryAddress? selected;
    final list = <DeliveryAddress>[];
    for (final row in rows) {
      final addr = DeliveryAddress(
        id: row['id'] as String,
        label: row['label'] as String,
        fullAddress: row['full_address'] as String,
        district: row['district'] as String,
        lat: (row['lat'] as num).toDouble(),
        lng: (row['lng'] as num).toDouble(),
        note: row['note'] as String?,
      );
      list.add(addr);
      if ((row['is_selected'] as num).toInt() == 1) {
        selected = addr;
      }
    }
    return (selected: selected ?? list.first, all: list);
  }

  Future<void> selectAddress(String userId, String addressId) async {
    await _db.transaction((txn) async {
      await txn.update(
        'delivery_addresses',
        {'is_selected': 0},
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      await txn.update(
        'delivery_addresses',
        {'is_selected': 1},
        where: 'user_id = ? AND id = ?',
        whereArgs: [userId, addressId],
      );
    });
  }

  Future<void> insertCustomAddress(
    String userId,
    DeliveryAddress address,
  ) async {
    await _db.transaction((txn) async {
      await txn.update(
        'delivery_addresses',
        {'is_selected': 0},
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      await txn.insert(
        'delivery_addresses',
        {
          'id': address.id,
          'user_id': userId,
          'label': address.label,
          'full_address': address.fullAddress,
          'district': address.district,
          'lat': address.lat,
          'lng': address.lng,
          'note': address.note,
          'is_selected': 1,
          'sort_order': -DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Vouchers (SQLite `vouchers`)
  // ---------------------------------------------------------------------------

  Future<List<Voucher>> loadVouchers(String userId) async {
    final rows = await _db.query(
      'vouchers',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_compensation DESC, is_used ASC, min_order_vnd ASC',
    );
    return rows.map((row) {
      return Voucher(
        id: row['id'] as String,
        code: row['code'] as String,
        title: row['title'] as String,
        description: row['description'] as String,
        category: VoucherCategory.values.byName(row['category'] as String),
        minOrderVnd: (row['min_order_vnd'] as num).toInt(),
        flatDiscountVnd: (row['flat_discount_vnd'] as num?)?.toInt(),
        percentOff: (row['percent_off'] as num?)?.toInt(),
        maxDiscountVnd: (row['max_discount_vnd'] as num?)?.toInt(),
        stackable: (row['stackable'] as num).toInt() == 1,
        restaurantId: row['restaurant_id'] as String?,
        expiresAt: DateTime.parse(row['expires_at'] as String),
        isUsed: (row['is_used'] as num).toInt() == 1,
        isCompensation: (row['is_compensation'] as num).toInt() == 1,
      );
    }).toList();
  }

  Future<void> upsertVoucher(String userId, Voucher v) async {
    await _db.insert(
      'vouchers',
      {
        'id': v.id,
        'user_id': userId,
        'code': v.code,
        'title': v.title,
        'description': v.description,
        'category': v.category.name,
        'min_order_vnd': v.minOrderVnd,
        'flat_discount_vnd': v.flatDiscountVnd,
        'percent_off': v.percentOff,
        'max_discount_vnd': v.maxDiscountVnd,
        'stackable': v.stackable ? 1 : 0,
        'restaurant_id': v.restaurantId,
        'expires_at': v.expiresAt.toIso8601String(),
        'is_used': v.isUsed ? 1 : 0,
        'is_compensation': v.isCompensation ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> markVouchersUsed(String userId, List<String> voucherIds) async {
    if (voucherIds.isEmpty) return;
    await _db.transaction((txn) async {
      for (final id in voucherIds) {
        await txn.update(
          'vouchers',
          {'is_used': 1},
          where: 'user_id = ? AND id = ?',
          whereArgs: [userId, id],
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Cart (SQLite `cart_sessions` + `cart_items`)
  // ---------------------------------------------------------------------------

  Future<CartState> loadCart(String userId) async {
    final sessionRows = await _db.query(
      'cart_sessions',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (sessionRows.isEmpty) return const CartState();

    final s = sessionRows.first;
    final itemRows = await _db.query(
      'cart_items',
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    final items = itemRows.map((r) {
      return CartItem(
        id: r['id'] as String,
        restaurantId: r['restaurant_id'] as String,
        menuItemId: r['menu_item_id'] as String,
        name: r['name'] as String,
        unitPriceVnd: (r['unit_price_vnd'] as num).toInt(),
        quantity: (r['quantity'] as num).toInt(),
        memberName: r['member_name'] as String,
        note: r['note'] as String?,
      );
    }).toList();

    final members =
        (jsonDecode(s['members_json'] as String) as List<dynamic>)
            .map((e) => e.toString())
            .toList();
    final roomName = s['group_room_name'] as String?;
    final inviteCode = s['group_invite_code'] as String?;

    return CartState(
      restaurantId: s['restaurant_id'] as String?,
      items: items,
      deliveryMode: DeliveryMode.values.firstWhere(
        (m) => m.name == s['delivery_mode'],
        orElse: () => DeliveryMode.standard,
      ),
      splitDeliveryEqually: (s['split_delivery_equally'] as num).toInt() == 1,
      members: members.isEmpty ? const ['Tôi', 'Minh', 'Linh'] : members,
      activeMember: s['active_member'] as String? ?? 'Tôi',
      paymentMethod: PaymentMethod.values.firstWhere(
        (m) => m.name == s['payment_method'],
        orElse: () => PaymentMethod.vietQrBank,
      ),
      selectedBankCode: s['selected_bank_code'] as String? ?? 'VCB',
      hybridBankAmountVnd: (s['hybrid_bank_amount_vnd'] as num?)?.toInt(),
      groupRoom: (roomName != null && inviteCode != null)
          ? GroupRoomInfo(roomName: roomName, inviteCode: inviteCode)
          : null,
    );
  }

  Future<void> saveCart(String userId, CartState cart) async {
    await _db.transaction((txn) async {
      await txn.insert(
        'cart_sessions',
        {
          'user_id': userId,
          'restaurant_id': cart.restaurantId,
          'delivery_mode': cart.deliveryMode.name,
          'split_delivery_equally': cart.splitDeliveryEqually ? 1 : 0,
          'members_json': jsonEncode(cart.members),
          'active_member': cart.activeMember,
          'payment_method': cart.paymentMethod.name,
          'selected_bank_code': cart.selectedBankCode,
          'hybrid_bank_amount_vnd': cart.hybridBankAmountVnd,
          'group_room_name': cart.groupRoom?.roomName,
          'group_invite_code': cart.groupRoom?.inviteCode,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        'cart_items',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      for (final item in cart.items) {
        await txn.insert('cart_items', {
          'id': item.id,
          'user_id': userId,
          'restaurant_id': item.restaurantId,
          'menu_item_id': item.menuItemId,
          'name': item.name,
          'unit_price_vnd': item.unitPriceVnd,
          'quantity': item.quantity,
          'member_name': item.memberName,
          'note': item.note,
        });
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Orders (SQLite `orders`, `order_items`, `order_member_splits`, `order_issue_reports`)
  // ---------------------------------------------------------------------------

  Future<List<FoodOrder>> loadOrders(String userId) async {
    final orderRows = await _db.query(
      'orders',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    if (orderRows.isEmpty) return const [];

    final orders = <FoodOrder>[];
    for (final row in orderRows) {
      final orderId = row['id'] as String;
      final itemRows = await _db.query(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );
      final splitRows = await _db.query(
        'order_member_splits',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );
      final reportRows = await _db.query(
        'order_issue_reports',
        where: 'order_id = ?',
        whereArgs: [orderId],
        limit: 1,
      );

      final items = itemRows.map((r) {
        return CartItem(
          id: r['item_id'] as String,
          restaurantId: r['restaurant_id'] as String,
          menuItemId: r['menu_item_id'] as String,
          name: r['name'] as String,
          unitPriceVnd: (r['unit_price_vnd'] as num).toInt(),
          quantity: (r['quantity'] as num).toInt(),
          memberName: r['member_name'] as String,
          note: r['note'] as String?,
        );
      }).toList();

      final splits = splitRows.map((r) {
        return OrderMemberSplit(
          memberName: r['member_name'] as String,
          itemCount: (r['item_count'] as num).toInt(),
          foodSubtotalVnd: (r['food_subtotal_vnd'] as num).toInt(),
          deliveryShareVnd: (r['delivery_share_vnd'] as num).toInt(),
          discountShareVnd: (r['discount_share_vnd'] as num).toInt(),
          netPayableVnd: (r['net_payable_vnd'] as num).toInt(),
          isPaid: (r['is_paid'] as num).toInt() == 1,
        );
      }).toList();

      OrderIssueReport? issueReport;
      if (reportRows.isNotEmpty) {
        final rr = reportRows.first;
        issueReport = OrderIssueReport(
          type: IssueType.values.byName(rr['issue_type'] as String),
          note: rr['note'] as String,
          reportedAt: DateTime.parse(rr['reported_at'] as String),
          issuedVoucherCode: rr['issued_voucher_code'] as String,
          compensationVnd: (rr['compensation_vnd'] as num).toInt(),
        );
      }

      orders.add(
        FoodOrder(
          id: orderId,
          restaurantId: row['restaurant_id'] as String,
          restaurantName: row['restaurant_name'] as String,
          createdAt: DateTime.parse(row['created_at'] as String),
          packedAt: row['packed_at'] != null
              ? DateTime.parse(row['packed_at'] as String)
              : null,
          deliveryMode:
              DeliveryMode.values.byName(row['delivery_mode'] as String),
          status: OrderStatus.values.byName(row['status'] as String),
          batching: BatchingInfo(
            extraStopsCount: (row['batch_extra_stops'] as num).toInt(),
            addedMinutes: (row['batch_added_minutes'] as num).toInt(),
            stopDetourMeters: (row['batch_detour_meters'] as num?)?.toInt(),
            summaryVi: row['batch_summary_vi'] as String,
          ),
          items: items,
          foodSubtotalVnd: (row['food_subtotal_vnd'] as num).toInt(),
          shippingFeeVnd: (row['shipping_fee_vnd'] as num).toInt(),
          priorityFeeVnd: (row['priority_fee_vnd'] as num).toInt(),
          surchargeVnd: (row['surcharge_vnd'] as num).toInt(),
          discountVnd: (row['discount_vnd'] as num).toInt(),
          grandTotalVnd: (row['grand_total_vnd'] as num).toInt(),
          etaMinutes: (row['eta_minutes'] as num).toInt(),
          appliedVoucherCodes: (jsonDecode(
            row['applied_voucher_codes_json'] as String,
          ) as List<dynamic>)
              .map((e) => e.toString())
              .toList(),
          payment: PaymentInfo(
            method: PaymentMethod.values.firstWhere(
              (m) => m.name == row['payment_method'],
              orElse: () => PaymentMethod.cash,
            ),
            isPaid: (row['payment_is_paid'] as num).toInt() == 1,
            bankCode: row['payment_bank_code'] as String?,
            bankName: row['payment_bank_name'] as String?,
            transferReference: row['payment_transfer_ref'] as String?,
            bankAmountVnd: (row['payment_bank_amount_vnd'] as num?)?.toInt(),
            cashAmountVnd: (row['payment_cash_amount_vnd'] as num?)?.toInt(),
            paidAt: row['payment_paid_at'] != null
                ? DateTime.parse(row['payment_paid_at'] as String)
                : null,
          ),
          deliveryAddress: DeliveryAddress.fromJson(
            jsonDecode(row['delivery_address_json'] as String)
                as Map<String, dynamic>,
          ),
          groupRoomName: row['group_room_name'] as String?,
          groupInviteCode: row['group_invite_code'] as String?,
          memberSplits: splits,
          surchargeReason: row['surcharge_reason'] as String?,
          issueReport: issueReport,
        ),
      );
    }

    return orders;
  }

  Future<void> insertOrder(String userId, FoodOrder order) async {
    await _db.transaction((txn) async {
      await txn.insert('orders', {
        'id': order.id,
        'user_id': userId,
        'restaurant_id': order.restaurantId,
        'restaurant_name': order.restaurantName,
        'created_at': order.createdAt.toIso8601String(),
        'packed_at': order.packedAt?.toIso8601String(),
        'delivery_mode': order.deliveryMode.name,
        'status': order.status.name,
        'batch_extra_stops': order.batching.extraStopsCount,
        'batch_added_minutes': order.batching.addedMinutes,
        'batch_detour_meters': order.batching.stopDetourMeters,
        'batch_summary_vi': order.batching.summaryVi,
        'food_subtotal_vnd': order.foodSubtotalVnd,
        'shipping_fee_vnd': order.shippingFeeVnd,
        'priority_fee_vnd': order.priorityFeeVnd,
        'surcharge_vnd': order.surchargeVnd,
        'discount_vnd': order.discountVnd,
        'grand_total_vnd': order.grandTotalVnd,
        'eta_minutes': order.etaMinutes,
        'applied_voucher_codes_json': jsonEncode(order.appliedVoucherCodes),
        'payment_method': order.payment.method.name,
        'payment_is_paid': order.payment.isPaid ? 1 : 0,
        'payment_bank_code': order.payment.bankCode,
        'payment_bank_name': order.payment.bankName,
        'payment_transfer_ref': order.payment.transferReference,
        'payment_bank_amount_vnd': order.payment.bankAmountVnd,
        'payment_cash_amount_vnd': order.payment.cashAmountVnd,
        'payment_paid_at': order.payment.paidAt?.toIso8601String(),
        'delivery_address_json': jsonEncode(order.deliveryAddress.toJson()),
        'group_room_name': order.groupRoomName,
        'group_invite_code': order.groupInviteCode,
        'surcharge_reason': order.surchargeReason,
      });

      for (final item in order.items) {
        await txn.insert('order_items', {
          'order_id': order.id,
          'item_id': item.id,
          'restaurant_id': item.restaurantId,
          'menu_item_id': item.menuItemId,
          'name': item.name,
          'unit_price_vnd': item.unitPriceVnd,
          'quantity': item.quantity,
          'member_name': item.memberName,
          'note': item.note,
        });
      }

      for (final split in order.memberSplits) {
        await txn.insert('order_member_splits', {
          'order_id': order.id,
          'member_name': split.memberName,
          'item_count': split.itemCount,
          'food_subtotal_vnd': split.foodSubtotalVnd,
          'delivery_share_vnd': split.deliveryShareVnd,
          'discount_share_vnd': split.discountShareVnd,
          'net_payable_vnd': split.netPayableVnd,
          'is_paid': split.isPaid ? 1 : 0,
        });
      }
    });
  }

  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    DateTime? packedAt,
  }) async {
    await _db.update(
      'orders',
      {
        'status': status.name,
        if (packedAt != null) 'packed_at': packedAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<void> insertOrderIssueReport(
    String orderId,
    OrderIssueReport report,
  ) async {
    await _db.insert(
      'order_issue_reports',
      {
        'order_id': orderId,
        'issue_type': report.type.name,
        'note': report.note,
        'reported_at': report.reportedAt.toIso8601String(),
        'issued_voucher_code': report.issuedVoucherCode,
        'compensation_vnd': report.compensationVnd,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateOrderMemberPaid({
    required String orderId,
    required String memberName,
    required bool isPaid,
  }) async {
    await _db.update(
      'order_member_splits',
      {'is_paid': isPaid ? 1 : 0},
      where: 'order_id = ? AND member_name = ?',
      whereArgs: [orderId, memberName],
    );
  }

  /// SQL aggregation query for Profile spending & savings summary.
  Future<UserSpendingStats> getUserSpendingStats(String userId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT
        COUNT(*) AS total_orders,
        COALESCE(SUM(grand_total_vnd), 0) AS total_spent,
        COALESCE(SUM(discount_vnd), 0) AS total_saved
      FROM orders
      WHERE user_id = ?
      ''',
      [userId],
    );
    if (rows.isEmpty) return UserSpendingStats.empty;
    final row = rows.first;
    return UserSpendingStats(
      totalOrders: (row['total_orders'] as num?)?.toInt() ?? 0,
      totalSpentVnd: (row['total_spent'] as num?)?.toInt() ?? 0,
      totalSavedVnd: (row['total_saved'] as num?)?.toInt() ?? 0,
    );
  }

  // ---------------------------------------------------------------------------
  // App Settings (SQLite `app_settings`)
  // ---------------------------------------------------------------------------

  Future<void> saveThemeMode(ThemeMode mode) =>
      _setSetting(_kThemeMode, mode.name);

  Future<void> saveDefaultDietaryTags(Set<DietaryTag> tags) => _setSetting(
        _kDefaultDietary,
        jsonEncode(tags.map((e) => e.name).toList()),
      );

  Future<String?> _getSetting(String key) async {
    final rows = await _db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> _setSetting(String key, String value) async {
    await _db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

