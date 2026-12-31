import '../models/cart.dart';
import '../models/voucher.dart';

class VoucherNudge {
  const VoucherNudge({
    required this.voucher,
    required this.additionalSpendVnd,
    required this.additionalSavingsVnd,
  });

  final Voucher voucher;
  final int additionalSpendVnd;
  final int additionalSavingsVnd;

  /// Human-readable Vietnamese unlock hint for Cart & Checkout banners.
  String formatNudgeMessageVi() {
    final spend = _formatVndCompact(additionalSpendVnd);
    final save = _formatVndCompact(additionalSavingsVnd);
    return 'Thêm $spend để mở khóa mã ${voucher.code} (giảm thêm $save)';
  }

  static String _formatVndCompact(int amountVnd) {
    final digits = amountVnd.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      buffer.write(digits[i]);
      if (remaining > 1 && remaining % 3 == 1) {
        buffer.write('.');
      }
    }
    buffer.write('đ');
    return buffer.toString();
  }
}

class VoucherOptimizationResult {
  const VoucherOptimizationResult({
    required this.selectedVouchers,
    required this.shopDiscountVnd,
    required this.shippingDiscountVnd,
    required this.paymentDiscountVnd,
    this.nudge,
  });

  static const empty = VoucherOptimizationResult(
    selectedVouchers: [],
    shopDiscountVnd: 0,
    shippingDiscountVnd: 0,
    paymentDiscountVnd: 0,
  );

  final List<Voucher> selectedVouchers;
  final int shopDiscountVnd;
  final int shippingDiscountVnd;
  final int paymentDiscountVnd;
  final VoucherNudge? nudge;

  int get totalDiscountVnd =>
      shopDiscountVnd + shippingDiscountVnd + paymentDiscountVnd;
}

class VoucherOptimizer {
  const VoucherOptimizer();

  VoucherOptimizationResult optimize({
    required int foodSubtotalVnd,
    required int shippingAndPriorityFeeVnd,
    required int surchargeVnd,
    required DeliveryMode deliveryMode,
    required String restaurantId,
    required List<Voucher> vouchers,
    required DateTime now,
    bool isCashlessPayment = true,
    int maxNudgeSpendVnd = 100000,
  }) {
    if (foodSubtotalVnd <= 0) return VoucherOptimizationResult.empty;

    final best = _findBestCombination(
      foodSubtotalVnd: foodSubtotalVnd,
      shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
      surchargeVnd: surchargeVnd,
      deliveryMode: deliveryMode,
      restaurantId: restaurantId,
      vouchers: vouchers,
      now: now,
      isCashlessPayment: isCashlessPayment,
    );

    final nudge = _findBestNudge(
      currentBest: best,
      foodSubtotalVnd: foodSubtotalVnd,
      shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
      surchargeVnd: surchargeVnd,
      deliveryMode: deliveryMode,
      restaurantId: restaurantId,
      vouchers: vouchers,
      now: now,
      isCashlessPayment: isCashlessPayment,
      maxNudgeSpendVnd: maxNudgeSpendVnd,
    );

    return VoucherOptimizationResult(
      selectedVouchers: best.selectedVouchers,
      shopDiscountVnd: best.shopDiscountVnd,
      shippingDiscountVnd: best.shippingDiscountVnd,
      paymentDiscountVnd: best.paymentDiscountVnd,
      nudge: nudge,
    );
  }

  bool _isStructurallyApplicable(
    Voucher voucher, {
    required DeliveryMode deliveryMode,
    required String restaurantId,
    required int shippingAndPriorityFeeVnd,
    required DateTime now,
    required bool isCashlessPayment,
  }) {
    if (voucher.isUsed || now.isAfter(voucher.expiresAt)) return false;
    if (voucher.restaurantId != null && voucher.restaurantId != restaurantId) {
      return false;
    }
    if (voucher.category == VoucherCategory.shipping &&
        (deliveryMode == DeliveryMode.pickup || shippingAndPriorityFeeVnd <= 0)) {
      return false;
    }
    // Cashless payment promos (e.g. VIETQR10) require Bank/VietQR payment;
    // compensation vouchers remain valid on every payment method.
    if (voucher.category == VoucherCategory.payment &&
        !voucher.isCompensation &&
        !isCashlessPayment) {
      return false;
    }
    return true;
  }

  VoucherOptimizationResult _findBestCombination({
    required int foodSubtotalVnd,
    required int shippingAndPriorityFeeVnd,
    required int surchargeVnd,
    required DeliveryMode deliveryMode,
    required String restaurantId,
    required List<Voucher> vouchers,
    required DateTime now,
    required bool isCashlessPayment,
  }) {
    final eligible = vouchers.where((v) {
      return _isStructurallyApplicable(
            v,
            deliveryMode: deliveryMode,
            restaurantId: restaurantId,
            shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
            now: now,
            isCashlessPayment: isCashlessPayment,
          ) &&
          foodSubtotalVnd >= v.minOrderVnd;
    }).toList();

    var best = VoucherOptimizationResult.empty;

    // 1. Evaluate non-stackable (exclusive) vouchers individually.
    for (final exclusive in eligible.where((v) => !v.stackable)) {
      final candidate = _evaluateCombo(
        shop: exclusive.category == VoucherCategory.shop ? exclusive : null,
        shipping:
            exclusive.category == VoucherCategory.shipping ? exclusive : null,
        payment:
            exclusive.category == VoucherCategory.payment ? exclusive : null,
        foodSubtotalVnd: foodSubtotalVnd,
        shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
        surchargeVnd: surchargeVnd,
      );
      if (_isBetter(candidate, best)) best = candidate;
    }

    // 2. Evaluate Cartesian product of stackable (shop?, shipping?, payment?).
    final stackable = eligible.where((v) => v.stackable).toList();
    final shopOptions = <Voucher?>[
      null,
      ...stackable.where((v) => v.category == VoucherCategory.shop),
    ];
    final shippingOptions = <Voucher?>[
      null,
      ...stackable.where((v) => v.category == VoucherCategory.shipping),
    ];
    final paymentOptions = <Voucher?>[
      null,
      ...stackable.where((v) => v.category == VoucherCategory.payment),
    ];

    for (final shop in shopOptions) {
      for (final shipping in shippingOptions) {
        for (final payment in paymentOptions) {
          if (shop == null && shipping == null && payment == null) continue;
          final candidate = _evaluateCombo(
            shop: shop,
            shipping: shipping,
            payment: payment,
            foodSubtotalVnd: foodSubtotalVnd,
            shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
            surchargeVnd: surchargeVnd,
          );
          if (_isBetter(candidate, best)) best = candidate;
        }
      }
    }

    return best;
  }

  VoucherOptimizationResult _evaluateCombo({
    required Voucher? shop,
    required Voucher? shipping,
    required Voucher? payment,
    required int foodSubtotalVnd,
    required int shippingAndPriorityFeeVnd,
    required int surchargeVnd,
  }) {
    final selected = <Voucher>[];

    final shopDiscount = shop?.calculateDiscountFor(foodSubtotalVnd) ?? 0;
    if (shop != null && shopDiscount > 0) selected.add(shop);

    final shippingDiscount =
        shipping?.calculateDiscountFor(shippingAndPriorityFeeVnd) ?? 0;
    if (shipping != null && shippingDiscount > 0) selected.add(shipping);

    final remainingPayable = foodSubtotalVnd +
        shippingAndPriorityFeeVnd +
        surchargeVnd -
        shopDiscount -
        shippingDiscount;
    final paymentDiscount = payment?.calculateDiscountFor(
          remainingPayable > 0 ? remainingPayable : 0,
        ) ??
        0;
    if (payment != null && paymentDiscount > 0) selected.add(payment);

    return VoucherOptimizationResult(
      selectedVouchers: selected,
      shopDiscountVnd: shopDiscount,
      shippingDiscountVnd: shippingDiscount,
      paymentDiscountVnd: paymentDiscount,
    );
  }

  bool _isBetter(VoucherOptimizationResult a, VoucherOptimizationResult b) {
    if (a.totalDiscountVnd != b.totalDiscountVnd) {
      return a.totalDiscountVnd > b.totalDiscountVnd;
    }
    if (a.selectedVouchers.length != b.selectedVouchers.length) {
      return a.selectedVouchers.length < b.selectedVouchers.length;
    }
    if (a.selectedVouchers.isEmpty || b.selectedVouchers.isEmpty) {
      return false;
    }
    final aExpiry = a.selectedVouchers
        .map((v) => v.expiresAt)
        .reduce((x, y) => x.isBefore(y) ? x : y);
    final bExpiry = b.selectedVouchers
        .map((v) => v.expiresAt)
        .reduce((x, y) => x.isBefore(y) ? x : y);
    if (aExpiry != bExpiry) {
      return aExpiry.isBefore(bExpiry);
    }
    final aIds = a.selectedVouchers.map((v) => v.id).join(',');
    final bIds = b.selectedVouchers.map((v) => v.id).join(',');
    return aIds.compareTo(bIds) < 0;
  }

  VoucherNudge? _findBestNudge({
    required VoucherOptimizationResult currentBest,
    required int foodSubtotalVnd,
    required int shippingAndPriorityFeeVnd,
    required int surchargeVnd,
    required DeliveryMode deliveryMode,
    required String restaurantId,
    required List<Voucher> vouchers,
    required DateTime now,
    required bool isCashlessPayment,
    required int maxNudgeSpendVnd,
  }) {
    VoucherNudge? bestNudge;
    for (final v in vouchers) {
      if (!_isStructurallyApplicable(
        v,
        deliveryMode: deliveryMode,
        restaurantId: restaurantId,
        shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
        now: now,
        isCashlessPayment: isCashlessPayment,
      )) {
        continue;
      }
      final gap = v.minOrderVnd - foodSubtotalVnd;
      if (gap <= 0 || gap > maxNudgeSpendVnd) continue;

      final simulated = _findBestCombination(
        foodSubtotalVnd: v.minOrderVnd,
        shippingAndPriorityFeeVnd: shippingAndPriorityFeeVnd,
        surchargeVnd: surchargeVnd,
        deliveryMode: deliveryMode,
        restaurantId: restaurantId,
        vouchers: vouchers,
        now: now,
        isCashlessPayment: isCashlessPayment,
      );
      final extraSavings =
          simulated.totalDiscountVnd - currentBest.totalDiscountVnd;
      if (extraSavings <= 0) continue;

      if (bestNudge == null) {
        bestNudge = VoucherNudge(
          voucher: v,
          additionalSpendVnd: gap,
          additionalSavingsVnd: extraSavings,
        );
      } else {
        // Cross-multiply to compare savings-per-spend ratio cleanly in integer math.
        final currentRatio = extraSavings * bestNudge.additionalSpendVnd;
        final bestRatio = bestNudge.additionalSavingsVnd * gap;
        if (currentRatio > bestRatio ||
            (currentRatio == bestRatio && gap < bestNudge.additionalSpendVnd)) {
          bestNudge = VoucherNudge(
            voucher: v,
            additionalSpendVnd: gap,
            additionalSavingsVnd: extraSavings,
          );
        }
      }
    }
    return bestNudge;
  }
}

