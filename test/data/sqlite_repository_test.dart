import 'package:doan_app_dacdoan/data/app_database.dart';
import 'package:doan_app_dacdoan/data/app_repository.dart';
import 'package:doan_app_dacdoan/domain/models/address.dart';
import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/group_order.dart';
import 'package:doan_app_dacdoan/domain/models/order.dart';
import 'package:doan_app_dacdoan/domain/models/payment.dart';
import 'package:doan_app_dacdoan/domain/models/voucher.dart';
import 'package:doan_app_dacdoan/domain/services/password_hasher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const fastHasher = PasswordHasher(iterations: 100);

  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<(AppDatabase, AppRepository)> openTestRepo() async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
      hasher: fastHasher,
    );
    return (db, AppRepository(db, hasher: fastHasher));
  }

  group('PasswordHasher (PBKDF2-HMAC-SHA256)', () {
    test('salts every hash uniquely and verifies correctly', () {
      final hash1 = fastHasher.hashPassword('MatKhau123!');
      final hash2 = fastHasher.hashPassword('MatKhau123!');

      expect(hash1, isNot(equals('MatKhau123!')));
      expect(hash1, isNot(equals(hash2)));
      expect(fastHasher.verifyPassword('MatKhau123!', hash1), isTrue);
      expect(fastHasher.verifyPassword('MatKhau123!', hash2), isTrue);
      expect(fastHasher.verifyPassword('SaiMatKhau', hash1), isFalse);
      expect(fastHasher.verifyPassword('MatKhau123!', 'corrupted'), isFalse);
    });
  });

  group('SQLite AppDatabase & AppRepository', () {
    test('seeds 8 restaurants with menu items and demo account', () async {
      final (db, repo) = await openTestRepo();
      addTearDown(db.close);

      final restaurants = await repo.loadRestaurants();
      expect(restaurants.length, 8);
      for (final r in restaurants) {
        expect(r.menu, isNotEmpty);
      }

      // Demo login works with both email and phone.
      final byEmail = await repo.login(
        identifier: AppDatabase.demoEmail,
        password: AppDatabase.demoPasswordHint,
      );
      expect(byEmail.isSuccess, isTrue);
      expect(byEmail.user?.email, AppDatabase.demoEmail);

      await repo.logout();
      final byPhone = await repo.login(
        identifier: AppDatabase.demoPhone,
        password: AppDatabase.demoPasswordHint,
      );
      expect(byPhone.isSuccess, isTrue);
      expect(byPhone.user?.phone, AppDatabase.demoPhone);

      // Wrong password rejected.
      final wrong = await repo.login(
        identifier: AppDatabase.demoEmail,
        password: 'wrong-password',
      );
      expect(wrong.isSuccess, isFalse);
      expect(wrong.errorMessage, isNotNull);
    });

    test(
      'registers user, rejects duplicate email/phone, and isolates data per user',
      () async {
        final (db, repo) = await openTestRepo();
        addTearDown(db.close);

        // Register User A.
        final regA = await repo.register(
          fullName: 'Nguyễn Minh An',
          email: 'an.nguyen@example.com',
          phone: '0912345678',
          password: 'secret123',
          confirmPassword: 'secret123',
        );
        expect(regA.isSuccess, isTrue);
        final userA = regA.user!;

        // Duplicate email rejected.
        final dupEmail = await repo.register(
          fullName: 'Khác Tên',
          email: 'AN.NGUYEN@example.com',
          phone: '0987654321',
          password: 'secret123',
          confirmPassword: 'secret123',
        );
        expect(dupEmail.isSuccess, isFalse);

        // Duplicate phone rejected.
        final dupPhone = await repo.register(
          fullName: 'Khác Tên',
          email: 'khac@example.com',
          phone: '0912345678',
          password: 'secret123',
          confirmPassword: 'secret123',
        );
        expect(dupPhone.isSuccess, isFalse);

        // Register User B.
        final regB = await repo.register(
          fullName: 'Trần Thị Bình',
          email: 'binh@example.com',
          phone: '0988777666',
          password: 'secret456',
          confirmPassword: 'secret456',
        );
        expect(regB.isSuccess, isTrue);
        final userB = regB.user!;

        // Save custom address, cart, compensation voucher, and hybrid group order for User A.
        final restaurants = await repo.loadRestaurants();
        final pho = restaurants.first;
        final dish = pho.menu.first;

        const customAddr = DeliveryAddress(
          id: 'addr_custom_a',
          label: 'Phòng Lab',
          fullAddress: '268 Lý Thường Kiệt, Quận 10, TP.HCM',
          district: 'Quận 10',
          lat: 10.7721,
          lng: 106.6579,
        );
        await repo.insertCustomAddress(userA.id, customAddr);

        final compVoucher = Voucher(
          id: 'v_comp_1',
          code: 'BU-NGUOI-999',
          title: 'Hoàn bù tức thì 25k',
          description: 'Bù món nguội',
          category: VoucherCategory.shop,
          flatDiscountVnd: 25000,
          minOrderVnd: 0,
          expiresAt: DateTime(2027, 1, 1),
          isCompensation: true,
        );
        await repo.upsertVoucher(userA.id, compVoucher);

        final cartA = CartState(
          restaurantId: pho.id,
          items: [
            CartItem(
              id: 'ci_1',
              restaurantId: pho.id,
              menuItemId: dish.id,
              name: dish.name,
              unitPriceVnd: dish.priceVnd,
              quantity: 2,
              memberName: 'An',
            ),
          ],
          members: const ['An', 'Minh'],
          activeMember: 'An',
          groupRoom: const GroupRoomInfo(
            roomName: 'Bữa trưa Lab',
            inviteCode: 'BN-TEST',
            hostName: 'An',
          ),
        );
        await repo.saveCart(userA.id, cartA);

        final orderA = FoodOrder(
          id: 'BN-9999',
          restaurantId: pho.id,
          restaurantName: pho.name,
          createdAt: DateTime(2026, 1, 1, 12, 0),
          deliveryMode: DeliveryMode.priority,
          status: OrderStatus.confirmed,
          batching: BatchingInfo.forDeliveryMode(DeliveryMode.priority),
          items: cartA.items,
          foodSubtotalVnd: 160000,
          shippingFeeVnd: 10000,
          priorityFeeVnd: 5000,
          surchargeVnd: 0,
          discountVnd: 25000,
          grandTotalVnd: 150000,
          etaMinutes: 16,
          appliedVoucherCodes: const ['BU-NGUOI-999'],
          payment: PaymentInfo(
            method: PaymentMethod.hybridBankCash,
            isPaid: true,
            bankCode: 'VCB',
            bankName: 'Vietcombank',
            transferReference: 'BN9999',
            bankAmountVnd: 50000,
            cashAmountVnd: 100000,
            paidAt: DateTime(2026, 1, 1, 12, 0),
          ),
          deliveryAddress: customAddr,
          groupRoomName: 'Bữa trưa Lab',
          groupInviteCode: 'BN-TEST',
          memberSplits: const [
            OrderMemberSplit(
              memberName: 'An',
              itemCount: 1,
              foodSubtotalVnd: 80000,
              deliveryShareVnd: 7500,
              discountShareVnd: 12500,
              netPayableVnd: 75000,
              isPaid: true,
            ),
            OrderMemberSplit(
              memberName: 'Minh',
              itemCount: 1,
              foodSubtotalVnd: 80000,
              deliveryShareVnd: 7500,
              discountShareVnd: 12500,
              netPayableVnd: 75000,
              isPaid: false,
            ),
          ],
        );
        await repo.insertOrder(userA.id, orderA);
        await repo.updateOrderMemberPaid(
          orderId: orderA.id,
          memberName: 'Minh',
          isPaid: true,
        );

        // Verify User A workspace restores everything cleanly from SQLite.
        final wsA = await repo.loadUserWorkspace(userA.id);
        expect(wsA.selectedAddress.label, 'Phòng Lab');
        expect(wsA.vouchers.any((v) => v.code == 'BU-NGUOI-999'), isTrue);
        expect(wsA.cart.totalQuantity, 2);
        expect(wsA.cart.groupRoom?.inviteCode, 'BN-TEST');
        expect(wsA.orders.length, 1);
        final restoredOrder = wsA.orders.first;
        expect(restoredOrder.payment.method, PaymentMethod.hybridBankCash);
        expect(restoredOrder.payment.bankAmountVnd, 50000);
        expect(restoredOrder.payment.cashAmountVnd, 100000);
        expect(restoredOrder.memberSplits.length, 2);
        expect(restoredOrder.memberSplits.every((m) => m.isPaid), isTrue);
        expect(wsA.stats.totalOrders, 1);
        expect(wsA.stats.totalSpentVnd, 150000);
        expect(wsA.stats.totalSavedVnd, 25000);

        // Verify User B workspace is completely isolated (no leakage from User A).
        final wsB = await repo.loadUserWorkspace(userB.id);
        expect(wsB.orders, isEmpty);
        expect(wsB.cart.isEmpty, isTrue);
        expect(wsB.vouchers.any((v) => v.code == 'BU-NGUOI-999'), isFalse);
        expect(wsB.selectedAddress.label, DeliveryAddress.defaultHome.label);
        expect(wsB.stats.totalOrders, 0);
      },
    );
  });
}
