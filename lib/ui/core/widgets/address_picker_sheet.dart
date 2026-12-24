import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/address.dart';
import '../providers.dart';
import '../theme.dart';

Future<void> showAddressPickerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _AddressPickerSheet(),
  );
}

class _AddressPickerSheet extends ConsumerStatefulWidget {
  const _AddressPickerSheet();

  @override
  ConsumerState<_AddressPickerSheet> createState() =>
      _AddressPickerSheetState();
}

class _AddressPickerSheetState extends ConsumerState<_AddressPickerSheet> {
  bool _addingNew = false;
  final _labelController = TextEditingController();
  final _streetController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedDistrict = 'Quận 1';
  String? _errorText;

  @override
  void dispose() {
    _labelController.dispose();
    _streetController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveCustomAddress() async {
    if (_streetController.text.trim().isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập số nhà và tên đường.');
      return;
    }
    await ref.read(deliveryAddressProvider.notifier).addCustomAddress(
          label: _labelController.text,
          streetAddress: _streetController.text,
          district: _selectedDistrict,
          note: _noteController.text,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final addressState = ref.watch(deliveryAddressProvider);
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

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
                Expanded(
                  child: Text(
                    _addingNew
                        ? 'Thêm địa điểm nhận hàng mới'
                        : 'Chọn địa điểm nhận hàng',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    _addingNew = !_addingNew;
                    _errorText = null;
                  }),
                  icon: Icon(
                    _addingNew ? Icons.list_rounded : Icons.add_location_alt_outlined,
                    size: 18,
                  ),
                  label: Text(_addingNew ? 'Danh sách' : 'Nhập mới'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Phí giao hàng, thời gian dự kiến và tuyến bản đồ shipper sẽ cập nhật ngay theo địa chỉ bạn chọn.',
              style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_addingNew) ...[
              TextField(
                controller: _labelController,
                decoration: const InputDecoration(
                  labelText: 'Tên gợi nhớ (ví dụ: Công ty, Nhà bạn)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _streetController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Số nhà, tên đường *',
                  hintText: 'Ví dụ: 120 Lê Hồng Phong',
                  errorText: _errorText,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Chọn quận / khu vực (TP.HCM):',
                style: textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: DeliveryAddress.districtCenters.keys.map((district) {
                  return ChoiceChip(
                    label: Text(district),
                    selected: _selectedDistrict == district,
                    onSelected: (_) =>
                        setState(() => _selectedDistrict = district),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú cho tài xế (không bắt buộc)',
                  hintText: 'Ví dụ: Gửi bảo vệ hoặc gọi khi tới cổng',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saveCustomAddress,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Lưu & Giao tới địa chỉ này'),
                ),
              ),
            ] else ...[
              ...addressState.savedAddresses.map((addr) {
                final isSelected = addr.id == addressState.selected.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Card(
                    color: isSelected
                        ? cs.primaryContainer.withValues(alpha: 0.45)
                        : cs.surfaceContainerLowest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      side: BorderSide(
                        color: isSelected ? cs.primary : cs.outlineVariant,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      onTap: () async {
                        await ref
                            .read(deliveryAddressProvider.notifier)
                            .selectAddress(addr);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.location_on_rounded
                                  : Icons.location_on_outlined,
                              color: isSelected
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    addr.label,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    addr.fullAddress,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  if (addr.note != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Ghi chú: ${addr.note}',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: cs.primary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(Icons.check_circle_rounded, color: cs.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}

