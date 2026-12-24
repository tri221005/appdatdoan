import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/order.dart';
import '../../../domain/services/delivery_route_engine.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';

/// Interactive Google Maps-styled live Saigon vector map with smooth shipper
/// tracking, street labels, parks, canal, route chevrons, pinch-zoom & pan.
class LiveDeliveryMap extends ConsumerStatefulWidget {
  const LiveDeliveryMap({
    super.key,
    required this.order,
  });

  final FoodOrder order;

  @override
  ConsumerState<LiveDeliveryMap> createState() => _LiveDeliveryMapState();
}

class _LiveDeliveryMapState extends ConsumerState<LiveDeliveryMap>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformController =
      TransformationController();
  late final AnimationController _controller;
  late Animation<double> _progressAnimation;
  bool _followShipper = false;
  Size _viewportSize = Size.zero;

  static const double _canvasSize = 720;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _progressAnimation = const AlwaysStoppedAnimation(0.0);
    _syncAnimationForStatus(widget.order.status, animateFromCurrent: false);
  }

  @override
  void didUpdateWidget(covariant LiveDeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.id != widget.order.id) {
      _syncAnimationForStatus(widget.order.status, animateFromCurrent: false);
    } else if (oldWidget.order.status != widget.order.status) {
      _syncAnimationForStatus(widget.order.status, animateFromCurrent: true);
    }
  }

  void _syncAnimationForStatus(
    OrderStatus status, {
    required bool animateFromCurrent,
  }) {
    final interval =
        ref.read(orderAutoProgressIntervalProvider) ?? const Duration(seconds: 8);

    _controller.stop();
    if (status == OrderStatus.preparing || status == OrderStatus.delivered) {
      // Shipper stays stationary at the restaurant while kitchen cooks,
      // or at customer's home once delivered.
      _progressAnimation = const AlwaysStoppedAnimation(1.0);
      return;
    }

    final glideDuration = Duration(
      milliseconds: (interval.inMilliseconds * 0.92).round().clamp(120, 7400),
    );
    _controller.duration = glideDuration;
    _progressAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    _transformController.dispose();
    super.dispose();
  }

  Offset _project(GeoPoint p) {
    final nx = (p.lng - DeliveryRouteEngine.minLng) /
        (DeliveryRouteEngine.maxLng - DeliveryRouteEngine.minLng);
    final ny = 1.0 -
        (p.lat - DeliveryRouteEngine.minLat) /
            (DeliveryRouteEngine.maxLat - DeliveryRouteEngine.minLat);
    return Offset(
      nx.clamp(0.04, 0.96) * _canvasSize,
      ny.clamp(0.06, 0.94) * _canvasSize,
    );
  }

  void _applyCamera({required Offset targetCanvasPoint, required double scale}) {
    if (_viewportSize == Size.zero) return;
    final clampedScale = scale.clamp(0.45, 2.2);
    final tx = (_viewportSize.width / 2) - targetCanvasPoint.dx * clampedScale;
    final ty = (_viewportSize.height / 2) - targetCanvasPoint.dy * clampedScale;
    final minTx = _viewportSize.width - _canvasSize * clampedScale;
    final minTy = _viewportSize.height - _canvasSize * clampedScale;

    final boundedTx =
        minTx < 0 ? tx.clamp(minTx, 0.0) : (_viewportSize.width - _canvasSize * clampedScale) / 2;
    final boundedTy =
        minTy < 0 ? ty.clamp(minTy, 0.0) : (_viewportSize.height - _canvasSize * clampedScale) / 2;

    final m = Matrix4.identity()
      ..setEntry(0, 0, clampedScale)
      ..setEntry(1, 1, clampedScale)
      ..setEntry(0, 3, boundedTx)
      ..setEntry(1, 3, boundedTy);
    _transformController.value = m;
  }

  void _fitWholeRoute(DeliveryRoute route) {
    if (_viewportSize == Size.zero) return;
    _followShipper = false;
    final pts = route.waypoints.map(_project).toList();
    var minX = pts.first.dx;
    var maxX = pts.first.dx;
    var minY = pts.first.dy;
    var maxY = pts.first.dy;
    for (final p in pts) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }

    // Reserve breathing room for the top floating pill & bottom pins.
    final padX = 110.0;
    final padY = 125.0;
    final routeW = math.max(180.0, (maxX - minX) + padX * 2);
    final routeH = math.max(180.0, (maxY - minY) + padY * 2);
    final scale = math.min(
      _viewportSize.width / routeW,
      _viewportSize.height / routeH,
    );
    final center = Offset((minX + maxX) / 2, (minY + maxY) / 2 - 14);
    _applyCamera(targetCanvasPoint: center, scale: scale);
  }

  void _zoomBy(double factor) {
    if (_viewportSize == Size.zero) return;
    final current = _transformController.value;
    final scale = current.getMaxScaleOnAxis();
    final tx = current.entry(0, 3);
    final ty = current.entry(1, 3);
    final centerCanvas = Offset(
      (_viewportSize.width / 2 - tx) / scale,
      (_viewportSize.height / 2 - ty) / scale,
    );
    _applyCamera(targetCanvasPoint: centerCanvas, scale: scale * factor);
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(deliveryRouteEngineProvider);
    final route = engine.buildRoute(widget.order);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final snapshot = engine.sampleForStatus(
          order: widget.order,
          route: route,
          phaseFraction: _progressAnimation.value,
        );
        final shipperOffset = _project(snapshot.currentPoint);

        if (_followShipper && _viewportSize != Size.zero) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _followShipper) {
              _applyCamera(targetCanvasPoint: shipperOffset, scale: 1.25);
            }
          });
        }

        final distLabel = snapshot.remainingMeters >= 1000
            ? '${(snapshot.remainingMeters / 1000).toStringAsFixed(1)} km'
            : '${snapshot.remainingMeters}m';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                height: 310,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1D232A)
                      : const Color(0xFFF1F3F4),
                  border: Border.all(color: cs.outlineVariant),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final nextSize =
                        Size(constraints.maxWidth, constraints.maxHeight);
                    if (_viewportSize != nextSize) {
                      _viewportSize = nextSize;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _fitWholeRoute(route);
                      });
                    }

                    return Stack(
                      children: [
                        Semantics(
                          label:
                              'Bản đồ theo dõi tài xế trực tiếp: ${snapshot.streetHintVi}',
                          child: InteractiveViewer(
                            transformationController: _transformController,
                            constrained: false,
                            minScale: 0.45,
                            maxScale: 2.2,
                            boundaryMargin: const EdgeInsets.all(60),
                            onInteractionStart: (_) {
                              if (_followShipper) {
                                setState(() => _followShipper = false);
                              }
                            },
                            child: SizedBox(
                              width: _canvasSize,
                              height: _canvasSize,
                              child: CustomPaint(
                                painter: _GoogleMapsSaigonPainter(
                                  isDark: isDark,
                                  route: route,
                                  snapshot: snapshot,
                                  project: _project,
                                  hasBatchStop:
                                      widget.order.batching.extraStopsCount > 0,
                                  restaurantName: widget.order.restaurantName,
                                  destinationLabel:
                                      widget.order.deliveryAddress.label,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Top floating Google/Grab live telemetry pill.
                        Positioned(
                          top: 10,
                          left: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  cs.surfaceContainerLowest.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.16),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.navigation_rounded,
                                  size: 18,
                                  color: cs.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    snapshot.streetHintVi,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Right-hand Google Maps controls (Follow, Fit, +/-).
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _MapIconButton(
                                tooltip: 'Phóng to bản đồ',
                                icon: Icons.add_rounded,
                                onPressed: () => _zoomBy(1.25),
                              ),
                              const SizedBox(height: 6),
                              _MapIconButton(
                                tooltip: 'Thu nhỏ bản đồ',
                                icon: Icons.remove_rounded,
                                onPressed: () => _zoomBy(0.8),
                              ),
                              const SizedBox(height: 6),
                              _MapIconButton(
                                tooltip: 'Bám theo vị trí tài xế',
                                icon: Icons.my_location_rounded,
                                highlighted: _followShipper,
                                onPressed: () {
                                  setState(() => _followShipper = true);
                                  _applyCamera(
                                    targetCanvasPoint: shipperOffset,
                                    scale: 1.25,
                                  );
                                },
                              ),
                              const SizedBox(height: 6),
                              _MapIconButton(
                                tooltip: 'Xem toàn bộ tuyến đường',
                                icon: Icons.fit_screen_rounded,
                                onPressed: () => _fitWholeRoute(route),
                              ),
                            ],
                          ),
                        ),
                        // Bottom-left stylized map badge.
                        Positioned(
                          left: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerLowest
                                  .withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.map_rounded,
                                  size: 13,
                                  color: cs.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Bản đồ TP.HCM · Live',
                                  style: textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // Live Shipper Telemetry Strip.
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: cs.primaryContainer,
                    child: Icon(
                      Icons.delivery_dining_rounded,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${snapshot.driverName} · ${snapshot.driverRating}★',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Biển số ${snapshot.driverPlate} · ${switch (widget.order.status) {
                            OrderStatus.confirmed => 'Đang đến quán',
                            OrderStatus.preparing => 'Đang chờ quán nấu',
                            OrderStatus.delivered => 'Đã đến nơi',
                            _ => 'Còn $distLabel',
                          }}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${(snapshot.progress * 100).round()}%',
                      style: textTheme.labelMedium?.copyWith(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GoogleMapsSaigonPainter extends CustomPainter {
  const _GoogleMapsSaigonPainter({
    required this.isDark,
    required this.route,
    required this.snapshot,
    required this.project,
    required this.hasBatchStop,
    required this.restaurantName,
    required this.destinationLabel,
  });

  final bool isDark;
  final DeliveryRoute route;
  final ShipperSnapshot snapshot;
  final Offset Function(GeoPoint) project;
  final bool hasBatchStop;
  final String restaurantName;
  final String destinationLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final landColor =
        isDark ? const Color(0xFF1D232A) : const Color(0xFFF1F3F4);
    final blockColor =
        isDark ? const Color(0xFF232B34) : const Color(0xFFE6E9EC);
    final parkColor =
        isDark ? const Color(0xFF1F382B) : const Color(0xFFC8E6C9);
    final waterColor =
        isDark ? const Color(0xFF162C3D) : const Color(0xFFAADAFF);
    final minorRoadColor =
        isDark ? const Color(0xFF2E3742) : const Color(0xFFFFFFFF);
    final minorRoadCasing =
        isDark ? const Color(0xFF181E24) : const Color(0xFFDADCE0);
    final majorRoadFill =
        isDark ? const Color(0xFF475569) : const Color(0xFFFDE293);
    final majorRoadCasing =
        isDark ? const Color(0xFF6B5A38) : const Color(0xFFF2B65A);
    final labelColor =
        isDark ? const Color(0xFFAEB9C6) : const Color(0xFF4B5563);
    final landmarkColor =
        isDark ? const Color(0xFF81C784) : const Color(0xFF1B5E20);

    // 1. Base land canvas.
    canvas.drawRect(Offset.zero & size, Paint()..color = landColor);

    // 2. Subtle urban city building blocks (Google Maps vector feel).
    final blockPaint = Paint()..color = blockColor;
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 8; col++) {
        if ((row + col) % 3 == 0) continue;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(28 + col * 86.0, 26 + row * 84.0, 56, 50),
          const Radius.circular(6),
        );
        canvas.drawRRect(rect, blockPaint);
      }
    }

    // 3. Saigon Parks (Công viên Tao Đàn, Công viên 23/9, CV Văn Lang).
    final parkPaint = Paint()..color = parkColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(255, 165, 118, 72),
        const Radius.circular(18),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(445, 315, 138, 56),
        const Radius.circular(16),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(55, 435, 92, 68),
        const Radius.circular(16),
      ),
      parkPaint,
    );

    // 4. Kênh Tàu Hủ / Bến Nghé waterfront curve at bottom.
    final canalPath = Path()
      ..moveTo(0, 628)
      ..quadraticBezierTo(240, 596, 460, 634)
      ..quadraticBezierTo(600, 654, size.width, 616)
      ..lineTo(size.width, 676)
      ..quadraticBezierTo(590, 704, 450, 684)
      ..quadraticBezierTo(240, 648, 0, 680)
      ..close();
    canvas.drawPath(canalPath, Paint()..color = waterColor);

    // 5. Minor Saigon street grid (with casings).
    final minorCasingPaint = Paint()
      ..color = minorRoadCasing
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final minorFillPaint = Paint()
      ..color = minorRoadColor
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    final minorLines = <(Offset, Offset)>[
      (const Offset(0, 110), Offset(size.width, 110)),
      (const Offset(0, 238), Offset(size.width, 238)),
      (const Offset(0, 398), Offset(size.width, 398)),
      (const Offset(0, 530), Offset(size.width, 530)),
      (const Offset(115, 0), Offset(115, size.height)),
      (const Offset(295, 0), Offset(295, size.height)),
      (const Offset(455, 0), Offset(455, size.height)),
      (const Offset(610, 0), Offset(610, size.height)),
    ];
    for (final (a, b) in minorLines) {
      canvas.drawLine(a, b, minorCasingPaint);
    }
    for (final (a, b) in minorLines) {
      canvas.drawLine(a, b, minorFillPaint);
    }

    // 6. Major Saigon boulevards matching our DeliveryRouteEngine corridors!
    final yNtmk = project(const GeoPoint(10.7705, 106.6868)).dy;
    final yThd = project(const GeoPoint(10.7662, 106.6868)).dy;
    final xNvc = project(const GeoPoint(10.7628, 106.6822)).dx;
    final xCmt8 = project(const GeoPoint(10.7705, 106.6868)).dx;
    final xLeLoi = project(const GeoPoint(10.7748, 106.6952)).dx;

    final majorCasingPaint = Paint()
      ..color = majorRoadCasing
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.round;
    final majorFillPaint = Paint()
      ..color = majorRoadFill
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;

    final majorRoads = <(Offset, Offset)>[
      (Offset(0, yNtmk), Offset(size.width, yNtmk)), // Đ. Nguyễn Thị Minh Khai
      (Offset(0, yThd), Offset(size.width, yThd)), // Đ. Trần Hưng Đạo
      (Offset(xNvc, 0), Offset(xNvc, size.height)), // Đ. Nguyễn Văn Cừ
      (Offset(xCmt8, 0), Offset(xCmt8, size.height)), // Đ. Cách Mạng Tháng 8
      (Offset(xLeLoi, 0), Offset(xLeLoi, 580)), // Đ. Lê Lợi / Pasteur
      (const Offset(0, 608), Offset(size.width, 594)), // ĐL Võ Văn Kiệt
    ];
    for (final (a, b) in majorRoads) {
      canvas.drawLine(a, b, majorCasingPaint);
    }
    for (final (a, b) in majorRoads) {
      canvas.drawLine(a, b, majorFillPaint);
    }

    // Roundabout at Ngã 6 Cộng Hòa (CMT8 x NTMK).
    final roundabout = Offset(xCmt8, yNtmk);
    canvas.drawCircle(roundabout, 16, Paint()..color = majorRoadCasing);
    canvas.drawCircle(roundabout, 13, Paint()..color = majorRoadFill);
    canvas.drawCircle(roundabout, 6, Paint()..color = parkColor);

    // 7. Authentic Google Maps street & landmark labels.
    _drawMapLabel(canvas, 'Đ. Nguyễn Thị Minh Khai', Offset(430, yNtmk - 16), labelColor);
    _drawMapLabel(canvas, 'Đ. Trần Hưng Đạo', Offset(470, yThd - 16), labelColor);
    _drawMapLabel(canvas, 'Đ. Nguyễn Văn Cừ', Offset(xNvc - 66, 290), labelColor);
    _drawMapLabel(canvas, 'ĐL. Võ Văn Kiệt', Offset(260, 584), labelColor);
    _drawMapLabel(canvas, 'Kênh Tàu Hủ', Offset(350, 646), isDark ? const Color(0xFF64B5F6) : const Color(0xFF1565C0));
    _drawMapLabel(canvas, 'CV Tao Đàn', const Offset(276, 194), landmarkColor);
    _drawMapLabel(canvas, 'CV 23/9', const Offset(486, 336), landmarkColor);
    _drawMapLabel(canvas, 'Ngã 6', Offset(xCmt8 + 18, yNtmk + 12), labelColor);

    // 8. Google Maps / Grab Live Route Polyline (casing + approach + blue/emerald trail + chevrons).
    final allPts = route.waypoints.map(project).toList();
    final approachPts = snapshot.approachPoints.map(project).toList();
    final completedPts = snapshot.completedPoints.map(project).toList();
    final remainingPts = snapshot.remainingPoints.map(project).toList();

    final routeCasingColor =
        isDark ? const Color(0xFF0A2E1A) : const Color(0xFF0B57D0).withValues(alpha: 0.22);
    final activeRouteColor =
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF00873C);
    final remainingRouteColor = hasBatchStop
        ? (isDark ? const Color(0xFFFF8F66) : const Color(0xFFD9531E))
        : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF1A73E8));

    if (approachPts.length >= 2) {
      _drawPolyline(
        canvas,
        approachPts,
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
        5.5,
      );
    }
    _drawPolyline(canvas, allPts, routeCasingColor, 13);
    _drawPolyline(canvas, remainingPts, remainingRouteColor, 7);
    _drawPolyline(canvas, completedPts, activeRouteColor, 7.5);
    _drawRouteChevrons(canvas, remainingPts, Colors.white.withValues(alpha: 0.88));

    // 9. Pins: Restaurant, optional Batching Stop, Customer Home, and Live Shipper.
    final shopPos = project(route.restaurantPoint);
    final homePos = project(route.customerPoint);
    final shipperPos = project(snapshot.currentPoint);

    _drawTeardropPin(
      canvas,
      shopPos,
      fillColor: const Color(0xFFE53935),
      tagText: _shortName(restaurantName),
      glyph: 'Q',
      isDark: isDark,
    );

    if (route.batchStopPoint != null) {
      _drawTeardropPin(
        canvas,
        project(route.batchStopPoint!),
        fillColor: const Color(0xFFEF6C00),
        tagText: 'Điểm ghép (+6p)',
        glyph: '1',
        isDark: isDark,
      );
    }

    // Google blue-dot home pin (shifted tag below so it never collides with shipper).
    canvas.drawCircle(
      homePos,
      20,
      Paint()..color = const Color(0xFF1A73E8).withValues(alpha: 0.18),
    );
    canvas.drawCircle(homePos, 9, Paint()..color = Colors.white);
    canvas.drawCircle(homePos, 6.5, Paint()..color = const Color(0xFF1A73E8));
    _drawPillTag(
      canvas,
      _shortName(destinationLabel),
      Offset(homePos.dx, homePos.dy + 22),
      bg: isDark ? const Color(0xFF1E293B) : Colors.white,
      fg: isDark ? Colors.white : const Color(0xFF111827),
    );

    // Live Shipper Marker (rotates smoothly with road heading + live phase bubble!).
    _drawShipperBike(
      canvas,
      shipperPos,
      headingRad: snapshot.headingRad,
      accent: activeRouteColor,
      bubbleText: snapshot.bubbleTextVi,
      isDark: isDark,
    );
  }

  void _drawPolyline(
    Canvas canvas,
    List<Offset> pts,
    Color color,
    double width,
  ) {
    if (pts.length < 2) return;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawRouteChevrons(Canvas canvas, List<Offset> pts, Color color) {
    if (pts.length < 2) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final dist = (b - a).distance;
      if (dist < 40) continue;
      final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      final count = (dist / 48).floor();
      for (var k = 1; k <= count; k++) {
        final t = k / (count + 1);
        final pos = Offset.lerp(a, b, t)!;
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(angle);
        final chevron = Path()
          ..moveTo(-3.5, -3.5)
          ..lineTo(2.5, 0)
          ..lineTo(-3.5, 3.5);
        canvas.drawPath(chevron, paint);
        canvas.restore();
      }
    }
  }

  void _drawTeardropPin(
    Canvas canvas,
    Offset pos, {
    required Color fillColor,
    required String tagText,
    required String glyph,
    required bool isDark,
  }) {
    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: pos.translate(0, 2), width: 16, height: 6),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    // Teardrop head.
    final center = pos.translate(0, -16);
    final tail = Path()
      ..moveTo(pos.dx, pos.dy)
      ..lineTo(center.dx - 10, center.dy + 4)
      ..lineTo(center.dx + 10, center.dy + 4)
      ..close();
    canvas.drawPath(tail, Paint()..color = fillColor);
    canvas.drawCircle(center, 12, Paint()..color = fillColor);
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final glyphPainter = TextPainter(
      text: TextSpan(
        text: glyph,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyphPainter.paint(
      canvas,
      Offset(
        center.dx - glyphPainter.width / 2,
        center.dy - glyphPainter.height / 2,
      ),
    );

    _drawPillTag(
      canvas,
      tagText,
      pos.translate(0, -39),
      bg: isDark ? const Color(0xFF1E293B) : Colors.white,
      fg: isDark ? Colors.white : const Color(0xFF111827),
    );
  }

  void _drawShipperBike(
    Canvas canvas,
    Offset pos, {
    required double headingRad,
    required Color accent,
    required String bubbleText,
    required bool isDark,
  }) {
    // Radar pulse halo.
    canvas.drawCircle(pos, 26, Paint()..color = accent.withValues(alpha: 0.22));
    // Navigation arrow ring pointing in driving direction.
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(headingRad);
    final arrow = Path()
      ..moveTo(21, 0)
      ..lineTo(12, -6)
      ..lineTo(12, 6)
      ..close();
    canvas.drawPath(arrow, Paint()..color = accent);
    canvas.restore();

    // Shipper circular puck.
    canvas.drawCircle(
      pos.translate(0, 2),
      15,
      Paint()..color = Colors.black.withValues(alpha: 0.26),
    );
    canvas.drawCircle(pos, 15, Paint()..color = accent);
    canvas.drawCircle(
      pos,
      15,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    final iconPainter = TextPainter(
      text: const TextSpan(
        text: '🛵',
        style: TextStyle(fontSize: 14),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    iconPainter.paint(
      canvas,
      Offset(pos.dx - iconPainter.width / 2, pos.dy - iconPainter.height / 2),
    );

    _drawPillTag(
      canvas,
      bubbleText,
      pos.translate(0, -28),
      bg: accent,
      fg: isDark ? const Color(0xFF003919) : Colors.white,
    );
  }

  void _drawPillTag(
    Canvas canvas,
    String text,
    Offset center, {
    required Color bg,
    required Color fg,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: painter.width + 14,
        height: painter.height + 6,
      ),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      rect.shift(const Offset(0, 1.5)),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawRRect(rect, Paint()..color = bg);
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  void _drawMapLabel(Canvas canvas, String text, Offset pos, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, pos);
  }

  String _shortName(String name) =>
      name.length <= 18 ? name : '${name.substring(0, 17)}…';

  @override
  bool shouldRepaint(covariant _GoogleMapsSaigonPainter oldDelegate) {
    return oldDelegate.snapshot.currentPoint.lat != snapshot.currentPoint.lat ||
        oldDelegate.snapshot.currentPoint.lng != snapshot.currentPoint.lng ||
        oldDelegate.snapshot.bubbleTextVi != snapshot.bubbleTextVi ||
        oldDelegate.isDark != isDark ||
        oldDelegate.hasBatchStop != hasBatchStop;
  }
}

class _MapIconButton extends StatelessWidget {
  const _MapIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: highlighted ? cs.primary : cs.surfaceContainerLowest,
      shape: const CircleBorder(),
      elevation: 2,
      child: SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          padding: EdgeInsets.zero,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(
            icon,
            size: 20,
            color: highlighted ? cs.onPrimary : cs.onSurface,
          ),
        ),
      ),
    );
  }
}
