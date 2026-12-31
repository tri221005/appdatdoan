import '../models/cart.dart';
import 'price_calculator.dart';

class MemberBillShare {
  const MemberBillShare({
    required this.memberName,
    required this.itemCount,
    required this.foodSubtotalVnd,
    required this.deliveryShareVnd,
    required this.discountShareVnd,
    required this.netPayableVnd,
  });

  final String memberName;
  final int itemCount;
  final int foodSubtotalVnd;
  final int deliveryShareVnd;
  final int discountShareVnd;
  final int netPayableVnd;
}

class SplitBillSummary {
  const SplitBillSummary({
    required this.shares,
    required this.grandTotalVnd,
  });

  static const empty = SplitBillSummary(shares: [], grandTotalVnd: 0);

  final List<MemberBillShare> shares;
  final int grandTotalVnd;
}

class SplitBillCalculator {
  const SplitBillCalculator();

  /// Apportions [totalVnd] across [weights] in exact integer VND using
  /// Hamilton's Largest Remainder method so sum(result) == totalVnd always.
  List<int> apportionVnd(int totalVnd, List<int> weights) {
    if (weights.isEmpty) return const [];
    if (totalVnd <= 0) return List<int>.filled(weights.length, 0);

    final totalWeight = weights.fold<int>(0, (sum, w) => sum + w);
    if (totalWeight <= 0) {
      // Fallback to equal split if every weight is 0.
      return apportionVnd(totalVnd, List<int>.filled(weights.length, 1));
    }

    final floors = List<int>.filled(weights.length, 0);
    final remainders = List<int>.filled(weights.length, 0);
    var allocated = 0;

    for (var i = 0; i < weights.length; i++) {
      final numerator = totalVnd * weights[i];
      floors[i] = numerator ~/ totalWeight;
      remainders[i] = numerator % totalWeight;
      allocated += floors[i];
    }

    var leftover = totalVnd - allocated;
    if (leftover > 0) {
      final indices = List<int>.generate(weights.length, (i) => i);
      indices.sort((a, b) {
        final cmpRem = remainders[b].compareTo(remainders[a]);
        if (cmpRem != 0) return cmpRem;
        final cmpWeight = weights[b].compareTo(weights[a]);
        if (cmpWeight != 0) return cmpWeight;
        return a.compareTo(b);
      });
      for (var k = 0; k < leftover; k++) {
        floors[indices[k % indices.length]] += 1;
      }
    }

    return floors;
  }

  SplitBillSummary calculate({
    required List<CartItem> items,
    required PriceBreakdown breakdown,
    bool splitDeliveryEqually = false,
  }) {
    if (items.isEmpty) return SplitBillSummary.empty;

    final groupedFood = <String, int>{};
    final groupedCount = <String, int>{};
    for (final item in items) {
      groupedFood[item.memberName] =
          (groupedFood[item.memberName] ?? 0) + item.lineTotalVnd;
      groupedCount[item.memberName] =
          (groupedCount[item.memberName] ?? 0) + item.quantity;
    }

    final members = groupedFood.keys.toList()
      ..sort((a, b) {
        if (a == 'Tôi') return -1;
        if (b == 'Tôi') return 1;
        return a.compareTo(b);
      });

    final foodSubtotals = members.map((m) => groupedFood[m]!).toList();
    final deliveryWeights = splitDeliveryEqually
        ? List<int>.filled(members.length, 1)
        : foodSubtotals;

    final deliveryShares = apportionVnd(
      breakdown.deliveryAndSurchargeVnd,
      deliveryWeights,
    );
    final grossShares = List<int>.generate(
      members.length,
      (i) => foodSubtotals[i] + deliveryShares[i],
    );

    final cappedDiscount = breakdown.totalDiscountVnd.clamp(
      0,
      grossShares.fold<int>(0, (sum, v) => sum + v),
    );
    final discountShares = apportionVnd(cappedDiscount, grossShares);

    final shares = List<MemberBillShare>.generate(members.length, (i) {
      final name = members[i];
      final net = grossShares[i] - discountShares[i];
      return MemberBillShare(
        memberName: name,
        itemCount: groupedCount[name]!,
        foodSubtotalVnd: foodSubtotals[i],
        deliveryShareVnd: deliveryShares[i],
        discountShareVnd: discountShares[i],
        netPayableVnd: net,
      );
    });

    return SplitBillSummary(
      shares: shares,
      grandTotalVnd: breakdown.grandTotalVnd,
    );
  }

  /// Formats a clean Vietnamese Zalo group settlement message with per-member
  /// breakdown and paid/unpaid status.
  String formatZaloSummaryVi({
    required String roomName,
    required String restaurantName,
    required SplitBillSummary summary,
    Map<String, bool> paidStatus = const {},
  }) {
    final buffer = StringBuffer()
      ..writeln('🍜 BếpNhanh · Chia tiền phòng "$roomName"')
      ..writeln('Quán: $restaurantName')
      ..writeln('Tổng đơn: ${_formatVnd(summary.grandTotalVnd)}');

    var unpaidTotal = 0;
    for (final share in summary.shares) {
      final isPaid = paidStatus[share.memberName] ?? false;
      if (!isPaid) unpaidTotal += share.netPayableVnd;
      final status = isPaid ? 'Đã trả' : 'Chưa trả';
      buffer.writeln(
        '- ${share.memberName} (${share.itemCount} món): '
        '${_formatVnd(share.netPayableVnd)} [$status]',
      );
    }
    buffer.write('Còn cần thu: ${_formatVnd(unpaidTotal)}');
    return buffer.toString();
  }

  static String _formatVnd(int amountVnd) {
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

