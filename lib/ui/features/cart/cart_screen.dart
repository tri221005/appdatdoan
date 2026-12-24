import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/cart.dart';
import '../../../domain/models/group_order.dart';
import '../../../domain/models/payment.dart';
import '../../../domain/models/restaurant.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';
import '../group/group_room_sheet.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final pricing = ref.watch(cartPricingProvider);
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (cart.isEmpty || pricing == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Giỏ hàng nhóm'),
          actions: [
            TextButton.icon(
              onPressed: () => showGroupRoomSheet(context),
              icon: const Icon(Icons.groups_rounded, size: 18),
              label: Text(cart.isGroupActive ? 'Phòng nhóm' : 'Tạo nhóm'),
            ),
          ],
        ),
        body: EmptyStateView(
          icon: Icons.shopping_bag_outlined,
          title: cart.isGroupActive
              ? 'Phòng "${cart.groupRoom!.roomName}" chưa có món'
              : 'Giỏ hàng đang trống',
          subtitle: cart.isGroupActive
              ? 'Mã mời ${cart.groupRoom!.inviteCode} (${cart.members.length} thành viên). Hãy chọn quán để mọi người thêm món!'
              : 'Tạo phòng đặt nhóm hoặc chọn món để hệ thống tự tối ưu mã giảm sâu nhất và chia tiền tự động theo từng người.',
          actionLabel: 'Khám phá quán ngon',
          onAction: () => context.go('/home'),
        ),
      );
    }

    final restaurant = pricing.restaurant;
    final voucherResult = pricing.voucherResult;
    final breakdown = pricing.breakdown;
    final splitBill = pricing.splitBill;
    final hostBank = VietnameseBank.byCode(cart.selectedBankCode);
    final groupCode = cart.groupRoom?.inviteCode ?? 'NHOM-BEP';
    final splitEntries = splitBill.shares
        .map((s) => OrderMemberSplit.fromShare(s, isPaid: s.memberName == 'Tôi'))
        .toList();

    // Group items by member with 'Tôi' first.
    final grouped = <String, List<CartItem>>{};
    for (final item in cart.items) {
      grouped.putIfAbsent(item.memberName, () => []).add(item);
    }
    final memberOrder = grouped.keys.toList()
      ..sort((a, b) {
        if (a == 'Tôi') return -1;
        if (b == 'Tôi') return 1;
        return a.compareTo(b);
      });

    // Suggest an affordable add-on dish if there is a voucher unlock nudge.
    MenuItem? suggestedAddon;
    final nudge = voucherResult.nudge;
    if (nudge != null) {
      final sortedMenu = List<MenuItem>.from(restaurant.menu)
        ..sort((a, b) => a.priceVnd.compareTo(b.priceVnd));
      suggestedAddon = sortedMenu
              .where((m) => m.priceVnd >= nudge.additionalSpendVnd)
              .firstOrNull ??
          sortedMenu.first;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(cart.groupRoom?.roomName ?? 'Giỏ hàng nhóm'),
        actions: [
          IconButton(
            tooltip: 'Quản lý phòng nhóm & thành viên',
            onPressed: () => showGroupRoomSheet(context),
            icon: const Icon(Icons.group_add_rounded),
          ),
          TextButton(
            onPressed: () => ref.read(cartProvider.notifier).clearCart(),
            child: const Text('Xóa giỏ'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          120,
        ),
        children: [
          // Group Room Bar inside Cart.
          Card(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            child: ListTile(
              leading: Icon(Icons.groups_rounded, color: cs.primary),
              title: Text(
                cart.isGroupActive
                    ? 'Phòng nhóm: ${cart.groupRoom!.roomName} (${cart.groupRoom!.inviteCode})'
                    : 'Đặt chung nhóm (${cart.members.length} thành viên)',
                style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Đang chọn món cho: ${cart.activeMember} · Bấm để mời thêm bạn hoặc chia nhóm',
              ),
              trailing: TextButton(
                onPressed: () => showGroupRoomSheet(context),
                child: Text(cart.isGroupActive ? 'Mời / Sửa' : 'Tạo phòng'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Restaurant summary strip.
          Card(
            child: ListTile(
              leading: Text(restaurant.emoji, style: const TextStyle(fontSize: 28)),
              title: Text(
                restaurant.name,
                style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${restaurant.district} · ${cart.totalQuantity} món · ${memberOrder.length} người',
              ),
              trailing: TextButton(
                onPressed: () => context.push('/restaurant/${restaurant.id}'),
                child: const Text('Thêm món'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Group items per member.
          ...memberOrder.map((member) {
            final items = grouped[member]!;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: cs.primaryContainer,
                            child: Text(
                              member.characters.first.toUpperCase(),
                              style: textTheme.labelMedium?.copyWith(
                                color: cs.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            member,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: AppSpacing.lg),
                      ...items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        VndPriceText(
                                          item.lineTotalVnd,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: cs.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        PopupMenuButton<String>(
                                          tooltip: 'Đổi người nhận món',
                                          onSelected: (newMember) => ref
                                              .read(cartProvider.notifier)
                                              .reassignMember(item.id, newMember),
                                          itemBuilder: (_) => cart.members
                                              .map(
                                                (m) => PopupMenuItem(
                                                  value: m,
                                                  child: Text('Chuyển cho $m'),
                                                ),
                                              )
                                              .toList(),
                                          child: Text(
                                            'Đổi người ▾',
                                            style: textTheme.labelSmall?.copyWith(
                                              color: cs.secondary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Giảm số lượng',
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .updateQuantity(item.id, -1),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text(
                                '${item.quantity}',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Tăng số lượng',
                                onPressed: () => ref
                                    .read(cartProvider.notifier)
                                    .updateQuantity(item.id, 1),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            );
          }),

          // Smart Best-Voucher Optimizer Card.
          Card(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: cs.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Tự tối ưu mã giảm sâu nhất',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (voucherResult.totalDiscountVnd > 0)
                        VndPriceText(
                          voucherResult.totalDiscountVnd,
                          prefix: '-',
                          style: textTheme.titleSmall?.copyWith(
                            color: cs.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (voucherResult.selectedVouchers.isEmpty)
                    Text(
                      'Chưa đủ điều kiện mã giảm giá. Xem gợi ý mở khóa bên dưới.',
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: voucherResult.selectedVouchers.map((v) {
                        return Chip(
                          avatar: const Icon(
                            Icons.confirmation_num_outlined,
                            size: 16,
                          ),
                          label: Text('${v.code} (${v.category.labelVi})'),
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  if (nudge != null && suggestedAddon != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.tips_and_updates_outlined,
                            size: 18,
                            color: cs.onSecondaryContainer,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Thêm ${formatVnd(nudge.additionalSpendVnd)} để mở khóa ${nudge.voucher.code} (giảm thêm ${formatVnd(nudge.additionalSavingsVnd)})!',
                              style: textTheme.bodySmall?.copyWith(
                                color: cs.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => ref
                                .read(cartProvider.notifier)
                                .addItem(restaurant, suggestedAddon!),
                            child: Text('+ ${suggestedAddon.emoji}'),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 200.ms),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Live Auto Split-Bill Card.
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.groups_rounded, color: cs.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Chia tiền tự động (Chính xác từng đồng)',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final summary = formatSplitSummaryForChat(
                            restaurantName: restaurant.name,
                            splits: splitEntries,
                            grandTotalVnd: breakdown.grandTotalVnd,
                            roomName: cart.groupRoom?.roomName,
                            inviteCode: cart.groupRoom?.inviteCode,
                          );
                          await Clipboard.setData(ClipboardData(text: summary));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Đã sao chép bảng chia tiền nhóm để gửi Zalo/Messenger!',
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
                  const SizedBox(height: AppSpacing.xs),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Chia đều phí ship cho mỗi người'),
                    subtitle: Text(
                      cart.splitDeliveryEqually
                          ? 'Đang chia đều phí giao & phụ phí'
                          : 'Đang chia phí giao & mã giảm theo tỷ lệ tiền món',
                    ),
                    value: cart.splitDeliveryEqually,
                    onChanged: (_) => ref
                        .read(cartProvider.notifier)
                        .toggleSplitDeliveryEqually(),
                  ),
                  const Divider(),
                  ...splitEntries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${entry.memberName} (${entry.itemCount} món)',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Món ${formatVnd(entry.foodSubtotalVnd)} + Ship ${formatVnd(entry.deliveryShareVnd)} - Giảm ${formatVnd(entry.discountShareVnd)}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          VndPriceText(
                            entry.netPayableVnd,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tạo mã QR thu tiền ${entry.memberName}',
                            onPressed: () => showMemberCollectQrDialog(
                              context: context,
                              ref: ref,
                              split: entry,
                              hostBank: hostBank,
                              groupCode: groupCode,
                            ),
                            icon: Icon(
                              Icons.qr_code_2_rounded,
                              color: cs.secondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Tổng cộng giỏ hàng',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      VndPriceText(
                        breakdown.grandTotalVnd,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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
            onPressed: () => context.push('/checkout'),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'So sánh cách giao & Thanh toán',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                VndPriceText(
                  breakdown.grandTotalVnd,
                  style: textTheme.titleSmall?.copyWith(
                    color: cs.onPrimary,
                    fontWeight: FontWeight.w700,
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

