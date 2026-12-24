import '../services/split_bill_calculator.dart';

class GroupRoomInfo {
  const GroupRoomInfo({
    required this.roomName,
    required this.inviteCode,
    this.hostName = 'Tôi',
  });

  final String roomName;
  final String inviteCode;
  final String hostName;

  GroupRoomInfo copyWith({
    String? roomName,
    String? inviteCode,
    String? hostName,
  }) {
    return GroupRoomInfo(
      roomName: roomName ?? this.roomName,
      inviteCode: inviteCode ?? this.inviteCode,
      hostName: hostName ?? this.hostName,
    );
  }

  Map<String, dynamic> toJson() => {
    'roomName': roomName,
    'inviteCode': inviteCode,
    'hostName': hostName,
  };

  factory GroupRoomInfo.fromJson(Map<String, dynamic> json) {
    return GroupRoomInfo(
      roomName: json['roomName'] as String? ?? 'Nhóm đặt đồ ăn',
      inviteCode: json['inviteCode'] as String? ?? 'NHOM-0001',
      hostName: json['hostName'] as String? ?? 'Tôi',
    );
  }
}

class OrderMemberSplit {
  const OrderMemberSplit({
    required this.memberName,
    required this.itemCount,
    required this.foodSubtotalVnd,
    required this.deliveryShareVnd,
    required this.discountShareVnd,
    required this.netPayableVnd,
    this.isPaid = false,
  });

  final String memberName;
  final int itemCount;
  final int foodSubtotalVnd;
  final int deliveryShareVnd;
  final int discountShareVnd;
  final int netPayableVnd;
  final bool isPaid;

  factory OrderMemberSplit.fromShare(
    MemberBillShare share, {
    required bool isPaid,
  }) {
    return OrderMemberSplit(
      memberName: share.memberName,
      itemCount: share.itemCount,
      foodSubtotalVnd: share.foodSubtotalVnd,
      deliveryShareVnd: share.deliveryShareVnd,
      discountShareVnd: share.discountShareVnd,
      netPayableVnd: share.netPayableVnd,
      isPaid: isPaid,
    );
  }

  OrderMemberSplit copyWith({bool? isPaid}) {
    return OrderMemberSplit(
      memberName: memberName,
      itemCount: itemCount,
      foodSubtotalVnd: foodSubtotalVnd,
      deliveryShareVnd: deliveryShareVnd,
      discountShareVnd: discountShareVnd,
      netPayableVnd: netPayableVnd,
      isPaid: isPaid ?? this.isPaid,
    );
  }

  Map<String, dynamic> toJson() => {
    'memberName': memberName,
    'itemCount': itemCount,
    'foodSubtotalVnd': foodSubtotalVnd,
    'deliveryShareVnd': deliveryShareVnd,
    'discountShareVnd': discountShareVnd,
    'netPayableVnd': netPayableVnd,
    'isPaid': isPaid,
  };

  factory OrderMemberSplit.fromJson(Map<String, dynamic> json) {
    return OrderMemberSplit(
      memberName: json['memberName'] as String,
      itemCount: (json['itemCount'] as num).toInt(),
      foodSubtotalVnd: (json['foodSubtotalVnd'] as num).toInt(),
      deliveryShareVnd: (json['deliveryShareVnd'] as num).toInt(),
      discountShareVnd: (json['discountShareVnd'] as num).toInt(),
      netPayableVnd: (json['netPayableVnd'] as num).toInt(),
      isPaid: json['isPaid'] as bool? ?? false,
    );
  }
}

