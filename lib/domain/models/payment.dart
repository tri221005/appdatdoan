enum PaymentMethod {
  vietQrBank(
    'Chuyển khoản Ngân hàng (VietQR)',
    'Quét mã QR 24/7 · 0đ phí · Tự áp mã thanh toán',
  ),
  linkedBankCard(
    'Tài khoản Ngân hàng liên kết',
    'Trừ trực tiếp qua NAPAS · Xác thực OTP nhanh',
  ),
  hybridBankCash(
    'Kết hợp Ngân hàng + Tiền mặt',
    'Nhập số tiền chuyển khoản VietQR & tiền mặt đưa tài xế',
  ),
  cash(
    'Tiền mặt khi nhận hàng (COD)',
    'Trả trực tiếp cho tài xế khi nhận món',
  );

  const PaymentMethod(this.labelVi, this.subtitleVi);
  final String labelVi;
  final String subtitleVi;

  bool get isCashless => this != PaymentMethod.cash;
  bool get usesBank => this != PaymentMethod.cash;
}

class HybridPaymentSplit {
  const HybridPaymentSplit({
    required this.bankAmountVnd,
    required this.cashAmountVnd,
    required this.grandTotalVnd,
  });

  final int bankAmountVnd;
  final int cashAmountVnd;
  final int grandTotalVnd;

  bool get isValid =>
      grandTotalVnd > 0 &&
      bankAmountVnd > 0 &&
      cashAmountVnd > 0 &&
      bankAmountVnd + cashAmountVnd == grandTotalVnd;

  String? get validationErrorVi {
    if (grandTotalVnd <= 0) return 'Tổng đơn hàng không hợp lệ.';
    if (bankAmountVnd <= 0) {
      return 'Số tiền chuyển khoản ngân hàng phải lớn hơn 0đ.';
    }
    if (cashAmountVnd <= 0) {
      return 'Số tiền mặt phải lớn hơn 0đ (hoặc chọn 100% VietQR).';
    }
    final sum = bankAmountVnd + cashAmountVnd;
    if (sum != grandTotalVnd) {
      return 'Tổng tiền ngân hàng + tiền mặt phải bằng chính xác tổng đơn.';
    }
    return null;
  }

  /// Computes a clean default 50/50 split (rounded to 1.000đ when possible)
  /// so sum always equals [grandTotalVnd].
  static HybridPaymentSplit defaultForTotal(int grandTotalVnd) {
    if (grandTotalVnd <= 1) {
      return HybridPaymentSplit(
        bankAmountVnd: grandTotalVnd > 0 ? grandTotalVnd : 0,
        cashAmountVnd: 0,
        grandTotalVnd: grandTotalVnd,
      );
    }
    var bank = ((grandTotalVnd / 2) / 1000).round() * 1000;
    if (bank <= 0 || bank >= grandTotalVnd) {
      bank = grandTotalVnd ~/ 2;
    }
    return HybridPaymentSplit(
      bankAmountVnd: bank,
      cashAmountVnd: grandTotalVnd - bank,
      grandTotalVnd: grandTotalVnd,
    );
  }

  /// Given user-entered [bankAmountVnd], computes matching cash remainder.
  static HybridPaymentSplit fromBankInput({
    required int grandTotalVnd,
    required int bankAmountVnd,
  }) {
    final safeBank = bankAmountVnd < 0 ? 0 : bankAmountVnd;
    final cash = grandTotalVnd - safeBank;
    return HybridPaymentSplit(
      bankAmountVnd: safeBank,
      cashAmountVnd: cash < 0 ? 0 : cash,
      grandTotalVnd: grandTotalVnd,
    );
  }

  /// Given user-entered [cashAmountVnd], computes matching bank remainder.
  static HybridPaymentSplit fromCashInput({
    required int grandTotalVnd,
    required int cashAmountVnd,
  }) {
    final safeCash = cashAmountVnd < 0 ? 0 : cashAmountVnd;
    final bank = grandTotalVnd - safeCash;
    return HybridPaymentSplit(
      bankAmountVnd: bank < 0 ? 0 : bank,
      cashAmountVnd: safeCash,
      grandTotalVnd: grandTotalVnd,
    );
  }
}

class VietnameseBank {
  const VietnameseBank({
    required this.code,
    required this.shortName,
    required this.fullName,
    required this.napasBin,
    required this.accentColorValue,
    required this.linkedAccountMask,
  });

  final String code;
  final String shortName;
  final String fullName;
  final String napasBin;
  final int accentColorValue;
  final String linkedAccountMask;

  static const List<VietnameseBank> supported = [
    VietnameseBank(
      code: 'VCB',
      shortName: 'Vietcombank',
      fullName: 'TMCP Ngoại Thương Việt Nam',
      napasBin: '970436',
      accentColorValue: 0xFF006B3E,
      linkedAccountMask: '**** 8821',
    ),
    VietnameseBank(
      code: 'MB',
      shortName: 'MB Bank',
      fullName: 'TMCP Quân Đội',
      napasBin: '970422',
      accentColorValue: 0xFF141ED2,
      linkedAccountMask: '**** 4829',
    ),
    VietnameseBank(
      code: 'TCB',
      shortName: 'Techcombank',
      fullName: 'TMCP Kỹ Thương Việt Nam',
      napasBin: '970407',
      accentColorValue: 0xFFD91E2A,
      linkedAccountMask: '**** 3310',
    ),
    VietnameseBank(
      code: 'ACB',
      shortName: 'ACB',
      fullName: 'TMCP Á Châu',
      napasBin: '970416',
      accentColorValue: 0xFF005BAA,
      linkedAccountMask: '**** 5904',
    ),
    VietnameseBank(
      code: 'BIDV',
      shortName: 'BIDV',
      fullName: 'TMCP Đầu Tư & Phát Triển VN',
      napasBin: '970418',
      accentColorValue: 0xFF1B4F9C,
      linkedAccountMask: '**** 7742',
    ),
    VietnameseBank(
      code: 'VPB',
      shortName: 'VPBank',
      fullName: 'TMCP Việt Nam Thịnh Vượng',
      napasBin: '970432',
      accentColorValue: 0xFF008848,
      linkedAccountMask: '**** 1208',
    ),
  ];

  static VietnameseBank byCode(String code) => supported.firstWhere(
        (bank) => bank.code == code,
        orElse: () => supported.first,
      );
}

class PaymentInfo {
  const PaymentInfo({
    required this.method,
    required this.isPaid,
    this.bankCode,
    this.bankName,
    this.transferReference,
    this.bankAmountVnd,
    this.cashAmountVnd,
    this.paidAt,
  });

  final PaymentMethod method;
  final bool isPaid;
  final String? bankCode;
  final String? bankName;
  final String? transferReference;
  final int? bankAmountVnd;
  final int? cashAmountVnd;
  final DateTime? paidAt;

  String get summaryVi {
    if (method == PaymentMethod.cash) {
      return 'Thanh toán tiền mặt (COD)';
    }
    final bankLabel = bankName ?? bankCode ?? 'Ngân hàng';
    if (method == PaymentMethod.hybridBankCash) {
      return 'Kết hợp VietQR $bankLabel + Tiền mặt COD';
    }
    final status = isPaid ? 'Đã thanh toán' : 'Chờ xác nhận';
    return '$status · ${method == PaymentMethod.vietQrBank ? 'VietQR' : 'NAPAS'} $bankLabel';
  }

  Map<String, dynamic> toJson() => {
    'method': method.name,
    'isPaid': isPaid,
    'bankCode': bankCode,
    'bankName': bankName,
    'transferReference': transferReference,
    'bankAmountVnd': bankAmountVnd,
    'cashAmountVnd': cashAmountVnd,
    'paidAt': paidAt?.toIso8601String(),
  };

  factory PaymentInfo.fromJson(Map<String, dynamic> json) {
    return PaymentInfo(
      method: PaymentMethod.values.firstWhere(
        (m) => m.name == json['method'],
        orElse: () => PaymentMethod.cash,
      ),
      isPaid: json['isPaid'] as bool? ?? false,
      bankCode: json['bankCode'] as String?,
      bankName: json['bankName'] as String?,
      transferReference: json['transferReference'] as String?,
      bankAmountVnd: (json['bankAmountVnd'] as num?)?.toInt(),
      cashAmountVnd: (json['cashAmountVnd'] as num?)?.toInt(),
      paidAt: json['paidAt'] != null
          ? DateTime.parse(json['paidAt'] as String)
          : null,
    );
  }
}

