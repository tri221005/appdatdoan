import 'package:doan_app_dacdoan/data/seed_catalog.dart';
import 'package:doan_app_dacdoan/domain/models/address.dart';
import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/order.dart';
import 'package:doan_app_dacdoan/domain/models/payment.dart';
import 'package:doan_app_dacdoan/domain/models/voucher.dart';
import 'package:doan_app_dacdoan/domain/services/delivery_route_engine.dart';
import 'package:doan_app_dacdoan/domain/services/price_calculator.dart';
import 'package:doan_app_dacdoan/domain/services/split_bill_calculator.dart';
import 'package:doan_app_dacdoan/domain/services/vietqr_builder.dart';
import 'package:doan_app_dacdoan/domain/services/voucher_optimizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 25, 12, 0);
  const priceCalc = PriceCalculator();
  const optimizer = VoucherOptimizer();
  const splitCalc = SplitBillCalculator();

  group('PriceCalculator (All-In Transparency)', () {
    test('calculates standard shipping with 1.000đ ceiling beyond 2km', () {
      expect(priceCalc.calculateStandardShippingVnd(0.8), 15000);
      expect(priceCalc.calculateStandardShippingVnd(2.0), 15000);
      expect(priceCalc.calculateStandardShippingVnd(2.4), 17000);
      expect(priceCalc.calculateStandardShippingVnd(3.3), 22000);
    });

    test('explains weather & peak surge transparently and zeroes them for pickup', () {
      const ctx = PricingContext(
        distanceKm: 2.4,
        isRaining: true,
        isPeakHour: true,
      );
      final standard = priceCalc.calculateSurcharge(
        mode: DeliveryMode.standard,
        context: ctx,
      );
      expect(standard.feeVnd, 11000);
      expect(standard.reason, contains('Trời mưa'));
      expect(standard.reason, contains('Giờ cao điểm'));

      final pickup = priceCalc.calculateSurcharge(
        mode: DeliveryMode.pickup,
        context: ctx,
      );
      expect(pickup.feeVnd, 0);
      expect(pickup.reason, isNull);
    });

    test('compareDeliveryModes reflects 0đ pickup and 0 batch stops on priority', () {
      final quotes = priceCalc.compareDeliveryModes(
        foodSubtotalVnd: 100000,
        baseEtaMinutes: 24,
        restaurantId: 'res_pho_thin',
        context: const PricingContext(distanceKm: 2.0, isRaining: true),
        availableVouchers: SeedCatalog.starterVouchers(now),
        optimizer: optimizer,
        now: now,
      );
      expect(quotes.length, 3);
      final standard = quotes.firstWhere((q) => q.deliveryMode == DeliveryMode.standard);
      final priority = quotes.firstWhere((q) => q.deliveryMode == DeliveryMode.priority);
      final pickup = quotes.firstWhere((q) => q.deliveryMode == DeliveryMode.pickup);

      expect(standard.batchStopsCount, 1);
      expect(priority.batchStopsCount, 0);
      expect(priority.priorityFeeVnd, PriceCalculator.priorityUpgradeVnd);
      expect(pickup.shippingFeeVnd, 0);
      expect(pickup.surchargeVnd, 0);
      expect(pickup.packagingFeeVnd, 0);
      expect(pickup.grandTotalVnd, lessThan(standard.grandTotalVnd));
    });
  });

  group('VoucherOptimizer (Best Stackable vs Exclusive + Nudge)', () {
    test('stacks Shop + Shipping + Payment vouchers to maximize savings', () {
      final result = optimizer.optimize(
        foodSubtotalVnd: 140000,
        shippingAndPriorityFeeVnd: 20000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
      );

      // Expected best stackable: ANNGON35K (35k) + FREESHIP25 (capped at 20k) + VIETQR10 (10% of 105k = 10.5k) = 65.5k
      expect(result.shopDiscountVnd, 35000);
      expect(result.shippingDiscountVnd, 20000);
      expect(result.paymentDiscountVnd, 10500);
      expect(result.totalDiscountVnd, 65500);
      expect(result.selectedVouchers.length, 3);
    });

    test('excludes shipping vouchers on self-pickup mode', () {
      final result = optimizer.optimize(
        foodSubtotalVnd: 80000,
        shippingAndPriorityFeeVnd: 0,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.pickup,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
      );
      expect(result.shippingDiscountVnd, 0);
      expect(
        result.selectedVouchers.any((v) => v.category == VoucherCategory.shipping),
        isFalse,
      );
    });

    test('picks non-stackable exclusive voucher when it beats stackable options', () {
      final vouchers = [
        Voucher(
          id: 'small_stack',
          code: 'STACK10',
          title: 'Giảm 10k',
          description: '',
          category: VoucherCategory.shop,
          minOrderVnd: 50000,
          flatDiscountVnd: 10000,
          stackable: true,
          expiresAt: now.add(const Duration(days: 5)),
        ),
        Voucher(
          id: 'big_exclusive',
          code: 'BIG50',
          title: 'Giảm 50k',
          description: '',
          category: VoucherCategory.shop,
          minOrderVnd: 100000,
          flatDiscountVnd: 50000,
          stackable: false,
          expiresAt: now.add(const Duration(days: 5)),
        ),
      ];

      final result = optimizer.optimize(
        foodSubtotalVnd: 120000,
        shippingAndPriorityFeeVnd: 15000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: vouchers,
        now: now,
      );
      expect(result.totalDiscountVnd, 50000);
      expect(result.selectedVouchers.single.code, 'BIG50');
    });

    test('produces actionable unlock nudge when near a higher voucher tier', () {
      final result = optimizer.optimize(
        foodSubtotalVnd: 115000,
        shippingAndPriorityFeeVnd: 15000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
      );
      expect(result.nudge, isNotNull);
      expect(result.nudge!.voucher.code, 'ANNGON35K');
      expect(result.nudge!.additionalSpendVnd, 15000);
      expect(result.nudge!.additionalSavingsVnd, greaterThan(0));
    });
  });

  group('SplitBillCalculator (Exact VND Hamilton Apportionment)', () {
    test('apportionVnd always sums to exact total across indivisible splits', () {
      final parts = splitCalc.apportionVnd(10000, [1, 1, 1]);
      expect(parts, [3334, 3333, 3333]);
      expect(parts.reduce((a, b) => a + b), 10000);
    });

    test('member net payables always equal grandTotalVnd with zero drift', () {
      const items = [
        CartItem(
          id: '1',
          restaurantId: 'res_pho_thin',
          menuItemId: 'pho_tai_lan',
          name: 'Phở Tái Lăn',
          unitPriceVnd: 58000,
          quantity: 1,
          memberName: 'Tôi',
        ),
        CartItem(
          id: '2',
          restaurantId: 'res_pho_thin',
          menuItemId: 'pho_ga_ta',
          name: 'Phở Gà',
          unitPriceVnd: 48000,
          quantity: 1,
          memberName: 'Minh',
        ),
        CartItem(
          id: '3',
          restaurantId: 'res_pho_thin',
          menuItemId: 'quay_gion',
          name: 'Quẩy',
          unitPriceVnd: 15000,
          quantity: 1,
          memberName: 'Linh',
        ),
      ];

      final subtotal = items.fold<int>(0, (s, i) => s + i.lineTotalVnd);
      final voucherResult = optimizer.optimize(
        foodSubtotalVnd: subtotal,
        shippingAndPriorityFeeVnd: 17000,
        surchargeVnd: 5000,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
      );
      final breakdown = priceCalc.calculateBreakdown(
        foodSubtotalVnd: subtotal,
        baseEtaMinutes: 20,
        mode: DeliveryMode.standard,
        context: const PricingContext(distanceKm: 2.4, isPeakHour: true),
        voucherResult: voucherResult,
      );

      for (final equalShip in [false, true]) {
        final summary = splitCalc.calculate(
          items: items,
          breakdown: breakdown,
          splitDeliveryEqually: equalShip,
        );
        final sumNet =
            summary.shares.fold<int>(0, (s, m) => s + m.netPayableVnd);
        expect(sumNet, breakdown.grandTotalVnd);
        for (final share in summary.shares) {
          expect(share.netPayableVnd, greaterThanOrEqualTo(0));
        }
      }
    });
  });

  group('FoodOrder Warmth & Instant Compensation', () {
    test('builds stackable 0đ-min compensation voucher immediately', () {
      final v = FoodOrder.buildCompensationVoucher(
        type: IssueType.coldFood,
        orderId: 'BN9921',
        now: now,
      );
      expect(v.code, 'BU-NGUOI-9921');
      expect(v.flatDiscountVnd, 20000);
      expect(v.minOrderVnd, 0);
      expect(v.stackable, isTrue);
      expect(v.isCompensation, isTrue);
    });
  });

  group('DeliveryRouteEngine (Live Shipper Map Interpolation)', () {
    const routeEngine = DeliveryRouteEngine();

    FoodOrder sampleOrder(DeliveryMode mode) => FoodOrder(
          id: 'BN1234',
          restaurantId: 'res_pho_thin',
          restaurantName: 'Phở Thìn Bờ Hồ 1955',
          createdAt: now,
          deliveryMode: mode,
          status: OrderStatus.delivering,
          batching: BatchingInfo.forDeliveryMode(mode),
          items: const [],
          foodSubtotalVnd: 58000,
          shippingFeeVnd: 15000,
          priorityFeeVnd: 0,
          surchargeVnd: 0,
          discountVnd: 0,
          grandTotalVnd: 73000,
          etaMinutes: 18,
          appliedVoucherCodes: const [],
        );

    test('inserts visible detour pin for batched standard order, none for priority', () {
      final stdRoute = routeEngine.buildRoute(sampleOrder(DeliveryMode.standard));
      final priRoute = routeEngine.buildRoute(sampleOrder(DeliveryMode.priority));

      expect(stdRoute.batchStopPoint, isNotNull);
      expect(priRoute.batchStopPoint, isNull);
    });

    test('interpolates shipper smoothly from restaurant to customer home', () {
      final order = sampleOrder(DeliveryMode.priority);
      final route = routeEngine.buildRoute(order);

      final start = routeEngine.sampleAt(order: order, route: route, progress: 0.0);
      final mid = routeEngine.sampleAt(order: order, route: route, progress: 0.5);
      final end = routeEngine.sampleAt(order: order, route: route, progress: 1.0);

      expect(start.remainingMeters, greaterThan(mid.remainingMeters));
      expect(mid.remainingMeters, greaterThan(0));
      expect(end.remainingMeters, 0);
      expect(end.currentPoint.lat, closeTo(route.customerPoint.lat, 1e-6));
      expect(end.currentPoint.lng, closeTo(route.customerPoint.lng, 1e-6));
    });

    test('keeps shipper approaching or waiting at restaurant before pickup', () {
      final base = sampleOrder(DeliveryMode.priority);
      final route = routeEngine.buildRoute(base);

      final confirmedSnap = routeEngine.sampleForStatus(
        order: base.copyWith(status: OrderStatus.confirmed),
        route: route,
        phaseFraction: 0.5,
      );
      expect(confirmedSnap.progress, 0.0);
      expect(confirmedSnap.completedPoints, isEmpty);
      expect(confirmedSnap.approachPoints.length, 2);

      final preparingSnap = routeEngine.sampleForStatus(
        order: base.copyWith(status: OrderStatus.preparing),
        route: route,
        phaseFraction: 0.8,
      );
      expect(preparingSnap.progress, 0.0);
      expect(preparingSnap.completedPoints, isEmpty);
      expect(
        preparingSnap.currentPoint.lat,
        closeTo(route.restaurantPoint.lat, 1e-6),
      );
      expect(
        preparingSnap.currentPoint.lng,
        closeTo(route.restaurantPoint.lng, 1e-6),
      );

      final deliveringSnap = routeEngine.sampleForStatus(
        order: base.copyWith(status: OrderStatus.delivering),
        route: route,
        phaseFraction: 0.5,
      );
      expect(deliveringSnap.progress, greaterThan(0.4));
      expect(deliveringSnap.completedPoints.length, greaterThanOrEqualTo(2));
    });

    test('recalculates distance and map destination when address changes', () {
      const q5 = DeliveryAddress.defaultHome;
      final q1Office = DeliveryAddress.presets[1];

      final kmFromQ5 = routeEngine.distanceKmTo(
        restaurantId: 'res_pho_thin',
        address: q5,
      );
      final kmFromQ1 = routeEngine.distanceKmTo(
        restaurantId: 'res_pho_thin',
        address: q1Office,
      );
      // Phở Thìn is in Q1, so Q1 office must be much closer than Q5 home.
      expect(kmFromQ1, lessThan(kmFromQ5));

      final orderToQ1 = FoodOrder(
        id: 'BN7788',
        restaurantId: 'res_pho_thin',
        restaurantName: 'Phở Thìn Bờ Hồ 1955',
        createdAt: now,
        deliveryMode: DeliveryMode.priority,
        status: OrderStatus.delivering,
        batching: BatchingInfo.forDeliveryMode(DeliveryMode.priority),
        items: const [],
        foodSubtotalVnd: 58000,
        shippingFeeVnd: 15000,
        priorityFeeVnd: 9000,
        surchargeVnd: 0,
        discountVnd: 0,
        grandTotalVnd: 82000,
        etaMinutes: 12,
        appliedVoucherCodes: const [],
        deliveryAddress: q1Office,
      );
      final route = routeEngine.buildRoute(orderToQ1);
      expect(route.customerPoint.lat, closeTo(q1Office.lat, 1e-6));
      expect(route.customerPoint.lng, closeTo(q1Office.lng, 1e-6));
    });
  });

  group('VietQrBuilder & Cashless Payment Vouchers', () {
    const qrBuilder = VietQrBuilder();

    test('generates valid EMVCo NAPAS VietQR payload with CRC-16', () {
      final bank = VietnameseBank.byCode('VCB');
      final payload = qrBuilder.buildPayload(
        bank: bank,
        amountVnd: 85000,
        reference: 'BEPNHANH 9901',
      );

      expect(payload, startsWith('000201010212'));
      expect(payload, contains('970436')); // Vietcombank NAPAS BIN
      expect(payload, contains('5303704')); // VND ISO currency
      expect(payload, contains('540585000')); // Exact VND amount
      expect(payload, contains('BEPNHANH 9901'));
      final bodyWithoutCrc = payload.substring(0, payload.length - 4);
      final crc = payload.substring(payload.length - 4);
      expect(crc, qrBuilder.crc16CcittFalse(bodyWithoutCrc));
    });

    test('applies VIETQR10 on Bank payment but excludes it on Cash COD', () {
      final cashless = optimizer.optimize(
        foodSubtotalVnd: 100000,
        shippingAndPriorityFeeVnd: 15000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
        isCashlessPayment: true,
      );
      final cash = optimizer.optimize(
        foodSubtotalVnd: 100000,
        shippingAndPriorityFeeVnd: 15000,
        surchargeVnd: 0,
        deliveryMode: DeliveryMode.standard,
        restaurantId: 'res_pho_thin',
        vouchers: SeedCatalog.starterVouchers(now),
        now: now,
        isCashlessPayment: false,
      );

      expect(cashless.paymentDiscountVnd, greaterThan(0));
      expect(cash.paymentDiscountVnd, 0);
      expect(cashless.totalDiscountVnd, greaterThan(cash.totalDiscountVnd));
    });

    test('HybridPaymentSplit preserves exact sum and validates bounds', () {
      final def = HybridPaymentSplit.defaultForTotal(85000);
      expect(def.isValid, isTrue);
      expect(def.bankAmountVnd + def.cashAmountVnd, 85000);

      final fromBank = HybridPaymentSplit.fromBankInput(
        grandTotalVnd: 85000,
        bankAmountVnd: 50000,
      );
      expect(fromBank.isValid, isTrue);
      expect(fromBank.cashAmountVnd, 35000);

      final fromCash = HybridPaymentSplit.fromCashInput(
        grandTotalVnd: 85000,
        cashAmountVnd: 25000,
      );
      expect(fromCash.isValid, isTrue);
      expect(fromCash.bankAmountVnd, 60000);

      final zeroBank = HybridPaymentSplit.fromBankInput(
        grandTotalVnd: 85000,
        bankAmountVnd: 0,
      );
      expect(zeroBank.isValid, isFalse);

      final overflowBank = HybridPaymentSplit.fromBankInput(
        grandTotalVnd: 85000,
        bankAmountVnd: 90000,
      );
      expect(overflowBank.isValid, isFalse);
      expect(overflowBank.cashAmountVnd, 0);
    });
  });
}

