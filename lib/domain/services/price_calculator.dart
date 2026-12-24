import 'dart:math' as math;

import '../models/cart.dart';
import '../models/voucher.dart';
import 'voucher_optimizer.dart';

class PricingContext {
  const PricingContext({
    required this.distanceKm,
    this.isRaining = false,
    this.isPeakHour = false,
  });

  final double distanceKm;
  final bool isRaining;
  final bool isPeakHour;
}

class AllInEstimate {
  const AllInEstimate({
    required this.dishPriceVnd,
    required this.standardAllInVnd,
    required this.pickupAllInVnd,
    required this.shippingFeeVnd,
    required this.surchargeVnd,
    this.surchargeReason,
  });

  final int dishPriceVnd;
  final int standardAllInVnd;
  final int pickupAllInVnd;
  final int shippingFeeVnd;
  final int surchargeVnd;
  final String? surchargeReason;
}

class PriceBreakdown {
  const PriceBreakdown({
    required this.deliveryMode,
    required this.foodSubtotalVnd,
    required this.shippingFeeVnd,
    required this.priorityFeeVnd,
    required this.surchargeVnd,
    required this.packagingFeeVnd,
    required this.shopDiscountVnd,
    required this.shippingDiscountVnd,
    required this.paymentDiscountVnd,
    required this.grandTotalVnd,
    required this.etaMinutes,
    required this.batchStopsCount,
    this.surchargeReason,
  });

  final DeliveryMode deliveryMode;
  final int foodSubtotalVnd;
  final int shippingFeeVnd;
  final int priorityFeeVnd;
  final int surchargeVnd;
  final int packagingFeeVnd;
  final int shopDiscountVnd;
  final int shippingDiscountVnd;
  final int paymentDiscountVnd;
  final int grandTotalVnd;
  final int etaMinutes;
  final int batchStopsCount;
  final String? surchargeReason;

  int get totalDiscountVnd =>
      shopDiscountVnd + shippingDiscountVnd + paymentDiscountVnd;

  int get deliveryAndSurchargeVnd =>
      shippingFeeVnd + priorityFeeVnd + surchargeVnd;
}

class PriceCalculator {
  const PriceCalculator();

  static const int baseShippingVnd = 15000;
  static const int perExtraKmVnd = 5000;
  static const int priorityUpgradeVnd = 9000;
  static const int rainSurchargeVnd = 6000;
  static const int peakHourSurchargeVnd = 5000;

  /// Standard shipping: 15.000đ for first 2km + 5.000đ per extra km (rounded up to 1.000đ).
  int calculateStandardShippingVnd(double distanceKm) {
    if (distanceKm <= 2.0) return baseShippingVnd;
    final extraRaw = (distanceKm - 2.0) * perExtraKmVnd;
    final extraRounded = (extraRaw / 1000).ceil() * 1000;
    return baseShippingVnd + extraRounded;
  }

  /// Transparent weather/rush surcharge with plain-Vietnamese explanation (0đ for pickup).
  ({int feeVnd, String? reason}) calculateSurcharge({
    required DeliveryMode mode,
    required PricingContext context,
  }) {
    if (mode == DeliveryMode.pickup) {
      return (feeVnd: 0, reason: null);
    }
    var fee = 0;
    final parts = <String>[];
    if (context.isRaining) {
      fee += rainSurchargeVnd;
      parts.add('Trời mưa (+6.000đ)');
    }
    if (context.isPeakHour) {
      fee += peakHourSurchargeVnd;
      parts.add('Giờ cao điểm (+5.000đ)');
    }
    if (fee == 0) return (feeVnd: 0, reason: null);
    return (
      feeVnd: fee,
      reason: '${parts.join(' & ')} — minh bạch 100% chuyển trực tiếp cho tài xế',
    );
  }

  AllInEstimate estimateAllInForDish({
    required int dishPriceVnd,
    required PricingContext context,
  }) {
    final ship = calculateStandardShippingVnd(context.distanceKm);
    final surcharge = calculateSurcharge(
      mode: DeliveryMode.standard,
      context: context,
    );
    return AllInEstimate(
      dishPriceVnd: dishPriceVnd,
      standardAllInVnd: dishPriceVnd + ship + surcharge.feeVnd,
      pickupAllInVnd: dishPriceVnd,
      shippingFeeVnd: ship,
      surchargeVnd: surcharge.feeVnd,
      surchargeReason: surcharge.reason,
    );
  }

  PriceBreakdown calculateBreakdown({
    required int foodSubtotalVnd,
    required int baseEtaMinutes,
    required DeliveryMode mode,
    required PricingContext context,
    required VoucherOptimizationResult voucherResult,
  }) {
    final isPickup = mode == DeliveryMode.pickup;
    final shippingFee =
        isPickup ? 0 : calculateStandardShippingVnd(context.distanceKm);
    final priorityFee =
        mode == DeliveryMode.priority ? priorityUpgradeVnd : 0;
    final surcharge = calculateSurcharge(mode: mode, context: context);

    final eta = switch (mode) {
      DeliveryMode.pickup => math.max(10, baseEtaMinutes - 10),
      DeliveryMode.priority => math.max(12, baseEtaMinutes - 6),
      DeliveryMode.standard => baseEtaMinutes,
    };
    final batchStops = mode == DeliveryMode.standard ? 1 : 0;

    final rawTotal = foodSubtotalVnd +
        shippingFee +
        priorityFee +
        surcharge.feeVnd -
        voucherResult.totalDiscountVnd;

    return PriceBreakdown(
      deliveryMode: mode,
      foodSubtotalVnd: foodSubtotalVnd,
      shippingFeeVnd: shippingFee,
      priorityFeeVnd: priorityFee,
      surchargeVnd: surcharge.feeVnd,
      packagingFeeVnd: 0,
      shopDiscountVnd: voucherResult.shopDiscountVnd,
      shippingDiscountVnd: voucherResult.shippingDiscountVnd,
      paymentDiscountVnd: voucherResult.paymentDiscountVnd,
      grandTotalVnd: math.max(0, rawTotal),
      etaMinutes: eta,
      batchStopsCount: batchStops,
      surchargeReason: surcharge.reason,
    );
  }

  List<PriceBreakdown> compareDeliveryModes({
    required int foodSubtotalVnd,
    required int baseEtaMinutes,
    required String restaurantId,
    required PricingContext context,
    required List<Voucher> availableVouchers,
    required VoucherOptimizer optimizer,
    required DateTime now,
    bool supportsPickup = true,
    bool isCashlessPayment = true,
  }) {
    final modes = [
      DeliveryMode.standard,
      DeliveryMode.priority,
      if (supportsPickup) DeliveryMode.pickup,
    ];
    return modes.map((mode) {
      final isPickup = mode == DeliveryMode.pickup;
      final ship =
          isPickup ? 0 : calculateStandardShippingVnd(context.distanceKm);
      final priority = mode == DeliveryMode.priority ? priorityUpgradeVnd : 0;
      final surcharge = calculateSurcharge(mode: mode, context: context);
      final voucherResult = optimizer.optimize(
        foodSubtotalVnd: foodSubtotalVnd,
        shippingAndPriorityFeeVnd: ship + priority,
        surchargeVnd: surcharge.feeVnd,
        deliveryMode: mode,
        restaurantId: restaurantId,
        vouchers: availableVouchers,
        now: now,
        isCashlessPayment: isCashlessPayment,
      );
      return calculateBreakdown(
        foodSubtotalVnd: foodSubtotalVnd,
        baseEtaMinutes: baseEtaMinutes,
        mode: mode,
        context: context,
        voucherResult: voucherResult,
      );
    }).toList();
  }
}

