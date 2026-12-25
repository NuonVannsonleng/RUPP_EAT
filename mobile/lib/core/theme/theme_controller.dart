import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';

/// Light, dark or the same as the device (the default). Remembered on this phone.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  ThemeController() {
    WidgetsBinding.instance.addObserver(this);
    _apply();
  }

  static const _key = 'rupp_eat_theme';
  final _storage = const FlutterSecureStorage();

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  static bool _darkFor(ThemeMode mode) =>
      mode == ThemeMode.dark ||
      (mode == ThemeMode.system && WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark);

  void _apply() => AppColors.use(dark: _darkFor(_mode));

  /// Call before the first frame, so the app never flashes in the wrong mode.
  Future<void> load() async {
    try {
      final saved = await _storage.read(key: _key);
      _mode = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
    } catch (_) {
      // Unreadable storage: follow the device.
    }
    _apply();
  }

  void set(ThemeMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    notifyListeners();
    _storage.write(key: _key, value: mode.name).catchError((_) {});
  }

  @override
  void didChangePlatformBrightness() {
    if (_mode != ThemeMode.system) return;
    _apply();
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Wraps the whole app. On a mode change the new colors spread out in a circle
/// from the button that was pressed.
class ThemeReveal extends StatefulWidget {
  const ThemeReveal({super.key, required this.child});
  final Widget child;

  /// Changes the mode, starting the circle at the middle of [from].
  static void change(BuildContext from, ThemeMode mode) {
    final controller = from.read<ThemeController>();
    final box = from.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(box.size.center(Offset.zero)) : Offset.zero;
    from.findAncestorStateOfType<_ThemeRevealState>()?._freeze(origin, ThemeController._darkFor(mode));
    controller.set(mode);
  }

  @override
  State<ThemeReveal> createState() => _ThemeRevealState();
}

class _ThemeRevealState extends State<ThemeReveal> with SingleTickerProviderStateMixin {
  final _boundary = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
  ui.Image? _old;
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(_drop);
    });
  }

  void _drop() {
    _old?.dispose();
    _old = null;
  }

  /// Keeps a picture of the old colors on top while the circle grows.
  void _freeze(Offset origin, bool dark) {
    if (dark == AppColors.isDark || MediaQuery.disableAnimationsOf(context)) return;
    final boundary = _boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = boundary.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(context));
    setState(() {
      _drop();
      _old = image;
      _origin = origin;
    });
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, textDirection: TextDirection.ltr, children: [
        RepaintBoundary(key: _boundary, child: widget.child),
        if (_old != null)
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _RevealPainter(_old!, _origin, _curve)))),
      ]);
}

class _RevealPainter extends CustomPainter {
  _RevealPainter(this.old, this.origin, this.t) : super(repaint: t);
  final ui.Image old;
  final Offset origin;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    final far = [all.topLeft, all.topRight, all.bottomLeft, all.bottomRight].map((c) => (c - origin).distance).reduce((a, b) => a > b ? a : b);
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(all)
      ..addOval(Rect.fromCircle(center: origin, radius: far * t.value)));
    canvas.drawImageRect(old, Rect.fromLTWH(0, 0, old.width.toDouble(), old.height.toDouble()), all, Paint());
  }

  @override
  bool shouldRepaint(_RevealPainter o) => o.old != old || o.origin != origin;
}

/// Sun or moon button.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.color, this.background});
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    context.watch<ThemeController>();
    final dark = AppColors.isDark;
    return IconButton(
      tooltip: dark ? 'Use light mode' : 'Use dark mode',
      style: IconButton.styleFrom(backgroundColor: background),
      onPressed: () => ThemeReveal.change(context, dark ? ThemeMode.light : ThemeMode.dark),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, a) => RotationTransition(
          turns: Tween(begin: 0.6, end: 1.0).animate(a),
          child: ScaleTransition(scale: a, child: child),
        ),
        child: Icon(dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined, key: ValueKey(dark), color: color ?? AppColors.primary, size: 26),
      ),
    );
  }
}

/// Light / Dark / Same as device, for the profile screen.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<ThemeController>().mode;
    Widget option(ThemeMode value, IconData icon, String label) => Expanded(
          child: Builder(
            builder: (context) => Semantics(
              button: true,
              selected: mode == value,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => ThemeReveal.change(context, value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(
                    color: mode == value ? AppColors.primaryLight : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: mode == value ? AppColors.primary : AppColors.border, width: mode == value ? 1.6 : 1),
                  ),
                  child: Column(children: [
                    Icon(icon, color: mode == value ? AppColors.primary : AppColors.textMuted),
                    const SizedBox(height: 6),
                    Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.text)),
                  ]),
                ),
              ),
            ),
          ),
        );

    return Row(children: [
      option(ThemeMode.light, Icons.light_mode_outlined, 'Light'),
      const SizedBox(width: 8),
      option(ThemeMode.dark, Icons.dark_mode_outlined, 'Dark'),
      const SizedBox(width: 8),
      option(ThemeMode.system, Icons.phone_android_rounded, 'Same as device'),
    ]);
  }
}
