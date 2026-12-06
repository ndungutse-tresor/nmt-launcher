import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/state.dart';
import 'app_actions.dart';

/// Color with opacity (safe on every Flutter version).
Color fade(Color c, double opacity) =>
    c.withAlpha((opacity.clamp(0.0, 1.0) * 255).round());

Color get accent => accentColors[launcher.s.accent];

String? fontFamilyFor(String font) {
  switch (font) {
    case 'serif':
      return 'serif';
    case 'mono':
      return 'monospace';
    default:
      return null;
  }
}

/// App icon from the PNG bytes Android gave us, or a letter if missing.
class AppIcon extends StatelessWidget {
  final AppInfo app;
  final double size;
  final bool badges;

  const AppIcon(this.app, {super.key, this.size = 48, this.badges = true});

  @override
  Widget build(BuildContext context) {
    final bytes = app.icon;
    Widget img = bytes != null
        ? Image.memory(bytes,
            width: size,
            height: size,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium)
        : Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(size * 0.28),
            ),
            child: Text(
              app.name.isEmpty ? '?' : app.name[0].toUpperCase(),
              style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.45,
                  fontWeight: FontWeight.w700),
            ),
          );
    if (!badges || !launcher.isLocked(app)) return img;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        img,
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
                color: Colors.black87, shape: BoxShape.circle),
            child: Icon(Icons.lock, size: size * 0.26, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

/// Icon + label that opens the app on tap and shows the menu on long-press.
class AppTile extends StatelessWidget {
  final AppInfo app;
  final double iconSize;
  final Color labelColor;
  final bool showLabel;
  final int maxLines;
  final VoidCallback? afterLaunch;
  final double fontSize;

  const AppTile(
    this.app, {
    super.key,
    this.iconSize = 52,
    this.labelColor = Colors.white,
    this.showLabel = true,
    this.maxLines = 1,
    this.afterLaunch,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final ok = await openApp(context, app);
        if (ok) afterLaunch?.call();
      },
      onLongPress: () => showAppMenu(context, app),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(app, size: iconSize),
            if (showLabel) ...[
              const SizedBox(height: 6),
              Text(
                app.name,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: labelColor,
                  fontSize: fontSize,
                  shadows: labelColor == Colors.white
                      ? const [Shadow(blurRadius: 4, color: Colors.black54)]
                      : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Frosted-glass panel used by the taskbar, dock, start menu, etc.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color? color;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final BoxBorder? border;

  const Glass({
    super.key,
    required this.child,
    this.radius = 20,
    this.color,
    this.blur = 18,
    this.padding,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ??
                (dark
                    ? fade(const Color(0xFF1C1C22), 0.72)
                    : fade(Colors.white, 0.75)),
            // Rounded corners only with an even border (Flutter rule).
            borderRadius: radius > 0 ? BorderRadius.circular(radius) : null,
            border: border ??
                Border.all(
                    color: dark
                        ? fade(Colors.white, 0.08)
                        : fade(Colors.black, 0.06)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Rebuilds every second with the current time.
class Clock extends StatefulWidget {
  final Widget Function(BuildContext context, DateTime now) builder;
  const Clock({super.key, required this.builder});

  @override
  State<Clock> createState() => _ClockState();
}

class _ClockState extends State<Clock> {
  late DateTime _now;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final n = DateTime.now();
      if (n.minute != _now.minute || n.second != _now.second) {
        setState(() => _now = n);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

String two(int n) => n.toString().padLeft(2, '0');

String hhmm(DateTime d) => '${two(d.hour)}:${two(d.minute)}';

String formatDuration(int ms) {
  final mins = (ms / 60000).round();
  if (mins < 1) return '<1m';
  final h = mins ~/ 60;
  final m = mins % 60;
  if (h == 0) return '${m}m';
  return '${h}h ${m}m';
}

/// Rebuild helper for the global launcher state.
class LauncherBuilder extends StatelessWidget {
  final Widget Function(BuildContext context) builder;
  const LauncherBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: launcher,
      builder: (context, _) => builder(context),
    );
  }
}

void toast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    duration: const Duration(seconds: 2),
  ));
}
