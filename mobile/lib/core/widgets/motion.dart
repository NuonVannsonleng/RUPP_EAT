import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// Finite animations finish almost at once when the phone asks for reduced motion (Flutter does that).
// Looping ones have to check it themselves, as [Loop] does.

/// Fades and slides a list item in, one after another by [index]. Runs once per item.
class Entrance extends StatefulWidget {
  const Entrance({super.key, this.index = 0, required this.child});
  final int index;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static const _count = 8; // items further down are already there when you scroll to them
  static const _step = 55, _rise = 420; // milliseconds
  late final bool _animate = widget.index < _count;
  late final int _total = _rise + _step * math.min(widget.index, _count);
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: _total), value: _animate ? 0 : 1);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Interval(1 - _rise / _total, 1, curve: Curves.easeOutCubic));

  /// Lists would otherwise rebuild the item, and replay this, when you scroll back up.
  @override
  bool get wantKeepAlive => _animate;

  @override
  void initState() {
    super.initState();
    if (_animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, child) => Transform.translate(offset: Offset(0, 18 * (1 - _t.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Runs [builder] with a value going 0 to 1 over and over, or holds it at 0 for reduced motion.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.duration, required this.builder, this.child});
  final Duration duration;
  final Widget Function(BuildContext context, double t, Widget? child) builder;
  final Widget? child;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.reset();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(animation: _c, builder: (context, child) => widget.builder(context, _c.value, child), child: widget.child),
      );
}

/// An order status icon that acts out what the store is doing: the hourglass
/// turns over, the pot is stirred, the ready box hops.
class LiveStatusIcon extends StatelessWidget {
  const LiveStatusIcon({super.key, required this.status, required this.icon, required this.color, this.size = 28});
  final String status;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final child = Icon(icon, color: color, size: size);
    return switch (status) {
      'pending' => Loop(
          duration: const Duration(milliseconds: 2400),
          builder: (_, t, child) => Transform.rotate(angle: math.pi * Curves.easeInOut.transform(((t - 0.7) / 0.3).clamp(0, 1)), child: child),
          child: child,
        ),
      'preparing' => Loop(
          duration: const Duration(milliseconds: 1100),
          builder: (_, t, child) => Transform.rotate(angle: 0.16 * math.sin(t * 2 * math.pi), alignment: const Alignment(0, 0.6), child: child),
          child: child,
        ),
      'ready' => Loop(
          duration: const Duration(milliseconds: 1800),
          builder: (_, t, child) {
            double hop(double from, double to, double height) => t < from || t > to ? 0 : height * math.sin(math.pi * (t - from) / (to - from));
            return Transform.translate(offset: Offset(0, -hop(0.5, 0.72, size * 0.24) - hop(0.72, 0.88, size * 0.12)), child: child);
          },
          child: child,
        ),
      _ => child,
    };
  }
}

/// A dot with a soft ring spreading out of it: "live right now".
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, required this.color, this.size = 9});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Halo(color: color, child: Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle)));
}

/// The spreading ring on its own, around any round [child].
class Halo extends StatelessWidget {
  const Halo({super.key, required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Loop(
        duration: const Duration(milliseconds: 1800),
        builder: (_, t, child) => DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: t == 0 ? null : [BoxShadow(color: color.withValues(alpha: 0.55 * (1 - t)), spreadRadius: 9 * Curves.easeOut.transform(t))],
          ),
          child: child,
        ),
        child: child,
      );
}

/// Bounces its child in whenever [value] changes (cart counts, quantities).
class PopOnChange extends StatelessWidget {
  const PopOnChange({super.key, required this.value, required this.child, this.from = 0.5});
  final Object value;
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        reverseDuration: Duration.zero,
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, a) => ScaleTransition(scale: Tween(begin: from, end: 1.0).animate(a), child: child),
        child: KeyedSubtree(key: ValueKey(value), child: child),
      );
}

/// Grows its child in with a little spring, once.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.from = 0.6, this.alignment = Alignment.center});
  final Widget child;
  final double from;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 380),
        builder: (_, t, child) => Opacity(
          opacity: math.min(1, t * 2.5),
          child: Transform.scale(scale: from + (1 - from) * Curves.easeOutBack.transform(t), alignment: alignment, child: child),
        ),
        child: child,
      );
}

/// The pickup code: each digit rolls up into place after the one before it.
class RollingCode extends StatelessWidget {
  const RollingCode(this.code, {super.key, required this.style});
  final String code;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final total = 450 + 110 * code.length;
    return Semantics(
      label: code.split('').join(' '),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(code),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: total),
        builder: (_, t, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < code.length; i++)
            () {
              final own = Curves.easeOutCubic.transform(((t * total - 110 * i) / 450).clamp(0, 1));
              return ClipRect(
                child: Transform.translate(
                  offset: Offset(0, (style.fontSize ?? 24) * 1.1 * (1 - own)),
                  child: Opacity(opacity: own, child: Text(code[i], style: style)),
                ),
              );
            }(),
        ]),
      ),
    );
  }
}

/// Shakes sideways once when it first shows. Give it a new key to shake again.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, t, child) => Transform.translate(offset: Offset(8 * math.sin(t * 5 * math.pi) * (1 - t), 0), child: child),
        child: child,
      );
}

/// Shrinks slightly while pressed.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  void _set(bool down) {
    if (_down != down && (widget.enabled || !down)) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(scale: _down ? 0.97 : 1, duration: const Duration(milliseconds: 110), child: widget.child),
      );
}

/// Grey shapes with a light passing over them, in the layout of what is loading.
class Skeleton extends StatelessWidget {
  /// Big photo cards, like the store list.
  const Skeleton.cards({super.key, this.count = 3, this.padding = const EdgeInsets.all(20)}) : _height = 222;

  /// Short rows, like orders.
  const Skeleton.rows({super.key, this.count = 6, this.padding = const EdgeInsets.all(16)}) : _height = 96;

  final int count;
  final EdgeInsets padding;
  final double _height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: Loop(
          duration: const Duration(milliseconds: 1400),
          builder: (_, t, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-3 + 4 * t, -0.3),
              end: Alignment(-1 + 4 * t, 0.3),
              colors: [AppColors.border, AppColors.primaryLight, AppColors.border],
            ).createShader(r),
            child: child,
          ),
          child: ListView.separated(
            padding: padding,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: count,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, _) => Container(height: _height, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(20))),
          ),
        ),
      );
}
