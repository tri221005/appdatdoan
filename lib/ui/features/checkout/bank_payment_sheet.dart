import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../domain/models/payment.dart';
import '../../../domain/services/vietqr_builder.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';

Future<PaymentInfo?> showBankPaymentSheet({
  required BuildContext context,
  required PaymentMethod method,
  required VietnameseBank bank,
  required int amountVnd,
  required String reference,
  int? cashRemainderVnd,
}) {
  return showModalBottomSheet<PaymentInfo>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _BankPaymentSheet(
      method: method,
      bank: bank,
      amountVnd: amountVnd,
      reference: reference,
      cashRemainderVnd: cashRemainderVnd,
    ),
  );
}

class _BankPaymentSheet extends ConsumerStatefulWidget {
  const _BankPaymentSheet({
    required this.method,
    required this.bank,
    required this.amountVnd,
    required this.reference,
    this.cashRemainderVnd,
  });

  final PaymentMethod method;
  final VietnameseBank bank;
  final int amountVnd;
  final String reference;
  final int? cashRemainderVnd;

  @override
  ConsumerState<_BankPaymentSheet> createState() => _BankPaymentSheetState();
}

class _BankPaymentSheetState extends ConsumerState<_BankPaymentSheet> {
  final TextEditingController _otpController = TextEditingController();
  bool _verifying = false;
  String? _otpError;
  int _secondsLeft = 15 * 60;
  Timer? _countdownTimer;

  bool get _isQrFlow =>
      widget.method == PaymentMethod.vietQrBank ||
      widget.method == PaymentMethod.hybridBankCash;

  @override
  void initState() {
    super.initState();
    if (_isQrFlow) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          _countdownTimer?.cancel();
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  String get _formattedCountdown {
    final m = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _confirmPayment() async {
    if (widget.method == PaymentMethod.linkedBankCard) {
      final otp = _otpController.text.trim();
      if (otp.length != 6 || int.tryParse(otp) == null) {
        setState(() => _otpError = 'Vui lòng nhập đủ 6 chữ số OTP ngân hàng.');
        return;
      }
    }

    setState(() {
      _otpError = null;
      _verifying = true;
    });

    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;

    Navigator.of(context).pop(
      PaymentInfo(
        method: widget.method,
        isPaid: true,
        bankCode: widget.bank.code,
        bankName: widget.bank.shortName,
        transferReference: widget.reference,
        bankAmountVnd: widget.amountVnd,
        cashAmountVnd: widget.cashRemainderVnd ?? 0,
        paidAt: DateTime.now(),
      ),
    );
  }

  Future<void> _copyText(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã sao chép $label: $value')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final qrBuilder = ref.watch(vietQrBuilderProvider);
    final bankColor = Color(widget.bank.accentColorValue);

    final qrPayload = qrBuilder.buildPayload(
      bank: widget.bank,
      amountVnd: widget.amountVnd,
      reference: widget.reference,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: bankColor,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    widget.bank.code,
                    style: textTheme.labelMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isQrFlow
                            ? 'Chuyển khoản VietQR · ${widget.bank.shortName}'
                            : 'Thanh toán qua ${widget.bank.shortName}',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.bank.fullName} · 0đ phí giao dịch',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            if (widget.cashRemainderVnd != null &&
                widget.cashRemainderVnd! > 0) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: cs.onSecondaryContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Chuyển khoản trước ${formatVnd(widget.amountVnd)} · Còn lại ${formatVnd(widget.cashRemainderVnd!)} trả tiền mặt cho tài xế khi nhận món.',
                        style: textTheme.bodySmall?.copyWith(
                          color: cs.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            if (_isQrFlow) ...[
              // Real EMVCo / NAPAS VietQR Code Card.
              Center(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      QrImageView(
                        data: qrPayload,
                        version: QrVersions.auto,
                        size: 186,
                        backgroundColor: Colors.white,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'VietQR · NAPAS 247 · Hiệu lực $_formattedCountdown',
                        style: textTheme.labelSmall?.copyWith(
                          color: const Color(0xFF1E293B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      _CopyInfoRow(
                        label: 'Ngân hàng nhận',
                        value: '${widget.bank.shortName} (BIN ${widget.bank.napasBin})',
                      ),
                      _CopyInfoRow(
                        label: 'Số tài khoản',
                        value: VietQrBuilder.merchantAccountNumber,
                        onCopy: () => _copyText(
                          'Số tài khoản',
                          VietQrBuilder.merchantAccountNumber,
                        ),
                      ),
                      const _CopyInfoRow(
                        label: 'Chủ tài khoản',
                        value: VietQrBuilder.merchantAccountHolder,
                      ),
                      _CopyInfoRow(
                        label: 'Số tiền',
                        value: formatVnd(widget.amountVnd),
                        highlight: true,
                        onCopy: () => _copyText(
                          'Số tiền',
                          '${widget.amountVnd}',
                        ),
                      ),
                      _CopyInfoRow(
                        label: 'Nội dung CK',
                        value: widget.reference,
                        highlight: true,
                        onCopy: () => _copyText(
                          'Nội dung CK',
                          widget.reference,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              // Linked Bank Account (NAPAS OTP) Flow.
              Card(
                color: cs.primaryContainer.withValues(alpha: 0.45),
                child: ListTile(
                  leading: Icon(Icons.account_balance_rounded, color: cs.primary),
                  title: Text(
                    '${widget.bank.shortName} · ${widget.bank.linkedAccountMask}',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: const Text('Đã liên kết qua cổng NAPAS · 0đ phí'),
                  trailing: VndPriceText(
                    widget.amountVnd,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cs.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Mã xác thực Smart OTP (6 số)',
                  hintText: 'Nhập 6 chữ số OTP từ app ngân hàng',
                  errorText: _otpError,
                  border: const OutlineInputBorder(),
                  suffixIcon: TextButton(
                    onPressed: () {
                      _otpController.text = '123456';
                      setState(() => _otpError = null);
                    },
                    child: const Text('Điền nhanh'),
                  ),
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _verifying ? null : _confirmPayment,
                icon: _verifying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_rounded),
                label: Text(
                  _verifying
                      ? 'Đang đối soát giao dịch ngân hàng...'
                      : _isQrFlow
                          ? 'Tôi đã chuyển khoản · ${formatVnd(widget.amountVnd)}'
                          : 'Xác thực OTP & Thanh toán · ${formatVnd(widget.amountVnd)}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CopyInfoRow extends StatelessWidget {
  const _CopyInfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool highlight;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                color: highlight ? cs.primary : cs.onSurface,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Sao chép $label',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 17),
            ),
        ],
      ),
    );
  }
}

