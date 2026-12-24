import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/models/address.dart';
import '../domain/services/password_hasher.dart';
import 'seed_catalog.dart';

/// Relational SQLite database manager for BếpNhanh (12 normalized tables).
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const String dbName = 'bepnhanh_v1.db';
  static const int dbVersion = 1;

  static const String demoUserId = 'usr_demo';
  static const String demoEmail = 'demo@bepnhanh.vn';
  static const String demoPhone = '0901234567';
  static const String demoPasswordHint = '123456';

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? customPath,
    PasswordHasher hasher = const PasswordHasher(),
  }) async {
    final dbPath = customPath ??
        p.join(await (factory?.getDatabasesPath() ?? getDatabasesPath()), dbName);

    Future<void> onConfigure(Database database) async {
      await database.execute('PRAGMA foreign_keys = ON');
    }

    Future<void> onCreate(Database database, int version) async {
      await _createSchema(database);
      await _seedInitialData(database, hasher);
    }

    final isInMemory = customPath == inMemoryDatabasePath;
    final database = factory != null
        ? await factory.openDatabase(
            dbPath,
            options: OpenDatabaseOptions(
              version: dbVersion,
              singleInstance: !isInMemory,
              onConfigure: onConfigure,
              onCreate: onCreate,
            ),
          )
        : await openDatabase(
            dbPath,
            version: dbVersion,
            singleInstance: !isInMemory,
            onConfigure: onConfigure,
            onCreate: onCreate,
          );

    return AppDatabase._(database);
  }

  Future<void> close() => db.close();

  static Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        phone TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE restaurants (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        district TEXT NOT NULL,
        emoji TEXT NOT NULL,
        rating REAL NOT NULL,
        distance_km REAL NOT NULL,
        review_count INTEGER NOT NULL,
        base_eta_minutes INTEGER NOT NULL,
        tags_json TEXT NOT NULL,
        supports_pickup INTEGER NOT NULL,
        accent_color_value INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE menu_items (
        id TEXT PRIMARY KEY,
        restaurant_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT NOT NULL,
        emoji TEXT NOT NULL,
        price_vnd INTEGER NOT NULL,
        prep_minutes INTEGER NOT NULL,
        dietary_tags_json TEXT NOT NULL,
        calories INTEGER NOT NULL,
        is_signature INTEGER NOT NULL,
        FOREIGN KEY (restaurant_id) REFERENCES restaurants(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE delivery_addresses (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        label TEXT NOT NULL,
        full_address TEXT NOT NULL,
        district TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        note TEXT,
        is_selected INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE vouchers (
        id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        code TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        min_order_vnd INTEGER NOT NULL,
        flat_discount_vnd INTEGER,
        percent_off INTEGER,
        max_discount_vnd INTEGER,
        stackable INTEGER NOT NULL,
        restaurant_id TEXT,
        expires_at TEXT NOT NULL,
        is_used INTEGER NOT NULL DEFAULT 0,
        is_compensation INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id, user_id),
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE cart_sessions (
        user_id TEXT PRIMARY KEY,
        restaurant_id TEXT,
        delivery_mode TEXT NOT NULL,
        split_delivery_equally INTEGER NOT NULL DEFAULT 0,
        members_json TEXT NOT NULL,
        active_member TEXT NOT NULL,
        payment_method TEXT NOT NULL,
        selected_bank_code TEXT NOT NULL,
        hybrid_bank_amount_vnd INTEGER,
        group_room_name TEXT,
        group_invite_code TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE cart_items (
        id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        restaurant_id TEXT NOT NULL,
        menu_item_id TEXT NOT NULL,
        name TEXT NOT NULL,
        unit_price_vnd INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        member_name TEXT NOT NULL,
        note TEXT,
        PRIMARY KEY (id, user_id),
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        restaurant_id TEXT NOT NULL,
        restaurant_name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        packed_at TEXT,
        delivery_mode TEXT NOT NULL,
        status TEXT NOT NULL,
        batch_extra_stops INTEGER NOT NULL,
        batch_added_minutes INTEGER NOT NULL,
        batch_detour_meters INTEGER,
        batch_summary_vi TEXT NOT NULL,
        food_subtotal_vnd INTEGER NOT NULL,
        shipping_fee_vnd INTEGER NOT NULL,
        priority_fee_vnd INTEGER NOT NULL,
        surcharge_vnd INTEGER NOT NULL,
        discount_vnd INTEGER NOT NULL,
        grand_total_vnd INTEGER NOT NULL,
        eta_minutes INTEGER NOT NULL,
        applied_voucher_codes_json TEXT NOT NULL,
        payment_method TEXT NOT NULL,
        payment_is_paid INTEGER NOT NULL,
        payment_bank_code TEXT,
        payment_bank_name TEXT,
        payment_transfer_ref TEXT,
        payment_bank_amount_vnd INTEGER,
        payment_cash_amount_vnd INTEGER,
        payment_paid_at TEXT,
        delivery_address_json TEXT NOT NULL,
        group_room_name TEXT,
        group_invite_code TEXT,
        surcharge_reason TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id TEXT NOT NULL,
        item_id TEXT NOT NULL,
        restaurant_id TEXT NOT NULL,
        menu_item_id TEXT NOT NULL,
        name TEXT NOT NULL,
        unit_price_vnd INTEGER NOT NULL,
        quantity INTEGER NOT NULL,
        member_name TEXT NOT NULL,
        note TEXT,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE order_member_splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_id TEXT NOT NULL,
        member_name TEXT NOT NULL,
        item_count INTEGER NOT NULL,
        food_subtotal_vnd INTEGER NOT NULL,
        delivery_share_vnd INTEGER NOT NULL,
        discount_share_vnd INTEGER NOT NULL,
        net_payable_vnd INTEGER NOT NULL,
        is_paid INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE order_issue_reports (
        order_id TEXT PRIMARY KEY,
        issue_type TEXT NOT NULL,
        note TEXT NOT NULL,
        reported_at TEXT NOT NULL,
        issued_voucher_code TEXT NOT NULL,
        compensation_vnd INTEGER NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_menu_items_restaurant ON menu_items(restaurant_id)',
    );
    await db.execute(
      'CREATE INDEX idx_addresses_user ON delivery_addresses(user_id)',
    );
    await db.execute(
      'CREATE INDEX idx_vouchers_user ON vouchers(user_id)',
    );
    await db.execute(
      'CREATE INDEX idx_orders_user_created ON orders(user_id, created_at DESC)',
    );
  }

  static Future<void> _seedInitialData(
    Database db,
    PasswordHasher hasher,
  ) async {
    final now = DateTime.now();

    await db.transaction((txn) async {
      // 1. Seed Restaurants & Menu Items.
      for (final r in SeedCatalog.restaurants) {
        await txn.insert('restaurants', {
          'id': r.id,
          'name': r.name,
          'category': r.category,
          'district': r.district,
          'emoji': r.emoji,
          'rating': r.rating,
          'distance_km': r.distanceKm,
          'review_count': r.reviewCount,
          'base_eta_minutes': r.baseEtaMinutes,
          'tags_json': jsonEncode(r.tags.map((e) => e.name).toList()),
          'supports_pickup': r.supportsPickup ? 1 : 0,
          'accent_color_value': r.accentColorValue,
        });
        for (final item in r.menu) {
          await txn.insert('menu_items', {
            'id': item.id,
            'restaurant_id': r.id,
            'name': item.name,
            'description': item.description,
            'emoji': item.emoji,
            'price_vnd': item.priceVnd,
            'prep_minutes': item.prepMinutes,
            'dietary_tags_json':
                jsonEncode(item.dietaryTags.map((e) => e.name).toList()),
            'calories': item.calories,
            'is_signature': item.isSignature ? 1 : 0,
          });
        }
      }

      // 2. Seed Demo Account (hashed via PBKDF2-HMAC-SHA256) + starter data.
      await txn.insert('users', {
        'id': demoUserId,
        'full_name': 'Nguyễn Minh Demo',
        'email': demoEmail,
        'phone': demoPhone,
        'password_hash': hasher.hashPassword(demoPasswordHint),
        'created_at': now.toIso8601String(),
      });
      await seedUserDefaultsTxn(txn, userId: demoUserId, now: now);
    });
  }

  /// Seeds default Saigon delivery addresses and starter vouchers for a user.
  static Future<void> seedUserDefaultsTxn(
    DatabaseExecutor txn, {
    required String userId,
    required DateTime now,
  }) async {
    for (var i = 0; i < DeliveryAddress.presets.length; i++) {
      final addr = DeliveryAddress.presets[i];
      await txn.insert('delivery_addresses', {
        'id': '${userId}_${addr.id}',
        'user_id': userId,
        'label': addr.label,
        'full_address': addr.fullAddress,
        'district': addr.district,
        'lat': addr.lat,
        'lng': addr.lng,
        'note': addr.note,
        'is_selected': i == 0 ? 1 : 0,
        'sort_order': i,
      });
    }

    for (final v in SeedCatalog.starterVouchers(now)) {
      await txn.insert('vouchers', {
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
      });
    }
  }
}
