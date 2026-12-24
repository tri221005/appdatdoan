import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/cart.dart';
import '../../../domain/models/payment.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/address_picker_sheet.dart';
import '../../core/widgets/food_widgets.dart';
import 'bank_payment_sheet.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  bool _placingOrder = false;
  final TextEditingController _bankAmountController = TextEditingController();
  final TextEditingController _cashAmountController = TextEditingController();
  int? _lastSyncedGrandTotal;
  int? _lastSyncedBankAmount;

  @override
  void dispose() {
    _bankAmountController.dispose();
    _cashAmountController.dispose();
    super.dispose();
  }

  void _syncHybridControllers(HybridPaymentSplit split) {
    if (_lastSyncedGrandTotal == split.grandTotalVnd &&
        _lastSyncedBankAmount == split.bankAmountVnd) {
      return;
    }
    _lastSyncedGrandTotal = split.grandTotalVnd;
    _lastSyncedBankAmount = split.bankAmountVnd;
    final bankText = '${split.bankAmountVnd}';
    final cashText = '${split.cashAmountVnd}';
    if (_bankAmountController.text != bankText) {
      _bankAmountController.text = bankText;
    }
    if (_cashAmountController.text != cashText) {
      _cashAmountController.text = cashText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final pricing = ref.watch(cartPricingProvider);
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (cart.isEmpty || pricing == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thanh toán minh bạch')),
        body: EmptyStateView(
          icon: Icons.receipt_long_outlined,
          title: 'Chưa có món để thanh toán',
          subtitle: 'Hãy thêm ít nhất một món vào giỏ hàng trước.',
          actionLabel: 'Về trang chủ',
          onAction: () => context.go('/home'),
        ),
      );
    }

    final breakdown = pricing.breakdown;
    final selectedBank = VietnameseBank.byCode(cart.selectedBankCode);
    final deliveryAddress = ref.watch(deliveryAddressProvider).selected;
    final liveDistanceKm = ref.watch(deliveryRouteEngineProvider).distanceKmTo(
          restaurantId: pricing.restaurant.id,
          address: deliveryAddress,
          fallbackKm: pricing.restaurant.distanceKm,
        );

    final hybridSplit = cart.hybridBankAmountVnd == null
        ? HybridPaymentSplit.defaultForTotal(breakdown.grandTotalVnd)
        : HybridPaymentSplit.fromBankInput(
            grandTotalVnd: breakdown.grandTotalVnd,
            bankAmountVnd: cart.hybridBankAmountVnd!,
          );
    if (cart.paymentMethod == PaymentMethod.hybridBankCash) {
      _syncHybridControllers(hybridSplit);
    }
    final canSubmitHybrid =
        cart.paymentMethod != PaymentMethod.hybridBankCash ||
            hybridSplit.isValid;

    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán minh bạch')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          120,
        ),
        children: [
          // Delivery Address Card (editable right at Checkout!).
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: cs.primaryContainer,
                child: Icon(
                  Icons.location_on_rounded,
                  color: cs.onPrimaryContainer,
                ),
              ),
              title: Text(
                'Giao tới · ${deliveryAddress.label}',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                deliveryAddress.note != null
                    ? '${deliveryAddress.fullAddress}\nGhi chú: ${deliveryAddress.note}'
                    : deliveryAddress.fullAddress,
              ),
              trailing: TextButton(
                onPressed: () => showAddressPickerSheet(context),
                child: const Text('Đổi'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 1-Tap Side-by-Side Delivery Mode Comparison.
          Text(
            'Chọn phương thức giao (So sánh 1 chạm)',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...pricing.modeQuotes.map((quote) {
            final selected = quote.deliveryMode == breakdown.deliveryMode;
            final badge = switch (quote.deliveryMode) {
              DeliveryMode.priority => '0 ghép đơn · Giữ nóng',
              DeliveryMode.pickup => 'Tiết kiệm 100% ship',
              DeliveryMode.standard => 'Có thể ghép 1 đơn',
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                color: selected
                    ? cs.primaryContainer.withValues(alpha: 0.55)
                    : cs.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: BorderSide(
                    color: selected ? cs.primary : cs.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: () => ref
                      .read(cartProvider.notifier)
                      .setDeliveryMode(quote.deliveryMode),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected ? cs.primary : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    quote.deliveryMode.labelVi,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: cs.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        badge,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Dự kiến ${formatEta(quote.etaMinutes)} · ${quote.deliveryMode.subtitleVi}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        VndPriceText(
                          quote.grandTotalVnd,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: selected ? cs.primary : cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.md),

          // Bank & Payment Method Selector (with transparent VietQR promo indicator).
          Text(
            'Phương thức thanh toán',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...PaymentMethod.values.map((method) {
            final selected = cart.paymentMethod == method;
            final icon = switch (method) {
              PaymentMethod.vietQrBank => Icons.qr_code_2_rounded,
              PaymentMethod.linkedBankCard => Icons.account_balance_rounded,
              PaymentMethod.hybridBankCash =>
                Icons.account_balance_wallet_outlined,
              PaymentMethod.cash => Icons.payments_outlined,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                color: selected
                    ? cs.primaryContainer.withValues(alpha: 0.45)
                    : cs.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  side: BorderSide(
                    color: selected ? cs.primary : cs.outlineVariant,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: () => ref
                      .read(cartProvider.notifier)
                      .setPaymentMethod(method),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Icon(
                          icon,
                          color: selected ? cs.primary : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                method.labelVi,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                method.subtitleVi,
                                style: textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected ? cs.primary : cs.outline,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          if (cart.paymentMethod.isCashless) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Chọn ngân hàng thanh toán:',
              style: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: VietnameseBank.supported.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final bank = VietnameseBank.supported[index];
                  final selected = cart.selectedBankCode == bank.code;
                  return ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: Color(bank.accentColorValue),
                      child: Text(
                        bank.code.substring(0, 1),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    label: Text(
                      bank.shortName,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
                    selected: selected,
                    onSelected: (_) => ref
                        .read(cartProvider.notifier)
                        .setSelectedBankCode(bank.code),
                  );
                },
              ),
            ),
            if (cart.paymentMethod == PaymentMethod.hybridBankCash) ...[
              const SizedBox(height: AppSpacing.md),
              _HybridPaymentInputCard(
                grandTotalVnd: breakdown.grandTotalVnd,
                bankCode: selectedBank.code,
                split: hybridSplit,
                bankController: _bankAmountController,
                cashController: _cashAmountController,
                onBankChanged: (raw) {
                  final parsed = int.tryParse(raw.trim()) ?? 0;
                  final next = HybridPaymentSplit.fromBankInput(
                    grandTotalVnd: breakdown.grandTotalVnd,
                    bankAmountVnd: parsed,
                  );
                  _lastSyncedGrandTotal = next.grandTotalVnd;
                  _lastSyncedBankAmount = next.bankAmountVnd;
                  _cashAmountController.text = '${next.cashAmountVnd}';
                  ref
                      .read(cartProvider.notifier)
                      .setHybridBankAmountVnd(next.bankAmountVnd);
                },
                onCashChanged: (raw) {
                  final parsed = int.tryParse(raw.trim()) ?? 0;
                  final next = HybridPaymentSplit.fromCashInput(
                    grandTotalVnd: breakdown.grandTotalVnd,
                    cashAmountVnd: parsed,
                  );
                  _lastSyncedGrandTotal = next.grandTotalVnd;
                  _lastSyncedBankAmount = next.bankAmountVnd;
                  _bankAmountController.text = '${next.bankAmountVnd}';
                  ref
                      .read(cartProvider.notifier)
                      .setHybridBankAmountVnd(next.bankAmountVnd);
                },
                onSelectPresetBank: (bankAmount) {
                  _lastSyncedGrandTotal = null;
                  _lastSyncedBankAmount = null;
                  ref
                      .read(cartProvider.notifier)
                      .setHybridBankAmountVnd(bankAmount);
                },
              ),
            ],
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: cs.secondaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: cs.onSecondaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Mẹo tiết kiệm: Chọn Ngân hàng (VietQR / NAPAS) để tự động áp mã VIETQR10 giảm thêm 10% (tối đa 20k).',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),

          // Expandable All-In Cost Breakdown (Zero hidden fees!).
          Card(
            child: ExpansionTile(
              initiallyExpanded: true,
              title: Text(
                'Minh bạch chi phí chi tiết',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text('Cam kết 0đ phí nền tảng & 0đ phí đóng gói ẩn'),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              children: [
                _BreakdownRow(
                  label: 'Tiền món (${cart.totalQuantity} món)',
                  amountVnd: breakdown.foodSubtotalVnd,
                ),
                _BreakdownRow(
                  label: 'Phí giao (${formatDistanceKm(liveDistanceKm)})',
                  amountVnd: breakdown.shippingFeeVnd,
                ),
                if (breakdown.priorityFeeVnd > 0)
                  _BreakdownRow(
                    label: 'Ưu tiên đi thẳng (0 ghép đơn)',
                    amountVnd: breakdown.priorityFeeVnd,
                  ),
                if (breakdown.surchargeVnd > 0) ...[
                  _BreakdownRow(
                    label: 'Phụ phí thời tiết / cao điểm',
                    amountVnd: breakdown.surchargeVnd,
                    highlightColor: cs.secondary,
                  ),
                  if (breakdown.surchargeReason != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '↳ ${breakdown.surchargeReason}',
                          style: textTheme.labelSmall?.copyWith(
                            color: cs.secondary,
                          ),
                        ),
                      ),
                    ),
                ],
                _BreakdownRow(
                  label: 'Phí nền tảng & đóng gói',
                  amountVnd: breakdown.packagingFeeVnd,
                  highlightColor: cs.primary,
                ),
                if (breakdown.shopDiscountVnd > 0)
                  _BreakdownRow(
                    label: 'Giảm giá Quán',
                    amountVnd: -breakdown.shopDiscountVnd,
                    highlightColor: cs.primary,
                  ),
                if (breakdown.shippingDiscountVnd > 0)
                  _BreakdownRow(
                    label: 'Giảm phí Giao hàng',
                    amountVnd: -breakdown.shippingDiscountVnd,
                    highlightColor: cs.primary,
                  ),
                if (breakdown.paymentDiscountVnd > 0)
                  _BreakdownRow(
                    label: 'Giảm Thanh toán / Hoàn bù',
                    amountVnd: -breakdown.paymentDiscountVnd,
                    highlightColor: cs.primary,
                  ),
                const Divider(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tổng thanh toán thực tế',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    VndPriceText(
                      breakdown.grandTotalVnd,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: cs.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Split-bill summary recap.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bảng chia tiền nhóm (${pricing.splitBill.shares.length} người)',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...pricing.splitBill.shares.map(
                    (share) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${share.memberName} (${share.itemCount} món)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          VndPriceText(
                            share.netPayableVnd,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: FilledButton(
            onPressed: (_placingOrder || !canSubmitHybrid)
                ? null
                : () async {
                    PaymentInfo? confirmedPayment;
                    if (cart.paymentMethod == PaymentMethod.hybridBankCash) {
                      final refCode =
                          'BEPNHANH ${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                      confirmedPayment = await showBankPaymentSheet(
                        context: context,
                        method: PaymentMethod.hybridBankCash,
                        bank: selectedBank,
                        amountVnd: hybridSplit.bankAmountVnd,
                        cashRemainderVnd: hybridSplit.cashAmountVnd,
                        reference: refCode,
                      );
                      if (confirmedPayment == null || !context.mounted) return;
                    } else if (cart.paymentMethod.isCashless) {
                      final refCode =
                          'BEPNHANH ${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                      confirmedPayment = await showBankPaymentSheet(
                        context: context,
                        method: cart.paymentMethod,
                        bank: selectedBank,
                        amountVnd: breakdown.grandTotalVnd,
                        reference: refCode,
                      );
                      if (confirmedPayment == null || !context.mounted) return;
                    } else {
                      confirmedPayment = PaymentInfo(
                        method: PaymentMethod.cash,
                        isPaid: false,
                        cashAmountVnd: breakdown.grandTotalVnd,
                      );
                    }

                    setState(() => _placingOrder = true);
                    final order = await ref
                        .read(ordersProvider.notifier)
                        .placeOrder(
                          pricing,
                          cart,
                          payment: confirmedPayment,
                        );
                    if (!context.mounted) return;
                    context.go('/order/${order.id}');
                  },
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _placingOrder
                        ? 'Đang gửi đơn...'
                        : switch (cart.paymentMethod) {
                            PaymentMethod.vietQrBank =>
                              'Thanh toán VietQR (${selectedBank.code})',
                            PaymentMethod.linkedBankCard =>
                              'Thanh toán ${selectedBank.shortName}',
                            PaymentMethod.hybridBankCash =>
                              'CK ${formatVnd(hybridSplit.bankAmountVnd)} + TM ${formatVnd(hybridSplit.cashAmountVnd)}',
                            PaymentMethod.cash => 'Đặt đơn (Tiền mặt)',
                          },
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                VndPriceText(
                  breakdown.grandTotalVnd,
                  style: textTheme.titleSmall?.copyWith(
                    color: cs.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HybridPaymentInputCard extends StatelessWidget {
  const _HybridPaymentInputCard({
    required this.grandTotalVnd,
    required this.bankCode,
    required this.split,
    required this.bankController,
    required this.cashController,
    required this.onBankChanged,
    required this.onCashChanged,
    required this.onSelectPresetBank,
  });

  final int grandTotalVnd;
  final String bankCode;
  final HybridPaymentSplit split;
  final TextEditingController bankController;
  final TextEditingController cashController;
  final ValueChanged<String> onBankChanged;
  final ValueChanged<String> onCashChanged;
  final ValueChanged<int?> onSelectPresetBank;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final quickBankOptions = [20000, 30000, 50000, 100000]
        .where((v) => v < grandTotalVnd)
        .toList();

    return Card(
      color: cs.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded, size: 18, color: cs.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Chia số tiền Ngân hàng & Tiền mặt',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                VndPriceText(
                  grandTotalVnd,
                  style: textTheme.labelLarge?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: bankController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: onBankChanged,
              decoration: InputDecoration(
                labelText: 'Số tiền chuyển khoản $bankCode (đ)',
                prefixIcon: const Icon(Icons.qr_code_2_rounded, size: 20),
                suffixText: 'đ',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: cashController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: onCashChanged,
              decoration: const InputDecoration(
                labelText: 'Số tiền mặt đưa tài xế (đ)',
                prefixIcon: Icon(Icons.payments_outlined, size: 20),
                suffixText: 'đ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Chia 50 / 50'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onSelectPresetBank(null),
                ),
                ...quickBankOptions.map(
                  (amount) => ActionChip(
                    label: Text('CK ${amount ~/ 1000}k'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onSelectPresetBank(amount),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: split.isValid
                    ? cs.primaryContainer.withValues(alpha: 0.55)
                    : cs.errorContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  Icon(
                    split.isValid
                        ? Icons.check_circle_outline_rounded
                        : Icons.error_outline_rounded,
                    size: 18,
                    color: split.isValid
                        ? cs.onPrimaryContainer
                        : cs.onErrorContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      split.isValid
                          ? 'Hợp lệ: CK ${formatVnd(split.bankAmountVnd)} ($bankCode) + Tiền mặt ${formatVnd(split.cashAmountVnd)} = ${formatVnd(grandTotalVnd)}'
                          : split.validationErrorVi!,
                      style: textTheme.bodySmall?.copyWith(
                        color: split.isValid
                            ? cs.onPrimaryContainer
                            : cs.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.amountVnd,
    this.highlightColor,
  });

  final String label;
  final int amountVnd;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(color: highlightColor),
            ),
          ),
          VndPriceText(
            amountVnd,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}

