import 'package:doan_app_dacdoan/data/supabase_config.dart';
import 'package:doan_app_dacdoan/domain/models/address.dart';
import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/group_order.dart';
import 'package:doan_app_dacdoan/domain/models/order.dart';
import 'package:doan_app_dacdoan/domain/models/payment.dart';
import 'package:doan_app_dacdoan/domain/models/restaurant.dart';
import 'package:doan_app_dacdoan/domain/models/voucher.dart';
import 'package:doan_app_dacdoan/domain/services/auth_validator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/in_memory_app_repository.dart';

void main() {
  group('AuthValidator', () {
    test('validates registration fields and normalizes phone numbers', () {
      expect(AuthValidator.normalizePhone('0901-234 567'), '0901234567');
      expect(
        AuthValidator.validateRegistration(
          fullName: 'A',
          email: 'valid@example.com',
          phone: '0901234567',
          password: 'secret123',
          confirmPassword: 'secret123',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validateRegistration(
          fullName: 'Nguyễn Minh An',
          email: 'bad-email',
          phone: '0901234567',
          password: 'secret123',
          confirmPassword: 'secret123',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validateRegistration(
          fullName: 'Nguyễn Minh An',
          email: 'an@example.com',
          phone: '12345',
          password: 'secret123',
          confirmPassword: 'secret123',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validateRegistration(
          fullName: 'Nguyễn Minh An',
          email: 'an@example.com',
          phone: '0901234567',
          password: 'secret123',
          confirmPassword: 'secret456',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validateRegistration(
          fullName: 'Nguyễn Minh An',
          email: 'an@example.com',
          phone: '0901-234 567',
          password: 'secret123',
          confirmPassword: 'secret123',
        ),
        isNull,
      );
    });

    test('normalizes +84 and 84 Vietnamese phone formats', () {
      expect(AuthValidator.normalizePhone('+84 901-234.567'), '0901234567');
      expect(AuthValidator.normalizePhone('84901234567'), '0901234567');
      expect(AuthValidator.isEmailIdentifier('demo@bepnhanh.vn'), isTrue);
      expect(AuthValidator.isEmailIdentifier('+84 901 234 567'), isFalse);
    });

    test('validates login, password change, and profile updates', () {
      expect(
        AuthValidator.validateLogin(identifier: '', password: 'secret123'),
        isNotNull,
      );
      expect(
        AuthValidator.validateLogin(
          identifier: '+84 901 234 567',
          password: 'secret123',
        ),
        isNull,
      );
      expect(
        AuthValidator.validateLogin(
          identifier: 'demo@bepnhanh.vn',
          password: '123',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validatePasswordChange(
          currentPassword: 'oldPassword',
          newPassword: 'oldPassword',
          confirmNewPassword: 'oldPassword',
        ),
        isNotNull,
      );
      expect(
        AuthValidator.validatePasswordChange(
          currentPassword: 'oldPassword',
          newPassword: 'newPassword123',
          confirmNewPassword: 'newPassword123',
        ),
        isNull,
      );
      expect(
        AuthValidator.validateProfileUpdate(
          fullName: 'Nguyễn Lý Minh Long',
          phone: '+84 912 345 678',
        ),
        isNull,
      );
      expect(
        AuthValidator.validateProfileUpdate(
          fullName: 'L',
          phone: '0912345678',
        ),
        isNotNull,
      );
    });
  });

  group('SupabaseConfig', () {
    test('rejects empty and placeholder values', () {
      expect(
        const SupabaseConfig(url: '', anonKey: '').isConfigured,
        isFalse,
      );
      expect(
        const SupabaseConfig(
          url: 'https://YOUR_PROJECT_REF.supabase.co',
          anonKey: 'YOUR_SUPABASE_ANON_KEY',
        ).isConfigured,
        isFalse,
      );
      expect(
        const SupabaseConfig(
          url: 'https://demo.supabase.co',
          anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9',
        ).isConfigured,
        isTrue,
      );
    });
  });

  group('AppRepository contract (InMemoryAppRepository)', () {
    test('seeds 8 restaurants with menu items and demo account', () async {
      final repo = InMemoryAppRepository();

      final restaurants = await repo.loadRestaurants();
      expect(restaurants.length, 8);
      for (final r in restaurants) {
        expect(r.menu, isNotEmpty);
      }

      // Demo login works with both email and phone.
      final byEmail = await repo.login(
        identifier: SupabaseConfig.demoEmail,
        password: SupabaseConfig.demoPasswordHint,
      );
      expect(byEmail.isSuccess, isTrue);
      expect(byEmail.user?.email, SupabaseConfig.demoEmail);

      await repo.logout();
      final byPhone = await repo.login(
        identifier: SupabaseConfig.demoPhone,
        password: SupabaseConfig.demoPasswordHint,
      );
      expect(byPhone.isSuccess, isTrue);
      expect(byPhone.user?.phone, SupabaseConfig.demoPhone);

      // Wrong password rejected.
      final wrong = await repo.login(
        identifier: SupabaseConfig.demoEmail,
        password: 'wrong-password',
      );
      expect(wrong.isSuccess, isFalse);
      expect(wrong.errorMessage, isNotNull);
    });

    test(
      'registers user, rejects duplicate email/phone, and isolates data per user',
      () async {
        final repo = InMemoryAppRepository();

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

        // Save custom address, cart, preferences, compensation voucher, and order for User A.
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
        await repo.saveThemeMode(userA.id, ThemeMode.dark);
        await repo.saveDefaultDietaryTags(
          userA.id,
          {DietaryTag.eatClean, DietaryTag.lowOil},
        );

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

        // Verify User A workspace restores everything cleanly.
        final wsA = await repo.loadUserWorkspace(userA.id);
        expect(wsA.selectedAddress.label, 'Phòng Lab');
        expect(wsA.themeMode, ThemeMode.dark);
        expect(
          wsA.defaultDietaryTags,
          {DietaryTag.eatClean, DietaryTag.lowOil},
        );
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
        expect(wsB.themeMode, ThemeMode.system);
        expect(wsB.defaultDietaryTags, isEmpty);
        expect(wsB.stats.totalOrders, 0);
      },
    );
  });
}
