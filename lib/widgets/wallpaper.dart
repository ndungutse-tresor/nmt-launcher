import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/state.dart';
import 'common.dart';

/// Background for each mode.
/// - theme  : NMT's own artwork for the current mode
/// - system : transparent, so the phone's real wallpaper shows through
/// - image  : a photo the user picked
class Wallpaper extends StatelessWidget {
  final LauncherMode mode;
  const Wallpaper({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    if (s.wallpaper == 'system') {
      return Container(color: fade(Colors.black, 0.15));
    }
    if (s.wallpaper == 'image' && s.wallpaperPath != null) {
      final f = File(s.wallpaperPath!);
      if (f.existsSync()) {
        return Stack(fit: StackFit.expand, children: [
          Image.file(f, fit: BoxFit.cover, gaplessPlayback: true),
          Container(color: fade(Colors.black, 0.18)),
        ]);
      }
    }
    return CustomPaint(
      painter: _ThemePainter(mode, accentColors[s.accent], s.dark),
      child: const SizedBox.expand(),
    );
  }
}

class _ThemePainter extends CustomPainter {
  final LauncherMode mode;
  final Color accent;
  final bool dark;
  _ThemePainter(this.mode, this.accent, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    switch (mode) {
      case LauncherMode.phone:
        _phone(canvas, rect);
        break;
      case LauncherMode.windows:
        _windows(canvas, rect);
        break;
      case LauncherMode.linux:
        _linux(canvas, rect);
        break;
    }
  }

  void _blob(Canvas c, Offset center, double r, Color color) {
    final p = Paint()
      ..shader = RadialGradient(colors: [color, fade(color, 0)])
          .createShader(Rect.fromCircle(center: center, radius: r));
    c.drawCircle(center, r, p);
  }

  void _phone(Canvas c, Rect r) {
    final base = dark ? const Color(0xFF0B0D17) : const Color(0xFFEFF3FF);
    c.drawRect(r, Paint()..color = base);
    _blob(c, Offset(r.width * 0.15, r.height * 0.2), r.width * 0.9,
        fade(accent, dark ? 0.55 : 0.35));
    _blob(c, Offset(r.width * 0.95, r.height * 0.75), r.width * 0.8,
        fade(const Color(0xFF00C2FF), dark ? 0.35 : 0.25));
    _blob(c, Offset(r.width * 0.4, r.height * 1.05), r.width * 0.7,
        fade(const Color(0xFFFF4D8D), dark ? 0.25 : 0.18));
  }

  void _windows(Canvas c, Rect r) {
    final bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const [Color(0xFF07152E), Color(0xFF0B2A5B), Color(0xFF06101F)]
            : const [Color(0xFFDDE9FF), Color(0xFFAFCBFF), Color(0xFFE9F1FF)],
      ).createShader(r);
    c.drawRect(r, bg);
    // Soft flowing "petals" made from rotated ellipses.
    final center = Offset(r.width * 0.55, r.height * 0.52);
    final size = math.min(r.width, r.height);
    for (var i = 0; i < 6; i++) {
      c.save();
      c.translate(center.dx, center.dy);
      c.rotate(i * math.pi / 6 + 0.3);
      final petal = Rect.fromCenter(
          center: Offset(size * 0.12, 0), width: size * 0.75, height: size * 0.22);
      final p = Paint()
        ..shader = LinearGradient(colors: [
          fade(accent, dark ? 0.55 : 0.45),
          fade(const Color(0xFF7FB8FF), dark ? 0.15 : 0.25),
        ]).createShader(petal);
      c.drawOval(petal, p);
      c.restore();
    }
    _blob(c, center, size * 0.35, fade(Colors.white, dark ? 0.12 : 0.3));
  }

  void _linux(Canvas c, Rect r) {
    final bg = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark
            ? const [Color(0xFF0D1117), Color(0xFF161B2E), Color(0xFF1B0F2A)]
            : const [Color(0xFFF4F1F8), Color(0xFFE4DDF0), Color(0xFFD8CCEB)],
      ).createShader(r);
    c.drawRect(r, bg);
    // Subtle grid like a terminal / blueprint.
    final grid = Paint()
      ..color = fade(dark ? Colors.white : Colors.black, 0.035)
      ..strokeWidth = 1;
    for (double x = 0; x < r.width; x += 32) {
      c.drawLine(Offset(x, 0), Offset(x, r.height), grid);
    }
    for (double y = 0; y < r.height; y += 32) {
      c.drawLine(Offset(0, y), Offset(r.width, y), grid);
    }
    _blob(c, Offset(r.width * 0.85, r.height * 0.15), r.width * 0.7,
        fade(accent, dark ? 0.35 : 0.25));
    _blob(c, Offset(r.width * 0.1, r.height * 0.9), r.width * 0.6,
        fade(const Color(0xFF8B5CF6), dark ? 0.3 : 0.2));
    // Faint "NMT" watermark.
    final tp = TextPainter(
      text: TextSpan(
        text: 'NMT',
        style: TextStyle(
          fontSize: math.min(r.width, r.height) * 0.28,
          fontWeight: FontWeight.w900,
          fontFamily: 'monospace',
          color: fade(dark ? Colors.white : Colors.black, 0.04),
          letterSpacing: 8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, Offset((r.width - tp.width) / 2, (r.height - tp.height) / 2));
  }

  @override
  bool shouldRepaint(covariant _ThemePainter old) =>
      old.mode != mode || old.accent != accent || old.dark != dark;
}
