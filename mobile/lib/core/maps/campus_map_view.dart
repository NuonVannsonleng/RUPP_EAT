import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../theme/app_theme.dart';
import 'campus_map_data.dart';

/// A pin on a campus map.
class CampusPin {
  const CampusPin({required this.id, required this.position, required this.title, this.subtitle, this.onTap});
  final String id;
  final LatLng position;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
}

const _pinColor = Color(0xFFE08A00);

/// Google Map colors for dark mode.
const _nightStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#14211f"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#a0b3ab"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#0c1716"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#294040"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#1a372a"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#17304a"}]}
]
''';

/// Google Map locked to RUPP Campus I: camera bounds = campus outline, zoom 16–20,
/// with the real building footprints drawn on top. Falls back to a drawn campus
/// plan (same real coordinates) when no Google Maps key is configured.
class CampusMapView extends StatefulWidget {
  const CampusMapView({
    super.key,
    required this.campus,
    this.pins = const [],
    this.highlightBuildingIds = const {},
    this.compact = false,
  });

  final CampusMap campus;
  final List<CampusPin> pins;
  final Set<String> highlightBuildingIds;
  final bool compact;

  @override
  State<CampusMapView> createState() => CampusMapViewState();
}

class CampusMapViewState extends State<CampusMapView> {
  bool? _google;
  GoogleMapController? _controller;

  @override
  void initState() {
    super.initState();
    MapsConfig.hasGoogleMapsKey().then((v) {
      if (mounted) setState(() => _google = v);
    });
  }

  /// Smoothly centre on a point (used by store lists under the map).
  Future<void> focus(LatLng target, {double zoom = 18.5}) async {
    await _controller?.animateCamera(CameraUpdate.newLatLngZoom(target, zoom));
  }

  @override
  Widget build(BuildContext context) {
    if (_google == null) return ColoredBox(color: AppColors.primaryLight);
    return Stack(children: [
      Positioned.fill(child: _google! ? _googleMap() : _FallbackCampusMap(view: widget)),
      Positioned(
        left: 8,
        bottom: 4,
        child: Text(
          _google! ? '© OpenStreetMap contributors (buildings)' : '© OpenStreetMap contributors',
          style: TextStyle(fontSize: 9, color: AppColors.text.withValues(alpha: 0.6)),
        ),
      ),
      if (!_google! && !widget.compact)
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: AppColors.surface.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(10)),
            child: Text(
              'Campus plan view · add MAPS_API_KEY in android/local.properties for the Google map',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
        ),
    ]);
  }

  Widget _googleMap() {
    final campus = widget.campus;
    final polygons = <Polygon>{
      Polygon(
        polygonId: const PolygonId('campus'),
        points: campus.outline,
        strokeColor: AppColors.primary,
        strokeWidth: 3,
        fillColor: AppColors.primary.withValues(alpha: 0.04),
      ),
      for (final b in campus.buildings)
        if (b.polygon.length >= 3)
          Polygon(
            polygonId: PolygonId(b.id),
            points: b.polygon,
            strokeWidth: 1,
            strokeColor: AppColors.primary,
            fillColor: widget.highlightBuildingIds.contains(b.id)
                ? AppColors.accent.withValues(alpha: 0.35)
                : AppColors.primary.withValues(alpha: 0.16),
            zIndex: 1,
          ),
    };
    final markers = <Marker>{
      for (final p in widget.pins)
        Marker(
          markerId: MarkerId(p.id),
          position: p.position,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
          infoWindow: InfoWindow(title: p.title, snippet: p.subtitle, onTap: p.onTap),
          zIndexInt: 2,
        ),
    };
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: campus.center, zoom: widget.compact ? 16.6 : 17.2),
      cameraTargetBounds: CameraTargetBounds(campus.paddedBounds),
      minMaxZoomPreference: const MinMaxZoomPreference(16, 20.5),
      polygons: polygons,
      markers: markers,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      zoomControlsEnabled: !widget.compact,
      buildingsEnabled: false,
      style: AppColors.isDark ? _nightStyle : null,
      onMapCreated: (c) => _controller = c,
    );
  }
}

/// Drawn campus plan used when Google Maps has no API key: same real coordinates
/// (campus outline, building footprints, pins).
class _FallbackCampusMap extends StatelessWidget {
  const _FallbackCampusMap({required this.view});
  final CampusMapView view;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final b = view.campus.bounds;
      const m = 0.00015; // ~15 m margin around the campus outline
      final proj = _Projection(
        LatLngBounds(southwest: LatLng(b.southwest.latitude - m, b.southwest.longitude - m), northeast: LatLng(b.northeast.latitude + m, b.northeast.longitude + m)),
        box.biggest,
      );
      // Pinch to zoom / drag, limited to the campus.
      return InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: _plan(context, box, proj),
      );
    });
  }

  Widget _plan(BuildContext context, BoxConstraints box, _Projection proj) {
    {
      return GestureDetector(
        onTapUp: (d) {
          for (final p in view.pins.reversed) {
            if ((proj.toScreen(p.position) - d.localPosition).distance < 22) {
              _showPin(context, p);
              return;
            }
          }
        },
        child: Stack(children: [
          CustomPaint(size: box.biggest, painter: _CampusPainter(view, proj)),
          for (final p in view.pins)
            Positioned(
              left: proj.toScreen(p.position).dx - 15,
              top: proj.toScreen(p.position).dy - 34,
              child: IgnorePointer(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(color: _pinColor, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)]),
                    child: const Icon(Icons.storefront_rounded, size: 16, color: Colors.white),
                  ),
                  Container(width: 2, height: 4, color: _pinColor),
                ]),
              ),
            ),
        ]),
      );
    }
  }

  void _showPin(BuildContext context, CampusPin p) {
    if (p.onTap != null) {
      p.onTap!();
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text([p.title, p.subtitle].whereType<String>().join(' · '))));
  }
}

class _Projection {
  _Projection(this.bounds, this.size) {
    final latSpan = bounds.northeast.latitude - bounds.southwest.latitude;
    final lngSpan = (bounds.northeast.longitude - bounds.southwest.longitude) * math.cos(bounds.southwest.latitude * math.pi / 180);
    scale = math.min(size.width / lngSpan, size.height / latSpan);
    offset = Offset((size.width - lngSpan * scale) / 2, (size.height - latSpan * scale) / 2);
  }
  final LatLngBounds bounds;
  final Size size;
  late final double scale;
  late final Offset offset;
  double get _cos => math.cos(bounds.southwest.latitude * math.pi / 180);

  Offset toScreen(LatLng p) => Offset(
        offset.dx + (p.longitude - bounds.southwest.longitude) * _cos * scale,
        offset.dy + (bounds.northeast.latitude - p.latitude) * scale,
      );

}

class _CampusPainter extends CustomPainter {
  _CampusPainter(this.view, this.proj);
  final CampusMapView view;
  final _Projection proj;

  Path _path(List<LatLng> pts) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = proj.toScreen(pts[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.isDark ? const Color(0xFF14211F) : const Color(0xFFEFEDE6));
    final outline = _path(view.campus.outline);
    canvas.drawPath(outline, Paint()..color = AppColors.primaryLight);
    canvas.drawPath(outline, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = AppColors.primary);

    for (final b in view.campus.buildings) {
      if (b.polygon.length < 3) continue;
      final hl = view.highlightBuildingIds.contains(b.id);
      final p = _path(b.polygon);
      canvas.drawPath(p, Paint()..color = hl ? AppColors.accent.withValues(alpha: 0.55) : AppColors.isDark ? const Color(0xFF35524A) : const Color(0xFFB9C9BE));
      canvas.drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.primary);
      if (!view.compact) {
        final tp = TextPainter(
          text: TextSpan(text: b.code, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.text)),
          textDirection: TextDirection.ltr,
        )..layout();
        final c = proj.toScreen(b.position);
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CampusPainter old) => true;
}
