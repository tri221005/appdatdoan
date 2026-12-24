import 'group_order.dart';
import 'payment.dart';

enum DeliveryMode {
  standard('Giao thường', 'Có thể ghép 1 đơn cùng tuyến'),
  priority('Giao ưu tiên', 'Đi thẳng 0 ghép đơn — giữ nóng tối đa'),
  pickup('Tự đến lấy', '0đ phí giao, 0đ phụ phí');

  const DeliveryMode(this.labelVi, this.subtitleVi);
  final String labelVi;
  final String subtitleVi;
}

class CartItem {
  const CartItem({
    required this.id,
    required this.restaurantId,
    required this.menuItemId,
    required this.name,
    required this.unitPriceVnd,
    required this.quantity,
    required this.memberName,
    this.note,
  });

  final String id;
  final String restaurantId;
  final String menuItemId;
  final String name;
  final int unitPriceVnd;
  final int quantity;
  final String memberName;
  final String? note;

  int get lineTotalVnd => unitPriceVnd * quantity;

  CartItem copyWith({
    int? quantity,
    String? memberName,
    String? note,
  }) {
    return CartItem(
      id: id,
      restaurantId: restaurantId,
      menuItemId: menuItemId,
      name: name,
      unitPriceVnd: unitPriceVnd,
      quantity: quantity ?? this.quantity,
      memberName: memberName ?? this.memberName,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'restaurantId': restaurantId,
    'menuItemId': menuItemId,
    'name': name,
    'unitPriceVnd': unitPriceVnd,
    'quantity': quantity,
    'memberName': memberName,
    'note': note,
  };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'] as String,
      restaurantId: json['restaurantId'] as String,
      menuItemId: json['menuItemId'] as String,
      name: json['name'] as String,
      unitPriceVnd: (json['unitPriceVnd'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
      memberName: json['memberName'] as String,
      note: json['note'] as String?,
    );
  }
}

class CartState {
  const CartState({
    this.restaurantId,
    this.items = const [],
    this.deliveryMode = DeliveryMode.standard,
    this.splitDeliveryEqually = false,
    this.members = const ['Tôi', 'Minh', 'Linh'],
    this.activeMember = 'Tôi',
    this.paymentMethod = PaymentMethod.vietQrBank,
    this.selectedBankCode = 'VCB',
    this.hybridBankAmountVnd,
    this.groupRoom,
  });

  final String? restaurantId;
  final List<CartItem> items;
  final DeliveryMode deliveryMode;
  final bool splitDeliveryEqually;
  final List<String> members;
  final String activeMember;
  final PaymentMethod paymentMethod;
  final String selectedBankCode;
  final int? hybridBankAmountVnd;
  final GroupRoomInfo? groupRoom;

  bool get isGroupActive => groupRoom != null;

  bool get isEmpty => items.isEmpty;

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);

  int get foodSubtotalVnd =>
      items.fold(0, (sum, item) => sum + item.lineTotalVnd);

  CartState copyWith({
    String? restaurantId,
    bool clearRestaurantId = false,
    List<CartItem>? items,
    DeliveryMode? deliveryMode,
    bool? splitDeliveryEqually,
    List<String>? members,
    String? activeMember,
    PaymentMethod? paymentMethod,
    String? selectedBankCode,
    int? hybridBankAmountVnd,
    bool clearHybridBankAmount = false,
    GroupRoomInfo? groupRoom,
    bool clearGroupRoom = false,
  }) {
    return CartState(
      restaurantId: clearRestaurantId ? null : (restaurantId ?? this.restaurantId),
      items: items ?? this.items,
      deliveryMode: deliveryMode ?? this.deliveryMode,
      splitDeliveryEqually: splitDeliveryEqually ?? this.splitDeliveryEqually,
      members: members ?? this.members,
      activeMember: activeMember ?? this.activeMember,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      selectedBankCode: selectedBankCode ?? this.selectedBankCode,
      hybridBankAmountVnd: clearHybridBankAmount
          ? null
          : (hybridBankAmountVnd ?? this.hybridBankAmountVnd),
      groupRoom: clearGroupRoom ? null : (groupRoom ?? this.groupRoom),
    );
  }

  Map<String, dynamic> toJson() => {
    'restaurantId': restaurantId,
    'items': items.map((e) => e.toJson()).toList(),
    'deliveryMode': deliveryMode.name,
    'splitDeliveryEqually': splitDeliveryEqually,
    'members': members,
    'activeMember': activeMember,
    'paymentMethod': paymentMethod.name,
    'selectedBankCode': selectedBankCode,
    'hybridBankAmountVnd': hybridBankAmountVnd,
    'groupRoom': groupRoom?.toJson(),
  };

  factory CartState.fromJson(Map<String, dynamic> json) {
    final parsedMembers = (json['members'] as List<dynamic>?)
        ?.map((e) => e.toString())
        .toList();
    final members = (parsedMembers == null || parsedMembers.isEmpty)
        ? const ['Tôi', 'Minh', 'Linh']
        : parsedMembers;
    final active = json['activeMember'] as String?;
    return CartState(
      restaurantId: json['restaurantId'] as String?,
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      deliveryMode: DeliveryMode.values.byName(
        json['deliveryMode'] as String? ?? DeliveryMode.standard.name,
      ),
      splitDeliveryEqually: json['splitDeliveryEqually'] as bool? ?? false,
      members: members,
      activeMember:
          (active != null && members.contains(active)) ? active : members.first,
      paymentMethod: PaymentMethod.values.firstWhere(
        (m) => m.name == json['paymentMethod'],
        orElse: () => PaymentMethod.vietQrBank,
      ),
      selectedBankCode: json['selectedBankCode'] as String? ?? 'VCB',
      hybridBankAmountVnd: (json['hybridBankAmountVnd'] as num?)?.toInt(),
      groupRoom: json['groupRoom'] != null
          ? GroupRoomInfo.fromJson(json['groupRoom'] as Map<String, dynamic>)
          : null,
    );
  }
}

