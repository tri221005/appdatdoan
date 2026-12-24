import 'address.dart';
import 'cart.dart';
import 'group_order.dart';
import 'payment.dart';
import 'voucher.dart';

enum OrderStatus {
  confirmed('Đã xác nhận'),
  preparing('Quán đang nấu'),
  pickingUp('Tài xế đã lấy món'),
  delivering('Đang giao tới bạn'),
  delivered('Đã giao thành công');

  const OrderStatus(this.labelVi);
  final String labelVi;

  OrderStatus? get next => switch (this) {
    OrderStatus.confirmed => OrderStatus.preparing,
    OrderStatus.preparing => OrderStatus.pickingUp,
    OrderStatus.pickingUp => OrderStatus.delivering,
    OrderStatus.delivering => OrderStatus.delivered,
    OrderStatus.delivered => null,
  };

  bool get isActive => this != OrderStatus.delivered;
}

enum WarmthStatus {
  hot('Nóng hổi'),
  warm('Còn ấm'),
  cooling('Có nguy cơ nguội');

  const WarmthStatus(this.labelVi);
  final String labelVi;
}

enum IssueType {
  coldFood('Đồ ăn bị nguội', 20000, 'BU-NGUOI'),
  spilledPackaging('Đổ vỡ / rách hộp', 30000, 'BU-DOVO'),
  missingItem('Thiếu món / sai món', 35000, 'BU-THIEU'),
  lateOver15m('Giao trễ hơn 15 phút', 25000, 'BU-TRE');

  const IssueType(this.labelVi, this.compensationVnd, this.codePrefix);
  final String labelVi;
  final int compensationVnd;
  final String codePrefix;
}

class BatchingInfo {
  const BatchingInfo({
    required this.extraStopsCount,
    required this.addedMinutes,
    required this.summaryVi,
    this.stopDetourMeters,
  });

  final int extraStopsCount;
  final int addedMinutes;
  final int? stopDetourMeters;
  final String summaryVi;

  factory BatchingInfo.forDeliveryMode(DeliveryMode mode) => switch (mode) {
    DeliveryMode.priority => const BatchingInfo(
      extraStopsCount: 0,
      addedMinutes: 0,
      summaryVi: 'Giao thẳng — 0 điểm dừng phụ (ưu tiên giữ nóng)',
    ),
    DeliveryMode.pickup => const BatchingInfo(
      extraStopsCount: 0,
      addedMinutes: 0,
      summaryVi: 'Tự đến lấy tại quán — không qua tài xế ghép đơn',
    ),
    DeliveryMode.standard => const BatchingInfo(
      extraStopsCount: 1,
      addedMinutes: 6,
      stopDetourMeters: 450,
      summaryVi: 'Ghép 1 đơn cùng tuyến (+6 phút, lệch 450m — hiển thị minh bạch)',
    ),
  };

  Map<String, dynamic> toJson() => {
    'extraStopsCount': extraStopsCount,
    'addedMinutes': addedMinutes,
    'stopDetourMeters': stopDetourMeters,
    'summaryVi': summaryVi,
  };

  factory BatchingInfo.fromJson(Map<String, dynamic> json) {
    return BatchingInfo(
      extraStopsCount: (json['extraStopsCount'] as num).toInt(),
      addedMinutes: (json['addedMinutes'] as num).toInt(),
      stopDetourMeters: (json['stopDetourMeters'] as num?)?.toInt(),
      summaryVi: json['summaryVi'] as String,
    );
  }
}

class OrderIssueReport {
  const OrderIssueReport({
    required this.type,
    required this.note,
    required this.reportedAt,
    required this.issuedVoucherCode,
    required this.compensationVnd,
  });

  final IssueType type;
  final String note;
  final DateTime reportedAt;
  final String issuedVoucherCode;
  final int compensationVnd;

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'note': note,
    'reportedAt': reportedAt.toIso8601String(),
    'issuedVoucherCode': issuedVoucherCode,
    'compensationVnd': compensationVnd,
  };

  factory OrderIssueReport.fromJson(Map<String, dynamic> json) {
    return OrderIssueReport(
      type: IssueType.values.byName(json['type'] as String),
      note: json['note'] as String,
      reportedAt: DateTime.parse(json['reportedAt'] as String),
      issuedVoucherCode: json['issuedVoucherCode'] as String,
      compensationVnd: (json['compensationVnd'] as num).toInt(),
    );
  }
}

class FoodOrder {
  const FoodOrder({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.createdAt,
    required this.deliveryMode,
    required this.status,
    required this.batching,
    required this.items,
    required this.foodSubtotalVnd,
    required this.shippingFeeVnd,
    required this.priorityFeeVnd,
    required this.surchargeVnd,
    required this.discountVnd,
    required this.grandTotalVnd,
    required this.etaMinutes,
    required this.appliedVoucherCodes,
    this.payment = const PaymentInfo(method: PaymentMethod.cash, isPaid: false),
    this.deliveryAddress = DeliveryAddress.defaultHome,
    this.groupRoomName,
    this.groupInviteCode,
    this.memberSplits = const [],
    this.packedAt,
    this.surchargeReason,
    this.issueReport,
  });

  final String id;
  final String restaurantId;
  final String restaurantName;
  final DateTime createdAt;
  final DateTime? packedAt;
  final DeliveryMode deliveryMode;
  final OrderStatus status;
  final BatchingInfo batching;
  final List<CartItem> items;
  final int foodSubtotalVnd;
  final int shippingFeeVnd;
  final int priorityFeeVnd;
  final int surchargeVnd;
  final int discountVnd;
  final int grandTotalVnd;
  final int etaMinutes;
  final List<String> appliedVoucherCodes;
  final PaymentInfo payment;
  final DeliveryAddress deliveryAddress;
  final String? groupRoomName;
  final String? groupInviteCode;
  final List<OrderMemberSplit> memberSplits;
  final String? surchargeReason;
  final OrderIssueReport? issueReport;

  WarmthStatus computeWarmth(DateTime now) {
    if (packedAt == null) return WarmthStatus.hot;
    final elapsedMinutes = now.difference(packedAt!).inMinutes;
    final adjusted =
        batching.extraStopsCount == 0 ? elapsedMinutes - 4 : elapsedMinutes;
    if (adjusted <= 12) return WarmthStatus.hot;
    if (adjusted <= 22) return WarmthStatus.warm;
    return WarmthStatus.cooling;
  }

  static Voucher buildCompensationVoucher({
    required IssueType type,
    required String orderId,
    required DateTime now,
  }) {
    final suffix = orderId.length >= 4
        ? orderId.substring(orderId.length - 4).toUpperCase()
        : orderId.toUpperCase();
    final code = '${type.codePrefix}-$suffix';
    return Voucher(
      id: 'comp_${orderId}_${type.name}',
      code: code,
      title: 'Hoàn bù ${type.compensationVnd ~/ 1000}K — ${type.labelVi}',
      description: 'Tự động cấp ngay, áp dụng đơn từ 0đ và cộng dồn với mã khác.',
      category: VoucherCategory.payment,
      minOrderVnd: 0,
      flatDiscountVnd: type.compensationVnd,
      stackable: true,
      expiresAt: now.add(const Duration(days: 14)),
      isCompensation: true,
    );
  }

  FoodOrder copyWith({
    DateTime? packedAt,
    OrderStatus? status,
    OrderIssueReport? issueReport,
    List<OrderMemberSplit>? memberSplits,
  }) {
    return FoodOrder(
      id: id,
      restaurantId: restaurantId,
      restaurantName: restaurantName,
      createdAt: createdAt,
      packedAt: packedAt ?? this.packedAt,
      deliveryMode: deliveryMode,
      status: status ?? this.status,
      batching: batching,
      items: items,
      foodSubtotalVnd: foodSubtotalVnd,
      shippingFeeVnd: shippingFeeVnd,
      priorityFeeVnd: priorityFeeVnd,
      surchargeVnd: surchargeVnd,
      discountVnd: discountVnd,
      grandTotalVnd: grandTotalVnd,
      etaMinutes: etaMinutes,
      appliedVoucherCodes: appliedVoucherCodes,
      payment: payment,
      deliveryAddress: deliveryAddress,
      groupRoomName: groupRoomName,
      groupInviteCode: groupInviteCode,
      memberSplits: memberSplits ?? this.memberSplits,
      surchargeReason: surchargeReason,
      issueReport: issueReport ?? this.issueReport,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'createdAt': createdAt.toIso8601String(),
    'packedAt': packedAt?.toIso8601String(),
    'deliveryMode': deliveryMode.name,
    'status': status.name,
    'batching': batching.toJson(),
    'items': items.map((e) => e.toJson()).toList(),
    'foodSubtotalVnd': foodSubtotalVnd,
    'shippingFeeVnd': shippingFeeVnd,
    'priorityFeeVnd': priorityFeeVnd,
    'surchargeVnd': surchargeVnd,
    'discountVnd': discountVnd,
    'grandTotalVnd': grandTotalVnd,
    'etaMinutes': etaMinutes,
    'appliedVoucherCodes': appliedVoucherCodes,
    'payment': payment.toJson(),
    'deliveryAddress': deliveryAddress.toJson(),
    'groupRoomName': groupRoomName,
    'groupInviteCode': groupInviteCode,
    'memberSplits': memberSplits.map((e) => e.toJson()).toList(),
    'surchargeReason': surchargeReason,
    'issueReport': issueReport?.toJson(),
  };

  factory FoodOrder.fromJson(Map<String, dynamic> json) {
    return FoodOrder(
      id: json['id'] as String,
      restaurantId: json['restaurantId'] as String,
      restaurantName: json['restaurantName'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      packedAt: json['packedAt'] != null
          ? DateTime.parse(json['packedAt'] as String)
          : null,
      deliveryMode: DeliveryMode.values.byName(json['deliveryMode'] as String),
      status: OrderStatus.values.byName(json['status'] as String),
      batching: BatchingInfo.fromJson(json['batching'] as Map<String, dynamic>),
      items: (json['items'] as List<dynamic>)
          .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      foodSubtotalVnd: (json['foodSubtotalVnd'] as num).toInt(),
      shippingFeeVnd: (json['shippingFeeVnd'] as num).toInt(),
      priorityFeeVnd: (json['priorityFeeVnd'] as num).toInt(),
      surchargeVnd: (json['surchargeVnd'] as num).toInt(),
      discountVnd: (json['discountVnd'] as num).toInt(),
      grandTotalVnd: (json['grandTotalVnd'] as num).toInt(),
      etaMinutes: (json['etaMinutes'] as num).toInt(),
      appliedVoucherCodes: (json['appliedVoucherCodes'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      payment: json['payment'] != null
          ? PaymentInfo.fromJson(json['payment'] as Map<String, dynamic>)
          : const PaymentInfo(method: PaymentMethod.cash, isPaid: false),
      deliveryAddress: json['deliveryAddress'] != null
          ? DeliveryAddress.fromJson(
              json['deliveryAddress'] as Map<String, dynamic>,
            )
          : DeliveryAddress.defaultHome,
      groupRoomName: json['groupRoomName'] as String?,
      groupInviteCode: json['groupInviteCode'] as String?,
      memberSplits: (json['memberSplits'] as List<dynamic>? ?? const [])
          .map((e) => OrderMemberSplit.fromJson(e as Map<String, dynamic>))
          .toList(),
      surchargeReason: json['surchargeReason'] as String?,
      issueReport: json['issueReport'] != null
          ? OrderIssueReport.fromJson(
              json['issueReport'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}

