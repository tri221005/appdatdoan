import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../domain/models/group_order.dart';
import '../../../domain/models/payment.dart';
import '../../../domain/services/vietqr_builder.dart';
import '../../core/formatters.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/food_widgets.dart';

Future<void> showGroupRoomSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _GroupRoomSheet(),
  );
}

String formatSplitSummaryForChat({
  required String restaurantName,
  required List<OrderMemberSplit> splits,
  required int grandTotalVnd,
  String? roomName,
  String? inviteCode,
}) {
  final buffer = StringBuffer();
  buffer.writeln(
    '🍜 BếpNhanh · ${roomName ?? 'Đặt chung nhóm'}${inviteCode != null ? ' ($inviteCode)' : ''}',
  );
  buffer.writeln('Quán: $restaurantName');
  buffer.writeln('--- Bảng chia tiền chính xác ---');
  for (final s in splits) {
    final status = s.isPaid ? '✅ Đã trả' : '⏳ Chưa trả';
    buffer.writeln(
      '• ${s.memberName} (${s.itemCount} món): ${formatVnd(s.netPayableVnd)} '
      '(Món ${formatVnd(s.foodSubtotalVnd)} + Ship ${formatVnd(s.deliveryShareVnd)} - Giảm ${formatVnd(s.discountShareVnd)}) [$status]',
    );
  }
  buffer.write('Tổng cộng: ${formatVnd(grandTotalVnd)}');
  return buffer.toString();
}

Future<void> showMemberCollectQrDialog({
  required BuildContext context,
  required WidgetRef ref,
  required OrderMemberSplit split,
  required VietnameseBank hostBank,
  required String groupCode,
}) {
  final qrBuilder = ref.read(vietQrBuilderProvider);
  final reference = '$groupCode ${split.memberName}';
  final qrPayload = qrBuilder.buildPayload(
    bank: hostBank,
    amountVnd: split.netPayableVnd,
    reference: reference,
  );

  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final textTheme = Theme.of(ctx).textTheme;

      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'QR thu tiền · ${split.memberName}',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: SizedBox(
                      width: 180,
                      height: 180,
                      child: QrImageView(
                        data: qrPayload,
                        version: QrVersions.auto,
                        size: 180,
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  VndPriceText(
                    split.netPayableVnd,
                    style: textTheme.headlineSmall?.copyWith(
                      color: cs.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Món ${formatVnd(split.foodSubtotalVnd)} + Ship ${formatVnd(split.deliveryShareVnd)} - Giảm ${formatVnd(split.discountShareVnd)}',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${hostBank.shortName} · STK ${VietQrBuilder.merchantAccountNumber}\nNội dung CK: $reference',
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(
                              text:
                                  '${split.memberName}: ${formatVnd(split.netPayableVnd)} — ${hostBank.shortName} ${VietQrBuilder.merchantAccountNumber} (CK: $reference)',
                            ),
                          );
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Đã sao chép thông tin thu tiền của ${split.memberName}',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Sao chép'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Đóng'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _GroupRoomSheet extends ConsumerStatefulWidget {
  const _GroupRoomSheet();

  @override
  ConsumerState<_GroupRoomSheet> createState() => _GroupRoomSheetState();
}

class _GroupRoomSheetState extends ConsumerState<_GroupRoomSheet> {
  late final TextEditingController _roomNameController;
  final TextEditingController _newMemberController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final existing = ref.read(cartProvider).groupRoom;
    _roomNameController = TextEditingController(
      text: existing?.roomName ?? 'Ăn trưa cùng nhóm',
    );
  }

  @override
  void dispose() {
    _roomNameController.dispose();
    _newMemberController.dispose();
    super.dispose();
  }

  void _addFriend() {
    final name = _newMemberController.text.trim();
    if (name.isEmpty) return;
    ref.read(cartProvider.notifier).addCustomMember(name);
    _newMemberController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final room = cart.groupRoom;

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
                Icon(Icons.groups_rounded, color: cs.primary, size: 28),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    room == null ? 'Tạo phòng Đặt nhóm' : 'Quản lý phòng Đặt nhóm',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (room != null)
                  TextButton(
                    onPressed: () {
                      ref.read(cartProvider.notifier).closeGroupRoom();
                      Navigator.of(context).pop();
                    },
                    child: const Text('Tắt nhóm'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Mỗi người chọn món riêng trong cùng một giỏ — hệ thống tự cộng dồn mã giảm, chia tiền chính xác từng đồng và tạo mã VietQR thu tiền riêng.',
              style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _roomNameController,
              decoration: const InputDecoration(
                labelText: 'Tên phòng nhóm',
                hintText: 'Ví dụ: Ăn trưa Team Dev, Trà sữa chiều...',
                border: OutlineInputBorder(),
              ),
            ),
            if (room != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mã mời bạn vào nhóm',
                            style: textTheme.labelSmall?.copyWith(
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                          Text(
                            room.inviteCode,
                            style: textTheme.titleMedium?.copyWith(
                              color: cs.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final inviteText =
                            'Vào đặt đồ ăn chung phòng "${room.roomName}" trên BếpNhanh · Mã mời: ${room.inviteCode}';
                        await Clipboard.setData(ClipboardData(text: inviteText));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Đã sao chép mã mời ${room.inviteCode}'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Sao chép mã'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Thành viên trong nhóm (${cart.members.length} người)',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newMemberController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addFriend(),
                    decoration: const InputDecoration(
                      labelText: 'Thêm tên thành viên mới',
                      hintText: 'Ví dụ: Hùng, Lan, An...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton.tonalIcon(
                  onPressed: _addFriend,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Thêm'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: cart.members.map((member) {
                final isHost = member == 'Tôi';
                final isActive = cart.activeMember == member;
                return InputChip(
                  avatar: CircleAvatar(
                    backgroundColor:
                        isActive ? cs.primary : cs.surfaceContainerHigh,
                    child: Text(
                      member.characters.first.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isActive ? cs.onPrimary : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  label: Text(isHost ? '$member (Trưởng nhóm)' : member),
                  selected: isActive,
                  onSelected: (_) =>
                      ref.read(cartProvider.notifier).setActiveMember(member),
                  onDeleted: isHost
                      ? null
                      : () => ref
                          .read(cartProvider.notifier)
                          .removeMember(member),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  ref.read(cartProvider.notifier).startGroupRoom(
                        roomName: _roomNameController.text,
                      );
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  room == null
                      ? 'Mở phòng Đặt nhóm & Chọn món'
                      : 'Lưu thay đổi phòng nhóm',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

