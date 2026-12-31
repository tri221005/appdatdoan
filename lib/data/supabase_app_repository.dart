import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models/address.dart';
import '../domain/models/cart.dart';
import '../domain/models/group_order.dart';
import '../domain/models/order.dart';
import '../domain/models/payment.dart';
import '../domain/models/restaurant.dart';
import '../domain/models/user_account.dart';
import '../domain/models/voucher.dart';
import '../domain/services/auth_validator.dart';
import 'app_repository.dart';
import 'supabase_config.dart';

/// Supabase-backed implementation of [AppRepository] using Supabase Auth,
/// PostgREST, and PostgreSQL RLS/RPCs.
class SupabaseAppRepository implements AppRepository {
  SupabaseAppRepository(this._client);

  final SupabaseClient _client;
  Future<void> _cartWriteQueue = Future<void>.value();

  @override
  Future<AppBootstrapData> loadBootstrapData() async {
    final restaurants = await loadRestaurants();
    if (restaurants.isEmpty) {
      throw const CatalogNotSeededException();
    }

    final authUser = _client.auth.currentUser;
    if (authUser == null) {
      return AppBootstrapData(
        restaurants: restaurants,
        currentUser: null,
        workspace: UserWorkspaceSnapshot.empty,
        themeMode: ThemeMode.system,
        defaultDietaryTags: const {},
      );
    }

    final profileData = await _loadOrEnsureProfile(authUser);
    final workspace = await loadUserWorkspace(
      authUser.id,
      profileRow: profileData.row,
    );

    return AppBootstrapData(
      restaurants: restaurants,
      currentUser: profileData.user,
      workspace: workspace,
      themeMode: workspace.themeMode,
      defaultDietaryTags: workspace.defaultDietaryTags,
    );
  }

  // ---------------------------------------------------------------------------
  // Auth (Supabase Auth + `profiles` + `resolve_email_by_phone` RPC)
  // ---------------------------------------------------------------------------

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

    try {
      final availability = await _client.rpc<String>(
        'check_registration_availability',
        params: {'p_email': cleanEmail, 'p_phone': cleanPhone},
      );
      if (availability == 'email_taken') {
        return const AuthResult.failure('Email này đã được đăng ký.');
      }
      if (availability == 'phone_taken') {
        return const AuthResult.failure('Số điện thoại này đã được đăng ký.');
      }

      final response = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {
          'full_name': fullName.trim(),
          'phone': cleanPhone,
        },
      );

      final authUser = response.user;
      if (authUser == null) {
        return const AuthResult.failure('Không thể tạo tài khoản lúc này.');
      }

      if (response.session == null) {
        return const AuthResult.failure(
          'Tài khoản đã được tạo nhưng Supabase đang bật xác thực Email. '
          'Hãy kiểm tra hộp thư hoặc tắt "Confirm email" trong Supabase Auth.',
        );
      }

      final profileData = await _loadOrEnsureProfile(
        authUser,
        fallbackFullName: fullName.trim(),
        fallbackPhone: cleanPhone,
      );
      return AuthResult.success(profileData.user);
    } on AuthException catch (e) {
      return AuthResult.failure(_translateAuthError(e.message));
    } on PostgrestException catch (e) {
      return AuthResult.failure('Lỗi dữ liệu Supabase: ${e.message}');
    } catch (e) {
      return AuthResult.failure('Không thể kết nối Supabase: $e');
    }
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

    try {
      var emailToUse = cleanId;
      if (!cleanId.contains('@')) {
        final resolved = await _client.rpc<String?>(
          'resolve_email_by_phone',
          params: {'p_phone': cleanPhone},
        );
        if (resolved == null || resolved.trim().isEmpty) {
          return const AuthResult.failure(
            'Tài khoản không tồn tại. Hãy kiểm tra lại hoặc đăng ký mới.',
          );
        }
        emailToUse = resolved.trim().toLowerCase();
      }

      final response = await _client.auth.signInWithPassword(
        email: emailToUse,
        password: password,
      );
      final authUser = response.user;
      if (authUser == null) {
        return const AuthResult.failure('Đăng nhập không thành công.');
      }

      final profileData = await _loadOrEnsureProfile(authUser);
      return AuthResult.success(profileData.user);
    } on AuthException catch (e) {
      return AuthResult.failure(_translateAuthError(e.message));
    } on PostgrestException catch (e) {
      return AuthResult.failure('Lỗi dữ liệu Supabase: ${e.message}');
    } catch (e) {
      return AuthResult.failure('Không thể kết nối Supabase: $e');
    }
  }

  @override
  Future<AuthResult> loginDemo() async {
    final loginResult = await login(
      identifier: SupabaseConfig.demoEmail,
      password: SupabaseConfig.demoPasswordHint,
    );
    if (loginResult.isSuccess) return loginResult;

    // Auto-create the demo user if it doesn't exist yet on the Supabase project.
    final registerResult = await register(
      fullName: SupabaseConfig.demoFullName,
      email: SupabaseConfig.demoEmail,
      phone: SupabaseConfig.demoPhone,
      password: SupabaseConfig.demoPasswordHint,
      confirmPassword: SupabaseConfig.demoPasswordHint,
    );
    if (registerResult.isSuccess) return registerResult;

    return loginResult;
  }

  @override
  Future<void> logout() async {
    await _client.auth.signOut();
  }

  Future<({UserAccount user, Map<String, dynamic> row})> _loadOrEnsureProfile(
    User authUser, {
    String? fallbackFullName,
    String? fallbackPhone,
  }) async {
    var row = await _client
        .from('profiles')
        .select()
        .eq('id', authUser.id)
        .maybeSingle();

    if (row == null) {
      final meta = authUser.userMetadata ?? const <String, dynamic>{};
      final email = (authUser.email ?? '').trim().toLowerCase();
      final fullName = fallbackFullName ??
          (meta['full_name'] as String?)?.trim() ??
          (email.isNotEmpty ? email.split('@').first : 'Người dùng BếpNhanh');
      final rawPhone = fallbackPhone ?? (meta['phone'] as String?) ?? '';
      final phone = AuthValidator.normalizePhone(rawPhone);

      row = await _client
          .from('profiles')
          .upsert({
            'id': authUser.id,
            'full_name': fullName,
            'email': email,
            'phone': phone.isEmpty ? null : phone,
          })
          .select()
          .single();
    }

    final user = UserAccount(
      id: row['id'] as String,
      fullName: row['full_name'] as String? ?? 'Người dùng BếpNhanh',
      email: row['email'] as String? ?? (authUser.email ?? ''),
      phone: row['phone'] as String? ?? '',
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );

    return (user: user, row: row);
  }

  String _translateAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email/SĐT hoặc mật khẩu không chính xác.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email chưa được xác nhận. Hãy kiểm tra hộp thư hoặc tắt "Confirm email" trên Supabase.';
    }
    if (lower.contains('user already registered')) {
      return 'Email này đã được đăng ký.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Thao tác quá nhanh, vui lòng thử lại sau ít phút.';
    }
    return raw;
  }

  // ---------------------------------------------------------------------------
  // Catalog (Supabase `restaurants` + `menu_items`)
  // ---------------------------------------------------------------------------

  @override
  Future<List<Restaurant>> loadRestaurants() async {
    final results = await Future.wait([
      _client.from('restaurants').select().order('id'),
      _client.from('menu_items').select().order('id'),
    ]);

    final resRows = (results[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final menuRows = (results[1] as List<dynamic>).cast<Map<String, dynamic>>();

    final menuByRes = <String, List<MenuItem>>{};
    for (final row in menuRows) {
      final resId = row['restaurant_id'] as String;
      final tags = _parseDietaryTags(row['dietary_tags']);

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
              isSignature: row['is_signature'] as bool? ?? false,
            ),
          );
    }

    return resRows.map((row) {
      final id = row['id'] as String;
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
        tags: _parseDietaryTags(row['tags']),
        supportsPickup: row['supports_pickup'] as bool? ?? true,
        accentColorValue: (row['accent_color_value'] as num).toInt(),
        menu: menuByRes[id] ?? const [],
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // User Workspace Loader
  // ---------------------------------------------------------------------------

  @override
  Future<UserWorkspaceSnapshot> loadUserWorkspace(
    String userId, {
    Map<String, dynamic>? profileRow,
  }) async {
    final results = await Future.wait<dynamic>([
      _loadCart(userId),
      _loadOrders(userId),
      _loadVouchers(userId),
      _loadAddresses(userId),
      if (profileRow == null)
        _client.from('profiles').select().eq('id', userId).maybeSingle(),
    ]);

    final cart = results[0] as CartState;
    final orders = results[1] as List<FoodOrder>;
    final vouchers = results[2] as List<Voucher>;
    final addresses =
        results[3] as ({DeliveryAddress selected, List<DeliveryAddress> all});
    final resolvedProfile =
        profileRow ?? (results.length > 4 ? results[4] as Map<String, dynamic>? : null);

    final stats = UserSpendingStats(
      totalOrders: orders.length,
      totalSpentVnd: orders.fold<int>(0, (sum, o) => sum + o.grandTotalVnd),
      totalSavedVnd: orders.fold<int>(0, (sum, o) => sum + o.discountVnd),
    );

    final themeRaw = resolvedProfile?['theme_mode'] as String?;
    final themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeRaw,
      orElse: () => ThemeMode.system,
    );
    final defaultDietaryTags =
        _parseDietaryTags(resolvedProfile?['default_dietary_tags']);

    return UserWorkspaceSnapshot(
      cart: cart,
      orders: orders,
      vouchers: vouchers,
      selectedAddress: addresses.selected,
      savedAddresses: addresses.all,
      stats: stats,
      themeMode: themeMode,
      defaultDietaryTags: defaultDietaryTags,
    );
  }

  // ---------------------------------------------------------------------------
  // Addresses (Supabase `delivery_addresses`)
  // ---------------------------------------------------------------------------

  Future<({DeliveryAddress selected, List<DeliveryAddress> all})>
      _loadAddresses(String userId) async {
    final rows = (await _client
            .from('delivery_addresses')
            .select()
            .eq('user_id', userId)
            .order('sort_order', ascending: true))
        as List<dynamic>;

    if (rows.isEmpty) {
      return (
        selected: DeliveryAddress.defaultHome,
        all: DeliveryAddress.presets,
      );
    }

    DeliveryAddress? selected;
    final list = <DeliveryAddress>[];
    for (final raw in rows) {
      final row = raw as Map<String, dynamic>;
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
      if (row['is_selected'] as bool? ?? false) {
        selected = addr;
      }
    }
    return (selected: selected ?? list.first, all: list);
  }

  @override
  Future<void> selectAddress(String userId, String addressId) async {
    await _client
        .from('delivery_addresses')
        .update({'is_selected': false})
        .eq('user_id', userId);
    await _client
        .from('delivery_addresses')
        .update({'is_selected': true})
        .eq('user_id', userId)
        .eq('id', addressId);
  }

  @override
  Future<void> insertCustomAddress(
    String userId,
    DeliveryAddress address,
  ) async {
    await _client
        .from('delivery_addresses')
        .update({'is_selected': false})
        .eq('user_id', userId);
    await _client.from('delivery_addresses').upsert({
      'id': address.id,
      'user_id': userId,
      'label': address.label,
      'full_address': address.fullAddress,
      'district': address.district,
      'lat': address.lat,
      'lng': address.lng,
      'note': address.note,
      'is_selected': true,
      'sort_order': -DateTime.now().millisecondsSinceEpoch,
    });
  }

  // ---------------------------------------------------------------------------
  // Vouchers (Supabase `vouchers`)
  // ---------------------------------------------------------------------------

  Future<List<Voucher>> _loadVouchers(String userId) async {
    final rows = (await _client
            .from('vouchers')
            .select()
            .eq('user_id', userId)
            .order('is_compensation', ascending: false)
            .order('is_used', ascending: true)
            .order('min_order_vnd', ascending: true))
        as List<dynamic>;

    return rows.map((raw) {
      final row = raw as Map<String, dynamic>;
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
        stackable: row['stackable'] as bool? ?? true,
        restaurantId: row['restaurant_id'] as String?,
        expiresAt: DateTime.parse(row['expires_at'] as String),
        isUsed: row['is_used'] as bool? ?? false,
        isCompensation: row['is_compensation'] as bool? ?? false,
      );
    }).toList();
  }

  @override
  Future<void> upsertVoucher(String userId, Voucher v) async {
    await _client.from('vouchers').upsert({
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
      'stackable': v.stackable,
      'restaurant_id': v.restaurantId,
      'expires_at': v.expiresAt.toIso8601String(),
      'is_used': v.isUsed,
      'is_compensation': v.isCompensation,
    });
  }

  @override
  Future<void> markVouchersUsed(String userId, List<String> voucherIds) async {
    if (voucherIds.isEmpty) return;
    await _client
        .from('vouchers')
        .update({'is_used': true})
        .eq('user_id', userId)
        .inFilter('id', voucherIds);
  }

  // ---------------------------------------------------------------------------
  // Cart (Supabase `cart_sessions` + `cart_items`)
  // ---------------------------------------------------------------------------

  Future<CartState> _loadCart(String userId) async {
    final results = await Future.wait<dynamic>([
      _client
          .from('cart_sessions')
          .select()
          .eq('user_id', userId)
          .maybeSingle(),
      _client.from('cart_items').select().eq('user_id', userId),
    ]);

    final s = results[0] as Map<String, dynamic>?;
    if (s == null) return const CartState();

    final itemRows = (results[1] as List<dynamic>).cast<Map<String, dynamic>>();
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

    final members = ((s['members'] as List<dynamic>?) ?? const <dynamic>[])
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
      splitDeliveryEqually: s['split_delivery_equally'] as bool? ?? false,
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

  @override
  Future<void> saveCart(String userId, CartState cart) {
    final next = _cartWriteQueue.then((_) => _writeCart(userId, cart));
    _cartWriteQueue = next.catchError((_) {});
    return next;
  }

  Future<void> _writeCart(String userId, CartState cart) async {
    await _client.from('cart_sessions').upsert({
      'user_id': userId,
      'restaurant_id': cart.restaurantId,
      'delivery_mode': cart.deliveryMode.name,
      'split_delivery_equally': cart.splitDeliveryEqually,
      'members': cart.members,
      'active_member': cart.activeMember,
      'payment_method': cart.paymentMethod.name,
      'selected_bank_code': cart.selectedBankCode,
      'hybrid_bank_amount_vnd': cart.hybridBankAmountVnd,
      'group_room_name': cart.groupRoom?.roomName,
      'group_invite_code': cart.groupRoom?.inviteCode,
    });

    await _client.from('cart_items').delete().eq('user_id', userId);
    if (cart.items.isNotEmpty) {
      await _client.from('cart_items').insert([
        for (final item in cart.items)
          {
            'id': item.id,
            'user_id': userId,
            'restaurant_id': item.restaurantId,
            'menu_item_id': item.menuItemId,
            'name': item.name,
            'unit_price_vnd': item.unitPriceVnd,
            'quantity': item.quantity,
            'member_name': item.memberName,
            'note': item.note,
          },
      ]);
    }
  }

  // ---------------------------------------------------------------------------
  // Orders (Supabase `orders`, `order_items`, `order_member_splits`, `order_issue_reports`)
  // ---------------------------------------------------------------------------

  Future<List<FoodOrder>> _loadOrders(String userId) async {
    final rows = (await _client
            .from('orders')
            .select(
              '*, order_items(*), order_member_splits(*), order_issue_reports(*)',
            )
            .eq('user_id', userId)
            .order('created_at', ascending: false))
        as List<dynamic>;

    return rows.map((raw) {
      final row = raw as Map<String, dynamic>;
      final itemRows =
          ((row['order_items'] as List<dynamic>?) ?? const <dynamic>[])
              .cast<Map<String, dynamic>>();
      final splitRows =
          ((row['order_member_splits'] as List<dynamic>?) ?? const <dynamic>[])
              .cast<Map<String, dynamic>>();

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
          isPaid: r['is_paid'] as bool? ?? false,
        );
      }).toList();

      final rawReport = row['order_issue_reports'];
      Map<String, dynamic>? reportRow;
      if (rawReport is Map<String, dynamic>) {
        reportRow = rawReport;
      } else if (rawReport is List && rawReport.isNotEmpty) {
        reportRow = rawReport.first as Map<String, dynamic>;
      }

      OrderIssueReport? issueReport;
      if (reportRow != null) {
        issueReport = OrderIssueReport(
          type: IssueType.values.byName(reportRow['issue_type'] as String),
          note: reportRow['note'] as String,
          reportedAt: DateTime.parse(reportRow['reported_at'] as String),
          issuedVoucherCode: reportRow['issued_voucher_code'] as String,
          compensationVnd: (reportRow['compensation_vnd'] as num).toInt(),
        );
      }

      return FoodOrder(
        id: row['id'] as String,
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
        appliedVoucherCodes:
            ((row['applied_voucher_codes'] as List<dynamic>?) ??
                    const <dynamic>[])
                .map((e) => e.toString())
                .toList(),
        payment: PaymentInfo(
          method: PaymentMethod.values.firstWhere(
            (m) => m.name == row['payment_method'],
            orElse: () => PaymentMethod.cash,
          ),
          isPaid: row['payment_is_paid'] as bool? ?? false,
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
          (row['delivery_address'] as Map<String, dynamic>?) ??
              const <String, dynamic>{},
        ),
        groupRoomName: row['group_room_name'] as String?,
        groupInviteCode: row['group_invite_code'] as String?,
        memberSplits: splits,
        surchargeReason: row['surcharge_reason'] as String?,
        issueReport: issueReport,
      );
    }).toList();
  }

  @override
  Future<void> insertOrder(String userId, FoodOrder order) async {
    await _client.from('orders').insert({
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
      'applied_voucher_codes': order.appliedVoucherCodes,
      'payment_method': order.payment.method.name,
      'payment_is_paid': order.payment.isPaid,
      'payment_bank_code': order.payment.bankCode,
      'payment_bank_name': order.payment.bankName,
      'payment_transfer_ref': order.payment.transferReference,
      'payment_bank_amount_vnd': order.payment.bankAmountVnd,
      'payment_cash_amount_vnd': order.payment.cashAmountVnd,
      'payment_paid_at': order.payment.paidAt?.toIso8601String(),
      'delivery_address': order.deliveryAddress.toJson(),
      'group_room_name': order.groupRoomName,
      'group_invite_code': order.groupInviteCode,
      'surcharge_reason': order.surchargeReason,
    });

    if (order.items.isNotEmpty) {
      await _client.from('order_items').insert([
        for (final item in order.items)
          {
            'order_id': order.id,
            'item_id': item.id,
            'restaurant_id': item.restaurantId,
            'menu_item_id': item.menuItemId,
            'name': item.name,
            'unit_price_vnd': item.unitPriceVnd,
            'quantity': item.quantity,
            'member_name': item.memberName,
            'note': item.note,
          },
      ]);
    }

    if (order.memberSplits.isNotEmpty) {
      await _client.from('order_member_splits').insert([
        for (final split in order.memberSplits)
          {
            'order_id': order.id,
            'member_name': split.memberName,
            'item_count': split.itemCount,
            'food_subtotal_vnd': split.foodSubtotalVnd,
            'delivery_share_vnd': split.deliveryShareVnd,
            'discount_share_vnd': split.discountShareVnd,
            'net_payable_vnd': split.netPayableVnd,
            'is_paid': split.isPaid,
          },
      ]);
    }
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    DateTime? packedAt,
  }) async {
    await _client.from('orders').update({
      'status': status.name,
      if (packedAt != null) 'packed_at': packedAt.toIso8601String(),
    }).eq('id', orderId);
  }

  @override
  Future<void> insertOrderIssueReport(
    String orderId,
    OrderIssueReport report,
  ) async {
    await _client.from('order_issue_reports').upsert({
      'order_id': orderId,
      'issue_type': report.type.name,
      'note': report.note,
      'reported_at': report.reportedAt.toIso8601String(),
      'issued_voucher_code': report.issuedVoucherCode,
      'compensation_vnd': report.compensationVnd,
    });
  }

  @override
  Future<void> updateOrderMemberPaid({
    required String orderId,
    required String memberName,
    required bool isPaid,
  }) async {
    await _client
        .from('order_member_splits')
        .update({'is_paid': isPaid})
        .eq('order_id', orderId)
        .eq('member_name', memberName);
  }

  // ---------------------------------------------------------------------------
  // User Preferences (Supabase `profiles`)
  // ---------------------------------------------------------------------------

  @override
  Future<void> saveThemeMode(String? userId, ThemeMode mode) async {
    if (userId == null) return;
    await _client
        .from('profiles')
        .update({'theme_mode': mode.name})
        .eq('id', userId);
  }

  @override
  Future<void> saveDefaultDietaryTags(
    String? userId,
    Set<DietaryTag> tags,
  ) async {
    if (userId == null) return;
    await _client.from('profiles').update({
      'default_dietary_tags': tags.map((e) => e.name).toList(),
    }).eq('id', userId);
  }

  Set<DietaryTag> _parseDietaryTags(dynamic raw) {
    if (raw is! List) return const {};
    final tags = <DietaryTag>{};
    for (final item in raw) {
      final match = DietaryTag.values
          .where((t) => t.name == item.toString())
          .firstOrNull;
      if (match != null) tags.add(match);
    }
    return tags;
  }
}
