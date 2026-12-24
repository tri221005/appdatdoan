enum VoucherCategory {
  shop('Quán'),
  shipping('Giao hàng'),
  payment('Thanh toán');

  const VoucherCategory(this.labelVi);
  final String labelVi;
}

class Voucher {
  const Voucher({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.category,
    required this.minOrderVnd,
    required this.expiresAt,
    this.flatDiscountVnd,
    this.percentOff,
    this.maxDiscountVnd,
    this.stackable = true,
    this.restaurantId,
    this.isUsed = false,
    this.isCompensation = false,
  });

  final String id;
  final String code;
  final String title;
  final String description;
  final VoucherCategory category;
  final int minOrderVnd;
  final int? flatDiscountVnd;
  final int? percentOff;
  final int? maxDiscountVnd;
  final bool stackable;
  final String? restaurantId;
  final DateTime expiresAt;
  final bool isUsed;
  final bool isCompensation;

  int calculateDiscountFor(int eligibleBaseVnd) {
    if (eligibleBaseVnd <= 0) return 0;
    int raw = 0;
    if (flatDiscountVnd != null) {
      raw = flatDiscountVnd!;
    } else if (percentOff != null) {
      raw = (eligibleBaseVnd * percentOff!) ~/ 100;
      if (maxDiscountVnd != null && raw > maxDiscountVnd!) {
        raw = maxDiscountVnd!;
      }
    }
    if (raw < 0) return 0;
    return raw > eligibleBaseVnd ? eligibleBaseVnd : raw;
  }

  Voucher copyWith({
    bool? isUsed,
  }) {
    return Voucher(
      id: id,
      code: code,
      title: title,
      description: description,
      category: category,
      minOrderVnd: minOrderVnd,
      expiresAt: expiresAt,
      flatDiscountVnd: flatDiscountVnd,
      percentOff: percentOff,
      maxDiscountVnd: maxDiscountVnd,
      stackable: stackable,
      restaurantId: restaurantId,
      isUsed: isUsed ?? this.isUsed,
      isCompensation: isCompensation,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'title': title,
    'description': description,
    'category': category.name,
    'minOrderVnd': minOrderVnd,
    'flatDiscountVnd': flatDiscountVnd,
    'percentOff': percentOff,
    'maxDiscountVnd': maxDiscountVnd,
    'stackable': stackable,
    'restaurantId': restaurantId,
    'expiresAt': expiresAt.toIso8601String(),
    'isUsed': isUsed,
    'isCompensation': isCompensation,
  };

  factory Voucher.fromJson(Map<String, dynamic> json) {
    return Voucher(
      id: json['id'] as String,
      code: json['code'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      category: VoucherCategory.values.byName(json['category'] as String),
      minOrderVnd: (json['minOrderVnd'] as num).toInt(),
      flatDiscountVnd: (json['flatDiscountVnd'] as num?)?.toInt(),
      percentOff: (json['percentOff'] as num?)?.toInt(),
      maxDiscountVnd: (json['maxDiscountVnd'] as num?)?.toInt(),
      stackable: json['stackable'] as bool? ?? true,
      restaurantId: json['restaurantId'] as String?,
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      isUsed: json['isUsed'] as bool? ?? false,
      isCompensation: json['isCompensation'] as bool? ?? false,
    );
  }
}

