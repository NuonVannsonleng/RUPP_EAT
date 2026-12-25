import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/motion.dart';
import 'campus_map_data.dart';

/// Georeference for the official 3D campus drawing (assets/images/rupp_3d_map.json):
/// image x/y = affine(lat, lng), fitted on numbered buildings.
class Map3dCalibration {
  Map3dCalibration(this.image, this.size, this._x, this._y);
  final String image;
  final Size size;
  final List<double> _x;
  final List<double> _y;

  Offset toImage(LatLng p) => Offset(
        _x[0] * p.latitude + _x[1] * p.longitude + _x[2],
        _y[0] * p.latitude + _y[1] * p.longitude + _y[2],
      );

  static Future<Map3dCalibration> load() async {
    final j = jsonDecode(await rootBundle.loadString('assets/images/rupp_3d_map.json')) as Map<String, dynamic>;
    return Map3dCalibration(
      j['image'],
      Size(toDouble(j['width']), toDouble(j['height'])),
      (j['x'] as List).map(toDouble).toList(),
      (j['y'] as List).map(toDouble).toList(),
    );
  }
}

/// The official "Map of Royal University of Phnom Penh" with live store pins
/// (logos) and the New Food Court outlined. Pinch to zoom, drag to pan.
///
/// Food court stalls sit at their real spots inside the court, only metres apart,
/// so their logos shrink and overlap when zoomed out and separate as you zoom in.
/// Tapping the "New Food Court" label zooms straight to the court.
/// In dark mode it is night: a dark sky, lamps on the buildings and a glowing court.
class Campus3DMap extends StatefulWidget {
  const Campus3DMap({
    super.key,
    required this.campus,
    required this.onStoreTap,
    this.highlightBuildingCode = 'FC',
    this.startZoom = 1.6,
    this.courtOffset = Offset.zero,
    this.intro = false,
    this.spotlight = false,
  });

  /// Null while it loads: the drawing shows without pins.
  final CampusMap? campus;
  final ValueChanged<MapStore> onStoreTap;
  final String highlightBuildingCode;
  final double startZoom;

  /// Moves the food court away from the middle at the start, as a part of the view's size.
  final Offset courtOffset;

  /// Opens on the whole campus and flies to the food court.
  final bool intro;

  /// Presents one open store after another.
  final bool spotlight;

  @override
  State<Campus3DMap> createState() => _Campus3DMapState();
}

///
/// Smoothness: pan/zoom never rebuilds the map. Only the light pin layer follows
/// the zoom (every frame, so pins resize continuously), the map image and the
/// pulsing outline sit behind their own repaint boundaries, and the "fly to the
/// court" animation zooms at an even pace (log scale) along a straight path.
class _Campus3DMapState extends State<Campus3DMap> with TickerProviderStateMixin {
  static const _pinDp = 46.0; // full on-screen pin size
  static const _minCourtPinDp = 22.0; // smallest a food court pin gets when zoomed out

  Map3dCalibration? _cal;
  final _controller = TransformationController();
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  late final AnimationController _zoom = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  /// The pins drop onto the map one after another.
  late final AnimationController _drop = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final Animation<double> _zoomCurve = CurvedAnimation(parent: _zoom, curve: Curves.easeInOutCubic);
  bool _positioned = false;
  bool _dropped = false;

  // "Fly to" path: from/to scene point at the viewport centre and scale.
  Size _viewport = Size.zero;
  Offset _fromFocus = Offset.zero, _toFocus = Offset.zero;
  double _fromScale = 1, _toScale = 1;

  double get _scale => _controller.value.getMaxScaleOnAxis();

  @override
  void initState() {
    super.initState();
    Map3dCalibration.load().then((c) {
      if (mounted) setState(() => _cal = c);
    });
    _zoom.addListener(_onZoomTick);
  }

  @override
  void didUpdateWidget(Campus3DMap old) {
    super.didUpdateWidget(old);
    if (old.campus == null && widget.campus != null) _positioned = false; // now the court's place is known
  }

  void _onZoomTick() {
    final cal = _cal;
    if (cal == null) return;
    final t = _zoomCurve.value;
    // Geometric scale interpolation: every frame zooms by the same factor, so it never "rushes" at one end.
    final s = math.exp(_lerp(math.log(_fromScale), math.log(_toScale), t));
    final focus = Offset.lerp(_fromFocus, _toFocus, t)!;
    _controller.value = _viewAt(_viewport, cal, focus, s);
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void dispose() {
    _controller.dispose();
    _pulse.dispose();
    _zoom.dispose();
    _drop.dispose();
    super.dispose();
  }

  /// A view of the map at scale [s] centred on [focus], kept inside the image.
  Matrix4 _viewAt(Size viewport, Map3dCalibration cal, Offset focus, double s) {
    final double dx = (viewport.width / 2 - focus.dx * s).clamp(math.min(0.0, viewport.width - cal.size.width * s), 0.0);
    final double dy = (viewport.height / 2 - focus.dy * s).clamp(math.min(0.0, viewport.height - cal.size.height * s), 0.0);
    return Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, s, 1);
  }

  /// Start on the New Food Court.
  void _initialView(Size viewport, Map3dCalibration cal, Offset focus) {
    if (_positioned) return;
    _positioned = true;
    final fit = _fit(viewport, cal);
    final s = fit * widget.startZoom;
    final target = focus - Offset(widget.courtOffset.dx * viewport.width, widget.courtOffset.dy * viewport.height) / s;
    final fly = widget.intro && !MediaQuery.disableAnimationsOf(context);
    // Set after this frame: the layers listening to the controller are being built right now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.value = _viewAt(viewport, cal, target, fly ? fit : s);
      if (widget.campus == null) return;
      if (fly) _flyTo(target, s, duration: const Duration(milliseconds: 1900));
      if (!_dropped) {
        _dropped = true;
        _drop.forward();
      }
    });
  }

  /// The smallest scale at which the drawing still covers the view.
  static double _fit(Size viewport, Map3dCalibration cal) => math.max(viewport.width / cal.size.width, viewport.height / cal.size.height);

  /// Smoothly fly to [focus] (image pixels) at scale [scale].
  void _flyTo(Offset focus, double scale, {Duration duration = const Duration(milliseconds: 750)}) {
    _fromFocus = _controller.toScene(Offset(_viewport.width / 2, _viewport.height / 2));
    _fromScale = _scale;
    _toFocus = focus;
    _toScale = scale;
    _zoom.duration = duration;
    _zoom.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final cal = _cal;
    if (cal == null) return ColoredBox(color: AppColors.sky, child: const SizedBox.expand());
    final stores = widget.campus?.stores ?? const <MapStore>[];

    CampusBuilding? court;
    for (final b in widget.campus?.buildings ?? const <CampusBuilding>[]) {
      if (b.code == widget.highlightBuildingCode) court = b;
    }
    final courtName = court?.name;
    final courtPx = court == null ? null : cal.toImage(court.position);
    final courtShape = court == null ? const <Offset>[] : [for (final p in court.polygon) cal.toImage(p)];
    final inCourt = courtName == null ? const <MapStore>[] : stores.where((s) => s.building == courtName).toList();
    final others = stores.where((s) => !inCourt.contains(s)).toList();

    // Closest two stalls in the court, in image pixels: decides how far in to zoom.
    var minGap = double.infinity;
    for (var i = 0; i < inCourt.length; i++) {
      for (var j = i + 1; j < inCourt.length; j++) {
        minGap = math.min(minGap, (cal.toImage(inCourt[i].position) - cal.toImage(inCourt[j].position)).distance);
      }
    }

    final lamps = [
      if (AppColors.isDark)
        for (final b in widget.campus?.buildings ?? const <CampusBuilding>[])
          if (b != court) cal.toImage(b.position),
    ];

    return LayoutBuilder(builder: (context, box) {
      final viewport = box.biggest;
      _viewport = viewport;
      _initialView(viewport, cal, courtPx ?? Offset(cal.size.width / 2, cal.size.height / 2));
      final minScale = _fit(viewport, cal);
      // Zoom where neighbouring court pins stop touching (a little air between them).
      final courtZoom = minGap.isFinite && minGap > 0 ? math.max(minScale * 2, (_pinDp + 8) / minGap) : minScale * 4;
      final maxScale = math.max(minScale * 6, courtZoom * 1.25);
      final courtTop = courtShape.isEmpty ? courtPx?.dy : courtShape.map((p) => p.dy).reduce(math.min);

      final map = InteractiveViewer(
        transformationController: _controller,
        constrained: false,
        minScale: minScale,
        maxScale: maxScale,
        boundaryMargin: const EdgeInsets.all(40),
        onInteractionStart: (_) => _zoom.stop(),
        child: SizedBox(
          width: cal.size.width,
          height: cal.size.height,
          child: Stack(clipBehavior: Clip.none, children: [
            // Painted once and reused while panning/zooming.
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  foregroundPainter: AppColors.isDark ? _LampPainter(lamps, courtPx) : null,
                  // The white paper of the drawing takes the color of the sky.
                  child: Image.asset(cal.image, fit: BoxFit.fill, filterQuality: FilterQuality.medium, color: AppColors.sky, colorBlendMode: BlendMode.modulate),
                ),
              ),
            ),
            if (courtShape.length >= 3)
              Positioned.fill(
                child: RepaintBoundary(
                  child: IgnorePointer(child: CustomPaint(painter: _CourtPainter(courtShape, _pulse, _controller))),
                ),
              ),
            // Pins keep the same on-screen size at any zoom, so only this layer follows the zoom.
            Positioned.fill(
              child: RepaintBoundary(
                child: ListenableBuilder(
                  listenable: Listenable.merge([_controller, _drop]),
                  builder: (context, _) {
                    final scale = _scale;
                    final pin = _pinDp / scale;
                    // Court pins fit the space between stalls, so zoomed out they shrink instead of piling up.
                    final courtPin = minGap.isFinite ? (minGap * 0.95).clamp(_minCourtPinDp / scale, pin).toDouble() : pin;
                    return Stack(clipBehavior: Clip.none, children: [
                      for (final (i, s) in others.indexed) _storePin(cal.toImage(s.position), s, pin, i),
                      // Real positions inside the court, each pin centred on its stall.
                      for (final (i, s) in inCourt.indexed) _storePin(cal.toImage(s.position) + Offset(0, courtPin / 2), s, courtPin, i),
                      if (courtPx != null && courtTop != null)
                        Positioned(
                          left: courtPx.dx - 5 * pin,
                          top: courtTop - pin * 1.05 - (inCourt.isEmpty ? 0 : courtPin / 2),
                          width: 10 * pin,
                          child: Center(child: _courtLabel(pin, () => _flyTo(courtPx, courtZoom))),
                        ),
                    ]);
                  },
                ),
              ),
            ),
          ]),
        ),
      );

      return ColoredBox(
        color: AppColors.sky,
        child: Stack(fit: StackFit.expand, children: [
          map,
          if (widget.spotlight && inCourt.isNotEmpty)
            _Spotlight(
              stores: inCourt,
              controller: _controller,
              // Named pins only help while the stalls are too close together to tell apart.
              hiddenFrom: courtZoom * 0.95,
              toImage: (s) => cal.toImage(s.position),
              onTap: widget.onStoreTap,
            ),
        ]),
      );
    });
  }

  Widget _courtLabel(double pin, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: pin * 0.28, vertical: pin * 0.12),
          decoration: BoxDecoration(
            color: AppColors.primaryDark,
            borderRadius: BorderRadius.circular(pin * 0.3),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('New Food Court', style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, fontSize: pin * 0.32)),
            if (!widget.intro) ...[
              SizedBox(width: pin * 0.12),
              Icon(Icons.zoom_in_rounded, color: AppColors.gold, size: pin * 0.38),
            ],
          ]),
        ),
      );

  Widget _storePin(Offset at, MapStore s, double size, int order) {
    final t = ((_drop.value * 1500 - 350 - 70 * math.min(order, 9)) / 500).clamp(0.0, 1.0);
    return Positioned(
        key: ValueKey('pin-${s.id}'),
        left: at.dx - size / 2,
        top: at.dy - size - size * 0.8 * (1 - Curves.easeOutBack.transform(t)),
        width: size,
        height: size,
        child: Opacity(opacity: math.min(1, t * 2), child: GestureDetector(
          // Ignore taps while the zoom animation moves pins under the finger (e.g. a double tap on the label).
          onTap: () {
            if (!_zoom.isAnimating) widget.onStoreTap(s);
          },
          child: Tooltip(
            message: s.name,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: s.isOpenNow ? AppColors.primary : Colors.grey, width: size * 0.06),
                boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
              ),
              child: Padding(
                padding: EdgeInsets.all(size * 0.06),
                child: ClipOval(
                  child: s.logoUrl == null
                      ? Center(child: Icon(Icons.storefront_rounded, size: size * 0.5, color: AppColors.primary))
                      : Image.network(
                          s.logoUrl!,
                          fit: BoxFit.cover,
                          // Decode logos small once; resizing the pin then never re-decodes them.
                          cacheWidth: 160,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          frameBuilder: (_, child, frame, sync) => sync
                              ? child
                              : AnimatedOpacity(
                                  opacity: frame == null ? 0 : 1,
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                  child: child,
                                ),
                          errorBuilder: (_, __, ___) => Center(child: Icon(Icons.storefront_rounded, size: size * 0.5, color: AppPalette.day.primary)),
                          // Closed stores are grey.
                          color: s.isOpenNow ? null : Colors.grey,
                          colorBlendMode: BlendMode.saturation,
                        ),
                ),
              ),
            ),
          ),
        )),
      );
  }
}

/// Lifts one store at a time out of the crowded food court and names it.
class _Spotlight extends StatefulWidget {
  const _Spotlight({required this.stores, required this.controller, required this.hiddenFrom, required this.toImage, required this.onTap});
  final List<MapStore> stores;
  final TransformationController controller;
  final double hiddenFrom;
  final Offset Function(MapStore) toImage;
  final ValueChanged<MapStore> onTap;

  @override
  State<_Spotlight> createState() => _SpotlightState();
}

class _SpotlightState extends State<_Spotlight> {
  static const _size = 52.0;
  Timer? _timer;
  int _turn = 0; // nothing until the map has landed and the pins are down

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _timer = Timer.periodic(const Duration(milliseconds: 3200), (_) => setState(() => _turn++));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_turn == 0) return const SizedBox.shrink();
    final open = widget.stores.where((s) => s.isOpenNow).toList();
    final list = open.isEmpty ? widget.stores : open;
    final store = list[_turn % list.length];

    return LayoutBuilder(
      builder: (context, box) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, child) {
          if (widget.controller.value.getMaxScaleOnAxis() >= widget.hiddenFrom) return const SizedBox.shrink();
          final at = MatrixUtils.transformPoint(widget.controller.value, widget.toImage(store));
          final flip = at.dx > box.maxWidth / 2; // the name goes where there is more room
          final room = (flip ? at.dx : box.maxWidth - at.dx) + _size / 2 - 12;
          return Stack(children: [
            Positioned(
              top: at.dy - _size / 2,
              left: flip ? null : at.dx - _size / 2,
              right: flip ? box.maxWidth - at.dx - _size / 2 : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(_size, room)),
                child: PopIn(
                  key: ValueKey(store.id),
                  alignment: flip ? Alignment.centerRight : Alignment.centerLeft,
                  child: _card(store, flip),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _card(MapStore store, bool flip) => GestureDetector(
        onTap: () => widget.onTap(store),
        child: Container(
          height: _size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(_size),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, textDirection: flip ? TextDirection.rtl : TextDirection.ltr, children: [
            Container(
              width: _size - 6,
              height: _size - 6,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
              child: ClipOval(
                child: ColoredBox(
                  color: Colors.white,
                  child: store.logoUrl == null
                      ? Icon(Icons.storefront_rounded, color: AppPalette.day.primary)
                      : Image.network(store.logoUrl!, fit: BoxFit.cover, cacheWidth: 160,
                          errorBuilder: (_, _, _) => Icon(Icons.storefront_rounded, color: AppPalette.day.primary)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(store.name, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.text, height: 1.2)),
                Text(store.isOpenNow ? 'Open now' : 'Closed now',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: store.isOpenNow ? AppColors.accent : AppColors.textMuted, height: 1.25)),
              ]),
            ),
            const SizedBox(width: 16),
          ]),
        ),
      );
}

/// Night lights: a warm lamp on every building and a big glow over the food court.
class _LampPainter extends CustomPainter {
  _LampPainter(this.lamps, this.court);
  final List<Offset> lamps;
  final Offset? court;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset at, double radius) => canvas.drawCircle(
          at,
          radius,
          Paint()
            ..blendMode = BlendMode.screen
            ..shader = const RadialGradient(
              colors: [Color(0xBFFFD98A), Color(0x52F0A93A), Color(0x00F0A93A)],
              stops: [0, 0.25, 1],
            ).createShader(Rect.fromCircle(center: at, radius: radius)),
        );
    for (final l in lamps) {
      glow(l, 46);
    }
    if (court != null) glow(court!, 130);
  }

  @override
  bool shouldRepaint(_LampPainter old) => old.lamps.length != lamps.length || old.court != court;
}

/// The food court's real footprint, filled gold with a gently "breathing" outline.
class _CourtPainter extends CustomPainter {
  _CourtPainter(this.shape, this.pulse, this.transform) : super(repaint: Listenable.merge([pulse, transform]));
  final List<Offset> shape;
  final Animation<double> pulse;
  final TransformationController transform;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addPolygon(shape, true);
    // Cosine ease 0 -> 1 -> 0: no sudden change of direction when the loop restarts.
    final t = (1 - math.cos(pulse.value * 2 * math.pi)) / 2;
    final strokeWidth = 3 / transform.value.getMaxScaleOnAxis(); // same on-screen width at any zoom
    canvas.drawPath(path, Paint()..color = AppColors.gold.withValues(alpha: 0.22 + 0.18 * t));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = strokeWidth * (1 + 0.6 * t)
        ..color = AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(_CourtPainter old) => old.shape != shape || old.pulse != pulse || old.transform != transform;
}
