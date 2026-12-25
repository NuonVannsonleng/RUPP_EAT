import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A RUPP Eat pickup ticket: a green stub, a tear-off line with a notch at each
/// end, and a slip. Used for log in, the placed order and the pickup code.
class Ticket extends StatefulWidget {
  const Ticket({super.key, required this.stub, required this.slip, this.slipColor, this.photo = false, this.shadow = false, this.printing = false});

  final Widget stub;
  final Widget slip;
  final Color? slipColor;

  /// Shows the RUPP building faintly on the stub.
  final bool photo;
  final bool shadow;

  /// Prints the ticket once: the stub lands, then the slip feeds out from under it.
  final bool printing;

  @override
  State<Ticket> createState() => _TicketState();
}

class _TicketState extends State<Ticket> with SingleTickerProviderStateMixin {
  static const _radius = 20.0;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1050), value: widget.printing ? 0 : 1);
  late final Animation<double> _land = CurvedAnimation(parent: _c, curve: const Interval(0, 0.42, curve: Curves.easeOutCubic));
  late final Animation<double> _feed = CurvedAnimation(parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    if (widget.printing) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _land,
        child: AnimatedBuilder(
          animation: _land,
          builder: (_, child) => Transform.translate(offset: Offset(0, -18 * (1 - _land.value)), child: child),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_radius),
              // Outer only, so the map behind stays clear inside the notches.
              boxShadow: widget.shadow ? [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 24, blurStyle: BlurStyle.outer)] : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              ClipPath(
                clipper: const _HalfClipper(top: true),
                child: ColoredBox(
                  color: AppColors.brand,
                  child: Stack(children: [
                    if (widget.photo)
                      Positioned.fill(
                        child: Image.asset('assets/images/rupp_building.webp',
                            fit: BoxFit.cover, alignment: Alignment.bottomCenter, opacity: const AlwaysStoppedAnimation(0.2)),
                      ),
                    SizedBox(width: double.infinity, child: widget.stub),
                    const Positioned(left: 20, right: 20, bottom: 0, child: SizedBox(height: 2, child: CustomPaint(painter: _DashPainter()))),
                  ]),
                ),
              ),
              ClipRect(
                child: AnimatedBuilder(
                  animation: _feed,
                  builder: (_, child) => Align(alignment: Alignment.bottomCenter, heightFactor: _feed.value, child: child),
                  child: ClipPath(
                    clipper: const _HalfClipper(top: false),
                    child: Material(
                      color: widget.slipColor ?? AppColors.surface,
                      child: SizedBox(width: double.infinity, child: widget.slip),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Rounded at the outer corners, with quarter circles cut out along the tear-off line.
class _HalfClipper extends CustomClipper<Path> {
  const _HalfClipper({required this.top});
  final bool top;
  static const _notch = 12.0;

  @override
  Path getClip(Size size) {
    const r = Radius.circular(_TicketState._radius);
    final tear = top ? size.height : 0.0;
    return Path.combine(
      PathOperation.difference,
      Path()
        ..addRRect(top
            ? RRect.fromRectAndCorners(Offset.zero & size, topLeft: r, topRight: r)
            : RRect.fromRectAndCorners(Offset.zero & size, bottomLeft: r, bottomRight: r)),
      Path()
        ..addOval(Rect.fromCircle(center: Offset(0, tear), radius: _notch))
        ..addOval(Rect.fromCircle(center: Offset(size.width, tear), radius: _notch)),
    );
  }

  @override
  bool shouldReclip(_HalfClipper old) => old.top != top;
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.4);
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 6, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}
