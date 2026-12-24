class DeliveryAddress {
  const DeliveryAddress({
    required this.id,
    required this.label,
    required this.fullAddress,
    required this.district,
    required this.lat,
    required this.lng,
    this.note,
  });

  final String id;
  final String label;
  final String fullAddress;
  final String district;
  final double lat;
  final double lng;
  final String? note;

  static const DeliveryAddress defaultHome = DeliveryAddress(
    id: 'addr_q5_nvc',
    label: 'Nhà riêng',
    fullAddress: '227 Nguyễn Văn Cừ, Quận 5, TP.HCM',
    district: 'Quận 5',
    lat: 10.7628,
    lng: 106.6822,
    note: 'Gọi điện khi tới cổng chính',
  );

  static const List<DeliveryAddress> presets = [
    defaultHome,
    DeliveryAddress(
      id: 'addr_q1_nguyenhue',
      label: 'Văn phòng Q1',
      fullAddress: '68 Nguyễn Huệ, Quận 1, TP.HCM',
      district: 'Quận 1',
      lat: 10.7742,
      lng: 106.7001,
      note: 'Gửi lễ tân tầng trệt',
    ),
    DeliveryAddress(
      id: 'addr_q3_vts',
      label: 'Trường học Q3',
      fullAddress: '180 Võ Thị Sáu, Quận 3, TP.HCM',
      district: 'Quận 3',
      lat: 10.7782,
      lng: 106.6890,
    ),
    DeliveryAddress(
      id: 'addr_q10_ltk',
      label: 'Ký túc xá Q10',
      fullAddress: '268 Lý Thường Kiệt, Quận 10, TP.HCM',
      district: 'Quận 10',
      lat: 10.7722,
      lng: 106.6772,
    ),
    DeliveryAddress(
      id: 'addr_bt_nhc',
      label: 'Chung cư Bình Thạnh',
      fullAddress: '91 Nguyễn Hữu Cảnh, Bình Thạnh, TP.HCM',
      district: 'Bình Thạnh',
      lat: 10.7798,
      lng: 106.6986,
      note: 'Giao tại sảnh Park 2',
    ),
  ];

  /// Representative coordinates per district for custom user-entered addresses.
  static const Map<String, ({double lat, double lng})> districtCenters = {
    'Quận 1': (lat: 10.7730, lng: 106.6980),
    'Quận 3': (lat: 10.7775, lng: 106.6875),
    'Quận 5': (lat: 10.7628, lng: 106.6822),
    'Quận 10': (lat: 10.7718, lng: 106.6775),
    'Phú Nhuận': (lat: 10.7795, lng: 106.6835),
    'Bình Thạnh': (lat: 10.7795, lng: 106.6980),
  };

  DeliveryAddress copyWith({
    String? label,
    String? fullAddress,
    String? district,
    double? lat,
    double? lng,
    String? note,
  }) {
    return DeliveryAddress(
      id: id,
      label: label ?? this.label,
      fullAddress: fullAddress ?? this.fullAddress,
      district: district ?? this.district,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'fullAddress': fullAddress,
    'district': district,
    'lat': lat,
    'lng': lng,
    'note': note,
  };

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) {
    return DeliveryAddress(
      id: json['id'] as String? ?? defaultHome.id,
      label: json['label'] as String? ?? defaultHome.label,
      fullAddress: json['fullAddress'] as String? ?? defaultHome.fullAddress,
      district: json['district'] as String? ?? defaultHome.district,
      lat: (json['lat'] as num?)?.toDouble() ?? defaultHome.lat,
      lng: (json['lng'] as num?)?.toDouble() ?? defaultHome.lng,
      note: json['note'] as String?,
    );
  }
}

