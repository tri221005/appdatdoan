import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/order.dart';
import '../../../domain/models/payment.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';
import '../group/group_room_sheet.dart';
import 'live_delivery_map.dart';

class OrderTrackingScreen extends ConsumerWidget {
  const OrderTrackingScreen({
    super.key,
    required this.orderId,
  });

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    final order = orders.where((o) => o.id == orderId).firstOrNull;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Theo dõi đơn')),
        body: EmptyStateView(
          icon: Icons.search_off_rounded,
          title: 'Không tìm thấy đơn hàng',
          subtitle: 'Đơn #$orderId không tồn tại trong lịch sử.',
          actionLabel: 'Về danh sách đơn',
          onAction: () => context.go('/orders'),
        ),
      );
    }

    final warmth = order.computeWarmth(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: Text('Đơn #${order.id}'),
        leading: IconButton(
          tooltip: 'Về đơn hàng',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/orders');
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // Transparent Route & Batching Visualizer Card.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          order.status.labelVi,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                      ),
                      _WarmthBadge(warmth: warmth),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${order.restaurantName} · Dự kiến ${formatEta(order.etaMinutes)}',
                    style: textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  LiveDeliveryMap(order: order),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: order.batching.extraStopsCount == 0
                          ? cs.primaryContainer.withValues(alpha: 0.65)
                          : cs.secondaryContainer.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          order.batching.extraStopsCount == 0
                              ? Icons.bolt_rounded
                              : Icons.alt_route_rounded,
                          color: order.batching.extraStopsCount == 0
                              ? cs.onPrimaryContainer
                              : cs.onSecondaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            order.batching.summaryVi,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: order.batching.extraStopsCount == 0
                                  ? cs.onPrimaryContainer
                                  : cs.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Live Timeline & Interactive Demo Advance Control.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tiến trình đơn hàng',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (order.status.next != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Tự động cập nhật tiến trình mỗi 8 giây · hoặc tua nhanh bên dưới',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  ...OrderStatus.values.map((step) {
                    final reached = step.index <= order.status.index;
                    final isCurrent = step == order.status;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Icon(
                            reached
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 20,
                            color: reached ? cs.primary : cs.outline,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              step.labelVi,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: isCurrent
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: reached
                                    ? cs.onSurface
                                    : cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (order.status.next != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () => ref
                            .read(ordersProvider.notifier)
                            .advanceOrderStatus(order.id),
                        icon: const Icon(Icons.fast_forward_rounded),
                        label: Text(
                          'Tua nhanh sang bước: ${order.status.next!.labelVi}',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 1-Tap Food Condition Guarantee Card.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, color: cs.secondary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Cam kết chất lượng món · Báo cáo 1 chạm',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (order.issueReport != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Đã hoàn bù tức thì: ${formatVnd(order.issueReport!.compensationVnd)}',
                            style: textTheme.titleSmall?.copyWith(
                              color: cs.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Sự cố: ${order.issueReport!.type.labelVi}\n'
                            'Mã voucher: ${order.issueReport!.issuedVoucherCode} (đã lưu vào Ví mã, tự áp dụng cho đơn kế tiếp).',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Text(
                      'Món bị nguội, đổ vỡ, thiếu món hoặc trễ giờ? Báo ngay trong 1 chạm để nhận mã hoàn bù tự động vào ví, không cần chờ tổng đài.',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _showConditionReportSheet(context, ref, order.id),
                        icon: const Icon(Icons.report_problem_outlined),
                        label: const Text('Báo cáo tình trạng món (Hoàn mã ngay)'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Receipt summary.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chi tiết hóa đơn minh bạch',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Giao tới: ${order.deliveryAddress.label} · ${order.deliveryAddress.fullAddress}',
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity}x ${item.name} (${item.memberName})',
                              style: textTheme.bodySmall,
                            ),
                          ),
                          VndPriceText(
                            item.lineTotalVnd,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: AppSpacing.lg),
                  Row(
                    children: [
                      const Expanded(child: Text('Tổng thanh toán')),
                      const SizedBox(width: 8),
                      VndPriceText(
                        order.grandTotalVnd,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ],
                  ),
                  if (order.payment.method == PaymentMethod.hybridBankCash &&
                      order.payment.bankAmountVnd != null &&
                      order.payment.cashAmountVnd != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '✓ Đã CK VietQR ${order.payment.bankName ?? ''}: ${formatVnd(order.payment.bankAmountVnd!)}'
                            '${order.payment.transferReference != null ? ' (${order.payment.transferReference})' : ''}',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '💵 Cần trả tiền mặt cho tài xế: ${formatVnd(order.payment.cashAmountVnd!)}',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          order.payment.isPaid
                              ? Icons.verified_rounded
                              : Icons.payments_outlined,
                          size: 16,
                          color: order.payment.isPaid
                              ? cs.primary
                              : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            order.payment.transferReference != null
                                ? '${order.payment.summaryVi} · Mã GD: ${order.payment.transferReference}'
                                : order.payment.summaryVi,
                            style: textTheme.labelSmall?.copyWith(
                              color: order.payment.isPaid
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (order.appliedVoucherCodes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Mã đã áp dụng: ${order.appliedVoucherCodes.join(', ')} (-${formatVnd(order.discountVnd)})',
                      style: textTheme.labelSmall?.copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (order.memberSplits.length > 1 || order.groupRoomName != null) ...[
            const SizedBox(height: AppSpacing.md),
            _GroupSplitSettlementCard(order: order),
          ],
        ],
      ),
    );
  }

  Future<void> _showConditionReportSheet(
    BuildContext context,
    WidgetRef ref,
    String orderId,
  ) async {
    var selectedType = IssueType.coldFood;
    final noteController = TextEditingController();

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  MediaQuery.viewInsetsOf(ctx).bottom + AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Báo cáo tình trạng món',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Chọn sự cố gặp phải — mã hoàn bù cộng dồn sẽ vào Ví ngay lập tức.',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    RadioGroup<IssueType>(
                      groupValue: selectedType,
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedType = v);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: IssueType.values.map((type) {
                          return RadioListTile<IssueType>(
                            contentPadding: EdgeInsets.zero,
                            value: type,
                            title: Text(type.labelVi),
                            subtitle: Text(
                              'Hoàn mã ngay ${formatVnd(type.compensationVnd)} (đơn từ 0đ)',
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: noteController,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú thêm (không bắt buộc)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(
                          'Gửi & nhận mã ${formatVnd(selectedType.compensationVnd)}',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (submitted == true) {
      final voucher = await ref
          .read(ordersProvider.notifier)
          .reportFoodCondition(
            orderId: orderId,
            type: selectedType,
            note: noteController.text,
          );
      if (context.mounted && voucher != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã cấp mã ${voucher.code} (-${formatVnd(voucher.flatDiscountVnd ?? 0)}) vào Ví mã!',
            ),
          ),
        );
      }
    }
    noteController.dispose();
  }
}

class _GroupSplitSettlementCard extends ConsumerWidget {
  const _GroupSplitSettlementCard({required this.order});

  final FoodOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final paidCount = order.memberSplits.where((s) => s.isPaid).length;
    final hostBank = VietnameseBank.byCode(order.payment.bankCode ?? 'VCB');
    final groupCode = order.groupInviteCode ?? order.id;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.groups_rounded, color: cs.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thu tiền nhóm ($paidCount/${order.memberSplits.length} đã trả)',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (order.groupRoomName != null)
                        Text(
                          '${order.groupRoomName} · Mã $groupCode',
                          style: textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final text = formatSplitSummaryForChat(
                      restaurantName: order.restaurantName,
                      splits: order.memberSplits,
                      grandTotalVnd: order.grandTotalVnd,
                      roomName: order.groupRoomName,
                      inviteCode: order.groupInviteCode,
                    );
                    await Clipboard.setData(ClipboardData(text: text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Đã sao chép bảng thu tiền nhóm để gửi bạn bè!',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Gửi Zalo'),
                ),
              ],
            ),
            const Divider(height: AppSpacing.lg),
            ...order.memberSplits.map((split) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${split.memberName} (${split.itemCount} món)',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          VndPriceText(
                            split.netPayableVnd,
                            style: textTheme.titleSmall?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Mở QR thu tiền ${split.memberName}',
                      onPressed: () => showMemberCollectQrDialog(
                        context: context,
                        ref: ref,
                        split: split,
                        hostBank: hostBank,
                        groupCode: groupCode,
                      ),
                      icon: Icon(Icons.qr_code_2_rounded, color: cs.secondary),
                    ),
                    const SizedBox(width: 4),
                    FilterChip(
                      label: Text(split.isPaid ? 'Đã trả' : 'Chưa trả'),
                      selected: split.isPaid,
                      onSelected: (_) => ref
                          .read(ordersProvider.notifier)
                          .toggleMemberPaid(order.id, split.memberName),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _WarmthBadge extends StatelessWidget {
  const _WarmthBadge({required this.warmth});

  final WarmthStatus warmth;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg, icon) = switch (warmth) {
      WarmthStatus.hot => (
        cs.primaryContainer,
        cs.onPrimaryContainer,
        Icons.local_fire_department_rounded,
      ),
      WarmthStatus.warm => (
        cs.secondaryContainer,
        cs.onSecondaryContainer,
        Icons.thermostat_rounded,
      ),
      WarmthStatus.cooling => (
        cs.errorContainer,
        cs.onErrorContainer,
        Icons.ac_unit_rounded,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 4),
          Text(
            warmth.labelVi,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
