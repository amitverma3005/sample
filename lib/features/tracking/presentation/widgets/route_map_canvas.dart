import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/entities/tracking_entities.dart';

/// Zero-API-key CustomPainter telemetry map displaying planned route,
/// live GPS breadcrumbs, background-buffered points, and courier heading.
class RouteMapCanvas extends StatelessWidget {
  const RouteMapCanvas({
    super.key,
    required this.routePreview,
    required this.breadcrumbs,
    required this.currentLocation,
    required this.isBackgrounded,
  });

  final List<LocationPoint> routePreview;
  final List<LocationPoint> breadcrumbs;
  final LocationPoint? currentLocation;
  final bool isBackgrounded;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 210,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RoutePainter(
                  routePreview: routePreview,
                  breadcrumbs: breadcrumbs,
                  currentLocation: currentLocation,
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  currentLocation == null
                      ? 'Waiting for GPS fix...'
                      : '${currentLocation!.latitude.toStringAsFixed(5)}, '
                            '${currentLocation!.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'monospace',
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            if (currentLocation != null)
              Positioned(
                bottom: 10,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    _HudBadge(
                      label:
                          '${currentLocation!.speedKmh.toStringAsFixed(1)} km/h',
                    ),
                    const SizedBox(width: 8),
                    _HudBadge(
                      label:
                          'HDG ${currentLocation!.headingDeg.toStringAsFixed(0)}°',
                    ),
                    const Spacer(),
                    if (isBackgrounded)
                      const _HudBadge(
                        label: 'BG BUFFERING',
                        color: Color(0xFFD97706),
                      )
                    else
                      _HudBadge(
                        label: '±${currentLocation!.accuracyMeters.toStringAsFixed(1)}m',
                        color: const Color(0xFF059669),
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

class _HudBadge extends StatelessWidget {
  const _HudBadge({required this.label, this.color = const Color(0xFF334155)});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.routePreview,
    required this.breadcrumbs,
    required this.currentLocation,
  });

  final List<LocationPoint> routePreview;
  final List<LocationPoint> breadcrumbs;
  final LocationPoint? currentLocation;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF334155).withValues(alpha: 0.45)
      ..strokeWidth = 1;

    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final allPoints = <LocationPoint>[
      ...routePreview,
      ...breadcrumbs,
      ?currentLocation,
    ];
    if (allPoints.isEmpty) return;

    var minLat = allPoints.first.latitude;
    var maxLat = allPoints.first.latitude;
    var minLng = allPoints.first.longitude;
    var maxLng = allPoints.first.longitude;

    for (final p in allPoints) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    final latSpan = math.max(0.002, maxLat - minLat);
    final lngSpan = math.max(0.002, maxLng - minLng);
    const padding = 34.0;
    final drawW = size.width - padding * 2;
    final drawH = size.height - padding * 2;

    Offset project(LocationPoint p) {
      final nx = (p.longitude - minLng) / lngSpan;
      final ny = 1.0 - ((p.latitude - minLat) / latSpan);
      return Offset(padding + nx * drawW, padding + ny * drawH);
    }

    if (routePreview.length >= 2) {
      final routePath = Path()..moveTo(project(routePreview.first).dx, project(routePreview.first).dy);
      for (final p in routePreview.skip(1)) {
        final pt = project(p);
        routePath.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        routePath,
        Paint()
          ..color = const Color(0xFF475569)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    if (breadcrumbs.length >= 2) {
      final trailPath = Path()
        ..moveTo(project(breadcrumbs.first).dx, project(breadcrumbs.first).dy);
      for (final p in breadcrumbs.skip(1)) {
        final pt = project(p);
        trailPath.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        trailPath,
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3.5,
      );
    }

    for (final p in breadcrumbs) {
      final pt = project(p);
      canvas.drawCircle(
        pt,
        3,
        Paint()
          ..color = p.isBackgroundBuffered
              ? const Color(0xFFF59E0B)
              : const Color(0xFF38BDF8),
      );
    }

    if (currentLocation != null) {
      final pos = project(currentLocation!);
      canvas.drawCircle(
        pos,
        14,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        pos,
        7,
        Paint()..color = const Color(0xFF22D3EE),
      );
      canvas.drawCircle(
        pos,
        7,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoutePainter oldDelegate) => true;
}
