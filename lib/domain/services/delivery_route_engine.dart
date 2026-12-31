import 'dart:math' as math;

import '../models/address.dart';
import '../models/order.dart';

class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;
}

class DeliveryRoute {
  const DeliveryRoute({
    required this.shipperApproachStart,
    required this.restaurantPoint,
    required this.customerPoint,
    required this.waypoints,
    required this.streetNames,
    this.batchStopPoint,
    this.batchStopIndex,
  });

  /// Nearby street where the assigned driver starts before reaching the shop.
  final GeoPoint shipperApproachStart;
  final GeoPoint restaurantPoint;
  final GeoPoint customerPoint;
  final List<GeoPoint> waypoints;
  final List<String> streetNames;
  final GeoPoint? batchStopPoint;
  final int? batchStopIndex;
}

class ShipperSnapshot {
  const ShipperSnapshot({
    required this.currentPoint,
    required this.approachPoints,
    required this.completedPoints,
    required this.remainingPoints,
    required this.remainingMeters,
    required this.progress,
    required this.headingRad,
    required this.bubbleTextVi,
    required this.streetHintVi,
    required this.driverName,
    required this.driverPlate,
    required this.driverRating,
  });

  final GeoPoint currentPoint;
  final List<GeoPoint> approachPoints;
  final List<GeoPoint> completedPoints;
  final List<GeoPoint> remainingPoints;
  final int remainingMeters;
  final double progress;
  final double headingRad;
  final String bubbleTextVi;
  final String streetHintVi;
  final String driverName;
  final String driverPlate;
  final double driverRating;
}

/// Pure Saigon street coordinates & shipper movement engine.
class DeliveryRouteEngine {
  const DeliveryRouteEngine();

  /// 227 Nguyễn Văn Cừ, Quận 5, TP.HCM
  static const GeoPoint customerHome = GeoPoint(10.7628, 106.6822);

  /// Viewport bounds covering central Saigon (Q1, Q3, Q5, Q10, Phú Nhuận).
  static const double minLat = 10.7575;
  static const double maxLat = 10.7815;
  static const double minLng = 106.6745;
  static const double maxLng = 106.7015;

  static const Map<String, GeoPoint> _restaurantCoords = {
    'res_pho_thin': GeoPoint(10.7748, 106.6952), // Q1 · Lê Lợi / Bến Thành
    'res_bep_xanh': GeoPoint(10.7768, 106.6872), // Q3 · Võ Văn Tần
    'res_com_tam': GeoPoint(10.7790, 106.6838), // Phú Nhuận · CMT8
    'res_chay_an_lac': GeoPoint(10.7740, 106.6865), // Q3 · Nguyễn Thị Minh Khai
    'res_banh_mi_express': GeoPoint(10.7705, 106.6915), // Q1 · Nguyễn Trãi
    'res_bun_bo_hue': GeoPoint(10.7785, 106.6968), // Bình Thạnh · Điện Biên Phủ
    'res_tra_moc': GeoPoint(10.7735, 106.6788), // Q10 · 3 Tháng 2
    'res_sushi_zen': GeoPoint(10.7758, 106.6982), // Q1 · Lê Thánh Tôn
  };

  static const List<({String name, String plate, double rating})> _drivers = [
    (name: 'Nguyễn Văn Tài', plate: '59-X3 482.19', rating: 4.9),
    (name: 'Trần Minh Khôi', plate: '59-T2 719.04', rating: 4.9),
    (name: 'Lê Hoàng Phúc', plate: '59-D1 305.88', rating: 4.8),
    (name: 'Phạm Quốc Bảo', plate: '59-P2 664.21', rating: 5.0),
  ];

  /// Computes realistic road distance (km) between a restaurant and the user's
  /// selected delivery address using Haversine * 1.28 urban detour factor.
  double distanceKmTo({
    required String restaurantId,
    required DeliveryAddress address,
    double fallbackKm = 2.0,
  }) {
    final shop = _restaurantCoords[restaurantId];
    if (shop == null) return fallbackKm;
    final meters =
        haversineMeters(shop, GeoPoint(address.lat, address.lng)) * 1.28;
    return math.max(0.5, double.parse((meters / 1000).toStringAsFixed(1)));
  }

  DeliveryRoute buildRoute(FoodOrder order) {
    final start =
        _restaurantCoords[order.restaurantId] ?? const GeoPoint(10.7748, 106.6952);
    final end = GeoPoint(order.deliveryAddress.lat, order.deliveryAddress.lng);

    // Driver approaches the shop from a nearby side street (~350m away).
    final approachStart = GeoPoint(
      (start.lat + 0.0022).clamp(minLat + 0.001, maxLat - 0.001),
      (start.lng + 0.0026).clamp(minLng + 0.001, maxLng - 0.001),
    );

    // Street-aligned waypoints connecting restaurant to the selected address.
    const ntmkLat = 10.7705;
    const cmt8Lng = 106.6868;
    final corner1 = GeoPoint(ntmkLat, start.lng);
    final corner2 = const GeoPoint(ntmkLat, cmt8Lng);
    final corner3 = GeoPoint(end.lat, cmt8Lng);

    if (order.batching.extraStopsCount > 0) {
      final detour = const GeoPoint(10.7686, 106.6928);
      return DeliveryRoute(
        shipperApproachStart: approachStart,
        restaurantPoint: start,
        customerPoint: end,
        waypoints: [start, corner1, detour, corner2, corner3, end],
        batchStopPoint: detour,
        batchStopIndex: 2,
        streetNames: [
          'Khu vực quán',
          'Đ. Nguyễn Thị Minh Khai',
          'Điểm ghép đơn · Đ. Phạm Ngũ Lão (+6p)',
          'Vòng xoay Ngã 6',
          'Khu vực ${order.deliveryAddress.district}',
          order.deliveryAddress.fullAddress,
        ],
      );
    }

    return DeliveryRoute(
      shipperApproachStart: approachStart,
      restaurantPoint: start,
      customerPoint: end,
      waypoints: [start, corner1, corner2, corner3, end],
      streetNames: [
        'Khu vực quán',
        'Đ. Nguyễn Thị Minh Khai',
        'Đ. Cách Mạng Tháng 8',
        'Khu vực ${order.deliveryAddress.district}',
        order.deliveryAddress.fullAddress,
      ],
    );
  }

  /// Samples the realistic shipper location given the current [order.status]
  /// and [phaseFraction] in `[0.0, 1.0]` within that status:
  /// - `confirmed`: shipper travels toward the restaurant (0% of delivery leg)
  /// - `preparing`: shipper waits right at the restaurant (0% of delivery leg)
  /// - `pickingUp`: shipper just picked up food & leaves restaurant (0% -> 10%)
  /// - `delivering`: shipper travels along delivery route to customer (10% -> 96%)
  /// - `delivered`: arrived at customer home (100%)
  ShipperSnapshot sampleForStatus({
    required FoodOrder order,
    required DeliveryRoute route,
    required double phaseFraction,
  }) {
    final t = phaseFraction.clamp(0.0, 1.0);
    final driver = _drivers[order.id.hashCode.abs() % _drivers.length];
    final totalRouteMeters = _totalMeters(route.waypoints);

    switch (order.status) {
      case OrderStatus.confirmed:
        final approachT = t * 0.92;
        final current = GeoPoint(
          route.shipperApproachStart.lat +
              (route.restaurantPoint.lat - route.shipperApproachStart.lat) *
                  approachT,
          route.shipperApproachStart.lng +
              (route.restaurantPoint.lng - route.shipperApproachStart.lng) *
                  approachT,
        );
        final toShopMeters =
            math.max(20, haversineMeters(current, route.restaurantPoint).round());
        return ShipperSnapshot(
          currentPoint: current,
          approachPoints: [route.shipperApproachStart, current],
          completedPoints: const [],
          remainingPoints: route.waypoints,
          remainingMeters: totalRouteMeters.round(),
          progress: 0.0,
          headingRad: _screenHeading(
            route.shipperApproachStart,
            route.restaurantPoint,
          ),
          bubbleTextVi: 'Đang tới quán',
          streetHintVi:
              'Tài xế đang đến quán (còn ${toShopMeters}m) · Chưa lấy món',
          driverName: driver.name,
          driverPlate: driver.plate,
          driverRating: driver.rating,
        );

      case OrderStatus.preparing:
        return ShipperSnapshot(
          currentPoint: route.restaurantPoint,
          approachPoints: const [],
          completedPoints: const [],
          remainingPoints: route.waypoints,
          remainingMeters: totalRouteMeters.round(),
          progress: 0.0,
          headingRad: route.waypoints.length >= 2
              ? _screenHeading(route.waypoints[0], route.waypoints[1])
              : 0.0,
          bubbleTextVi: 'Chờ quán nấu',
          streetHintVi:
              'Tài xế đã có mặt tại ${order.restaurantName} · Đang chờ bếp làm món',
          driverName: driver.name,
          driverPlate: driver.plate,
          driverRating: driver.rating,
        );

      case OrderStatus.pickingUp:
        return sampleAt(
          order: order,
          route: route,
          progress: t * 0.10,
          overrideBubble: 'Đã lấy món',
        );

      case OrderStatus.delivering:
        return sampleAt(
          order: order,
          route: route,
          progress: 0.10 + t * 0.86,
        );

      case OrderStatus.delivered:
        return sampleAt(
          order: order,
          route: route,
          progress: 1.0,
        );
    }
  }

  /// Samples directly along the delivery leg (`restaurant -> customer`) at [progress] in `[0.0, 1.0]`.
  ShipperSnapshot sampleAt({
    required FoodOrder order,
    required DeliveryRoute route,
    required double progress,
    String? overrideBubble,
  }) {
    final p = progress.clamp(0.0, 1.0);
    final points = route.waypoints;

    final segLengths = <double>[];
    var totalMeters = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      final len = haversineMeters(points[i], points[i + 1]);
      segLengths.add(len);
      totalMeters += len;
    }

    final targetMeters = totalMeters * p;
    var traversed = 0.0;
    var current = points.first;
    var segIndex = 0;
    var headingRad = 0.0;
    final completed = <GeoPoint>[points.first];
    final remaining = <GeoPoint>[];

    if (p >= 1.0 || totalMeters <= 0) {
      current = points.last;
      completed
        ..clear()
        ..addAll(points);
      remaining.add(points.last);
      segIndex = points.length - 1;
      if (points.length >= 2) {
        headingRad = _screenHeading(points[points.length - 2], points.last);
      }
    } else {
      for (var i = 0; i < segLengths.length; i++) {
        final segLen = segLengths[i];
        if (traversed + segLen >= targetMeters) {
          final localT = segLen > 0 ? (targetMeters - traversed) / segLen : 0.0;
          current = GeoPoint(
            points[i].lat + (points[i + 1].lat - points[i].lat) * localT,
            points[i].lng + (points[i + 1].lng - points[i].lng) * localT,
          );
          completed.add(current);
          remaining
            ..add(current)
            ..addAll(points.sublist(i + 1));
          segIndex = i;
          headingRad = _screenHeading(points[i], points[i + 1]);
          break;
        }
        traversed += segLen;
        completed.add(points[i + 1]);
      }
    }

    final remainingMeters = math.max(0, (totalMeters * (1.0 - p)).round());
    final driver = _drivers[order.id.hashCode.abs() % _drivers.length];
    final distText = remainingMeters >= 1000
        ? '${(remainingMeters / 1000).toStringAsFixed(1)} km'
        : '${remainingMeters}m';

    final bubbleText = overrideBubble ??
        (order.status == OrderStatus.delivered || p >= 0.99
            ? 'Đã giao!'
            : '🛵 $distText');

    final streetHint = _buildStreetHint(
      order: order,
      route: route,
      segIndex: segIndex,
      progress: p,
      distText: distText,
    );

    return ShipperSnapshot(
      currentPoint: current,
      approachPoints: const [],
      completedPoints: completed,
      remainingPoints: remaining,
      remainingMeters: remainingMeters,
      progress: p,
      headingRad: headingRad,
      bubbleTextVi: bubbleText,
      streetHintVi: streetHint,
      driverName: driver.name,
      driverPlate: driver.plate,
      driverRating: driver.rating,
    );
  }

  double _totalMeters(List<GeoPoint> points) {
    var total = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      total += haversineMeters(points[i], points[i + 1]);
    }
    return total;
  }

  double _screenHeading(GeoPoint from, GeoPoint to) {
    final dx = to.lng - from.lng;
    final dy = -(to.lat - from.lat);
    return math.atan2(dy, dx);
  }

  String _buildStreetHint({
    required FoodOrder order,
    required DeliveryRoute route,
    required int segIndex,
    required double progress,
    required String distText,
  }) {
    if (order.status == OrderStatus.delivered || progress >= 0.99) {
      return 'Tài xế đã giao tới ${order.deliveryAddress.fullAddress}';
    }
    if (order.status == OrderStatus.pickingUp) {
      return 'Tài xế đã lấy món tại ${order.restaurantName} · Đang xuất phát';
    }
    final street = route.streetNames[
        segIndex.clamp(0, route.streetNames.length - 1)];
    return '$street · cách bạn $distText';
  }

  static double haversineMeters(GeoPoint a, GeoPoint b) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _toRad(b.lat - a.lat);
    final dLng = _toRad(b.lng - a.lng);
    final lat1 = _toRad(a.lat);
    final lat2 = _toRad(b.lat);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadiusMeters * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  static double _toRad(double deg) => deg * math.pi / 180.0;

  /// Estimates remaining delivery time in minutes from [snapshot.remainingMeters].
  /// Returns `0` once delivered (`remainingMeters <= 0`), otherwise at least `1` minute.
  int estimateRemainingMinutes(
    ShipperSnapshot snapshot, {
    double averageSpeedKmh = 22.0,
  }) {
    if (snapshot.remainingMeters <= 0 || snapshot.progress >= 0.99) {
      return 0;
    }
    final speedKmh = averageSpeedKmh <= 0 ? 22.0 : averageSpeedKmh;
    final metersPerMinute = (speedKmh * 1000.0) / 60.0;
    return math.max(1, (snapshot.remainingMeters / metersPerMinute).ceil());
  }
}
