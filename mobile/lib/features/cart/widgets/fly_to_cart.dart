import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';

/// The food photo at [photo] shrinks and arcs down to the "View cart" button at the bottom of the screen.
void flyToCart(BuildContext? photo, String? imageUrl) {
  final box = photo?.findRenderObject() as RenderBox?;
  if (photo == null || box == null || !box.attached || MediaQuery.disableAnimationsOf(photo)) return;
  final overlay = Overlay.of(photo, rootOverlay: true);
  final screen = MediaQuery.sizeOf(photo);
  final start = box.localToGlobal(Offset.zero) & box.size;
  final end = Rect.fromCenter(
    center: Offset(46, screen.height - MediaQuery.viewPaddingOf(photo).bottom - 39), // the bag icon on the button
    width: 22,
    height: 22,
  );

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        onEnd: () => entry.remove(),
        builder: (_, t, child) {
          final down = Curves.easeInCubic.transform(t); // falls faster and faster
          final rect = Rect.lerp(start, end, Curves.easeInOut.transform(t))!;
          final center = Offset(rect.center.dx, lerpDouble(start.center.dy, end.center.dy, down)! - 50 * math.sin(math.pi * t));
          return Stack(children: [
            Positioned.fromRect(
              rect: Rect.fromCenter(center: center, width: rect.width, height: rect.height),
              child: Opacity(opacity: t < 0.95 ? 1 : (1 - t) / 0.05, child: child),
            ),
          ]);
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.gold, width: 2)),
          child: AppNetworkImage(imageUrl, width: double.infinity, height: double.infinity),
        ),
      ),
    ),
  );
  overlay.insert(entry);
}
