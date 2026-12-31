import 'package:doan_app_dacdoan/domain/models/cart.dart';
import 'package:doan_app_dacdoan/domain/models/order.dart';
import 'package:doan_app_dacdoan/domain/models/payment.dart';
import 'package:doan_app_dacdoan/domain/services/delivery_route_engine.dart';
import 'package:doan_app_dacdoan/domain/services/price_calculator.dart';
import 'package:doan_app_dacdoan/domain/services/split_bill_calculator.dart';
import 'package:doan_app_dacdoan/domain/services/vietqr_builder.dart';
import 'package:doan_app_dacdoan/domain/services/voucher_optimizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const splitCalc = SplitBillCalculator();
  const priceCalc = PriceCalculator();
  const qrBuilder = VietQrBuilder();
  const routeEngine = DeliveryRouteEngine();

  group('SplitBillCalculator Zalo Export (Sprint 1)', () {
    test('formats clear Vietnamese Zalo bill with paid/unpaid totals', () {
      const items = [
        CartItem(
          id: '1',
          restaurantId: 'res_pho_thin',
          menuItemId: 'pho_tai',
          name: 'Phở Tái',
          unitPriceVnd: 60000,
          quantity: 1,
          memberName: 'Tôi',
        ),
        CartItem(
          id: '2',
          restaurantId: 'res_pho_thin',
          menuItemId: 'pho_ga',
          name: 'Phở Gà',
          unitPriceVnd: 40000,
          quantity: 1,
          memberName: 'Tâm',
        ),
      ];
      final breakdown = priceCalc.calculateBreakdown(
        foodSubtotalVnd: 100000,
        baseEtaMinutes: 20,
        mode: DeliveryMode.standard,
        context: const PricingContext(distanceKm: 2.0),
        voucherResult: VoucherOptimizationResult.empty,
      );
      final summary = splitCalc.calculate(
        items: items,
        breakdown: breakdown,
      );

      final zaloText = splitCalc.formatZaloSummaryVi(
        roomName: 'Trưa team Dev',
        restaurantName: 'Phở Thìn Bờ Hồ 1955',
        summary: summary,
        paidStatus: const {'Tôi': true, 'Tâm': false},
      );

      expect(zaloText, contains('Trưa team Dev'));
      expect(zaloText, contains('115.000đ'));
      expect(zaloText, contains('[Đã trả]'));
      expect(zaloText, contains('[Chưa trả]'));
      expect(zaloText, contains('Còn cần thu: 46.000đ'));
    });
  });

  group('VietQrBuilder CRC Verification (Sprint 1)', () {
    test('verifies valid EMVCo payload and rejects tampered payloads', () {
      final payload = qrBuilder.buildPayload(
        bank: VietnameseBank.byCode('MB'),
        amountVnd: 75000,
        reference: 'BEPNHANH 5510',
      );
      expect(qrBuilder.verifyCrc(payload), isTrue);

      final tampered = '${payload.substring(0, payload.length - 1)}0';
      expect(
        qrBuilder.verifyCrc(tampered == payload ? '${payload}0' : tampered),
        isFalse,
      );
      expect(qrBuilder.verifyCrc('INVALID'), isFalse);
    });
  });

  group('DeliveryRouteEngine Live ETA (Sprint 1)', () {
    test('estimates remaining minutes smoothly down to 0 on delivery', () {
      final order = FoodOrder(
        id: 'BN5510',
        restaurantId: 'res_pho_thin',
        restaurantName: 'Phở Thìn Bờ Hồ 1955',
        createdAt: DateTime(2026, 12, 31, 12, 0),
        deliveryMode: DeliveryMode.priority,
        status: OrderStatus.delivering,
        batching: BatchingInfo.forDeliveryMode(DeliveryMode.priority),
        items: const [],
        foodSubtotalVnd: 60000,
        shippingFeeVnd: 15000,
        priorityFeeVnd: 9000,
        surchargeVnd: 0,
        discountVnd: 0,
        grandTotalVnd: 84000,
        etaMinutes: 14,
        appliedVoucherCodes: const [],
      );
      final route = routeEngine.buildRoute(order);

      final startSnap =
          routeEngine.sampleAt(order: order, route: route, progress: 0.1);
      final nearEndSnap =
          routeEngine.sampleAt(order: order, route: route, progress: 0.9);
      final doneSnap =
          routeEngine.sampleAt(order: order, route: route, progress: 1.0);

      final startMin = routeEngine.estimateRemainingMinutes(startSnap);
      final nearEndMin = routeEngine.estimateRemainingMinutes(nearEndSnap);
      final doneMin = routeEngine.estimateRemainingMinutes(doneSnap);

      expect(startMin, greaterThanOrEqualTo(nearEndMin));
      expect(nearEndMin, greaterThanOrEqualTo(1));
      expect(doneMin, 0);
    });
  });
}
