import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/models.dart';
import '../../core/native.dart';
import '../../core/state.dart';
import '../../widgets/app_actions.dart';
import '../../widgets/common.dart';
import '../../widgets/extras.dart';
import '../../widgets/search_view.dart';
import '../../widgets/wallpaper.dart';
import '../focus_screen.dart';
import '../mode_picker.dart';
import '../routes.dart';

enum _Panel { none, start, quick, calendar }

/// WINDOWS MODE — desktop icons, taskbar, Start menu, quick settings.
class WindowsHome extends StatefulWidget {
  const WindowsHome({super.key});

  @override
  State<WindowsHome> createState() => _WindowsHomeState();
}

class _WindowsHomeState extends State<WindowsHome> {
  static const double barH = 52;
  _Panel _panel = _Panel.none;

  @override
  void initState() {
    super.initState();
    launcher.homeTick.addListener(_close);
  }

  @override
  void dispose() {
    launcher.homeTick.removeListener(_close);
    super.dispose();
  }

  void _close() {
    if (mounted && _panel != _Panel.none) setState(() => _panel = _Panel.none);
  }

  void _toggle(_Panel p) => setState(() => _panel = _panel == p ? _Panel.none : p);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final bottomInset = mq.padding.bottom;
    final dark = launcher.s.dark;
    final fg = dark ? Colors.white : Colors.black87;
    // Keep panels above the taskbar, and above the keyboard while typing.
    final panelBottom =
        math.max(barH + bottomInset + 8, mq.viewInsets.bottom + 8).toDouble();

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: LauncherBuilder(builder: (context) {
        return Stack(
          fit: StackFit.expand,
          children: [
            const Wallpaper(mode: LauncherMode.windows),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _close,
                onLongPress: () => showHomeMenu(context),
                onDoubleTap:
                    launcher.s.doubleTapLock ? () => lockPhone(context) : null,
              ),
            ),
            // Desktop
            Positioned(
              left: 0,
              right: 0,
              top: mq.padding.top,
              bottom: barH + bottomInset,
              child: GestureDetector(
                onLongPress: () => showHomeMenu(context),
                child: _Desktop(onAnyTap: _close),
              ),
            ),
            // Click-away layer when a panel is open
            if (_panel != _Panel.none)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _close,
                  child: Container(color: fade(Colors.black, 0.12)),
                ),
              ),
            if (_panel == _Panel.start)
              Positioned(
                left: 8,
                right: 8,
                bottom: panelBottom,
                child: Center(
                  child: _StartMenu(
                    onClose: _close,
                    maxHeight: mq.size.height - panelBottom - mq.padding.top - 16,
                  ),
                ),
              ),
            if (_panel == _Panel.quick)
              Positioned(
                right: 8,
                bottom: panelBottom,
                child: _QuickSettings(onClose: _close),
              ),
            if (_panel == _Panel.calendar)
              Positioned(
                right: 8,
                bottom: panelBottom,
                child: const _CalendarPanel(),
              ),
            // Taskbar
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Glass(
                radius: 0,
                blur: 24,
                border: Border(top: BorderSide(color: fade(fg, 0.08))),
                padding: EdgeInsets.only(bottom: bottomInset),
                child: SizedBox(
                  height: barH,
                  child: _Taskbar(
                    fg: fg,
                    startOpen: _panel == _Panel.start,
                    onStart: () => _toggle(_Panel.start),
                    onTray: () => _toggle(_Panel.quick),
                    onClock: () => _toggle(_Panel.calendar),
                    onAppLaunched: _close,
                  ),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

// ======================= Desktop =======================

class _DeskItem {
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final VoidCallback? onLong;
  _DeskItem(this.label, this.icon, this.onTap, [this.onLong]);
}

class _Desktop extends StatelessWidget {
  final VoidCallback onAnyTap;
  const _Desktop({required this.onAnyTap});

  Widget _sysIcon(IconData i, Color c) => Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: fade(c, 0.9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(i, color: Colors.white, size: 28),
      );

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final items = <_DeskItem>[
      _DeskItem(t('myDevice'), _sysIcon(Icons.phone_android, const Color(0xFF3B82F6)),
          () => showDeviceInfo(context)),
      _DeskItem(t('nmtSettings'), _sysIcon(Icons.settings, const Color(0xFF64748B)),
          () => openNmtSettings(context)),
      _DeskItem(t('notes'), _sysIcon(Icons.sticky_note_2, const Color(0xFFF59E0B)),
          () => showNotesSheet(context)),
      for (final a in launcher.appsFor(s.desktop))
        _DeskItem(a.name, AppIcon(a, size: 46), () => openApp(context, a),
            () => showAppMenu(context, a)),
    ];
    final wide = MediaQuery.of(context).size.width > 520;

    return Stack(children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(builder: (context, box) {
          const cellH = 96.0;
          final rows = (box.maxHeight / cellH).floor().clamp(1, 20).toInt();
          return GridView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: rows,
              mainAxisExtent: 86,
            ),
            itemBuilder: (context, i) {
              final it = items[i];
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  onAnyTap();
                  it.onTap();
                },
                onLongPress: it.onLong,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      it.icon,
                      const SizedBox(height: 6),
                      Text(
                        it.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          shadows: [Shadow(blurRadius: 3, color: Colors.black)],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }),
      ),
      if (s.stickyNote)
        Positioned(
          top: 12,
          right: 12,
          width: wide ? 220 : 170,
          child: const _StickyNote(),
        ),
      if (launcher.focusActive)
        const Positioned(
          left: 110,
          right: 12,
          bottom: 12,
          child: FocusBanner(),
        ),
    ]);
  }
}

class _StickyNote extends StatelessWidget {
  const _StickyNote();

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final open = s.todos.where((e) => !e.done).take(5).toList();
    return GestureDetector(
      onTap: () => showNotesSheet(context),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF59D),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(blurRadius: 10, color: Colors.black38, offset: Offset(0, 4))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              const Icon(Icons.push_pin, size: 14, color: Colors.black54),
              const SizedBox(width: 6),
              Text(t('stickyNotes'),
                  style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            if (open.isEmpty && s.note.trim().isEmpty)
              Text(t('tapToAddTask'),
                  style: const TextStyle(color: Colors.black54, fontSize: 12)),
            for (final item in open)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text('☐ ${item.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black87, fontSize: 12)),
              ),
            if (s.note.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(s.note.trim(),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black87, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}

// ======================= Taskbar =======================

class _Taskbar extends StatelessWidget {
  final Color fg;
  final bool startOpen;
  final VoidCallback onStart;
  final VoidCallback onTray;
  final VoidCallback onClock;
  final VoidCallback onAppLaunched;

  const _Taskbar({
    required this.fg,
    required this.startOpen,
    required this.onStart,
    required this.onTray,
    required this.onClock,
    required this.onAppLaunched,
  });

  @override
  Widget build(BuildContext context) {
    final pinned = launcher.appsFor(launcher.s.taskbar);
    return LayoutBuilder(builder: (context, box) {
      const trayW = 132.0;
      const btn = 46.0;
      final room = box.maxWidth - trayW - btn * 2 - 16;
      final maxApps = (room / btn).floor().clamp(0, 8).toInt();
      return Row(children: [
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _BarButton(
                active: startOpen,
                onTap: onStart,
                child: const NmtLogo(size: 26),
              ),
              _BarButton(
                onTap: onStart,
                child: Icon(Icons.search_rounded, color: fg, size: 24),
              ),
              for (final a in pinned.take(maxApps))
                _BarButton(
                  onTap: () async {
                    onAppLaunched();
                    await openApp(context, a);
                  },
                  onLong: () => showAppMenu(context, a),
                  child: AppIcon(a, size: 28),
                ),
            ],
          ),
        ),
        SizedBox(
          width: trayW,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onTray,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Row(children: [
                    Icon(Icons.wifi, size: 16, color: fg),
                    const SizedBox(width: 6),
                    BatteryIndicator(fg: fg, showPercent: false),
                  ]),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: onClock,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Clock(builder: (context, now) {
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(hhmm(now), style: TextStyle(color: fg, fontSize: 12)),
                        Text('${now.day}/${now.month}/${now.year}',
                            style: TextStyle(color: fg, fontSize: 11)),
                      ],
                    );
                  }),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: Native.expandNotifications,
                icon: Icon(Icons.notifications_none_rounded, size: 18, color: fg),
              ),
            ],
          ),
        ),
      ]);
    });
  }
}

class _BarButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLong;
  final bool active;
  const _BarButton(
      {required this.child, required this.onTap, this.onLong, this.active = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: active ? fade(Colors.white, 0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          onLongPress: onLong,
          child: SizedBox(width: 42, height: 42, child: Center(child: child)),
        ),
      ),
    );
  }
}

// ======================= Start menu =======================

class _StartMenu extends StatefulWidget {
  final VoidCallback onClose;
  final double maxHeight;
  const _StartMenu({required this.onClose, required this.maxHeight});

  @override
  State<_StartMenu> createState() => _StartMenuState();
}

class _StartMenuState extends State<_StartMenu> {
  final _q = TextEditingController();
  bool _all = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final dark = s.dark;
    final fg = dark ? Colors.white : Colors.black87;
    final height = widget.maxHeight.clamp(220.0, 640.0).toDouble();
    final query = _q.text.trim();

    Widget body;
    if (query.isNotEmpty) {
      body = UniversalSearchView(query: query, fg: fg, onDone: widget.onClose);
    } else if (_all) {
      body = _AllAppsList(fg: fg, onLaunched: widget.onClose);
    } else {
      final pinned = launcher.appsFor(s.desktop);
      final rec = launcher.suggestions(n: 4);
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          Row(children: [
            Text(t('pinned'),
                style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => _all = true),
              child: Text('${t('allApps')}  ›'),
            ),
          ]),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.95,
            children: [
              for (final a in pinned.take(12))
                AppTile(a,
                    iconSize: 38,
                    labelColor: fg,
                    fontSize: 11,
                    afterLaunch: widget.onClose),
            ],
          ),
          if (pinned.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(t('pinHint'),
                  style: TextStyle(color: fade(fg, 0.6), fontSize: 12)),
            ),
          const SizedBox(height: 8),
          Text(t('quickActions'),
              style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _Pill(Icons.hourglass_bottom, t('screenTime'), () {
              widget.onClose();
              openScreenTime(context);
            }),
            _Pill(Icons.center_focus_strong, t('focusMode'), () {
              widget.onClose();
              openFocus(context);
            }),
            _Pill(Icons.visibility_off_outlined, t('hiddenApps'), () {
              widget.onClose();
              openVault(context);
            }),
            _Pill(Icons.memory, t('myDevice'), () {
              widget.onClose();
              showDeviceInfo(context);
            }),
            _Pill(Icons.computer, t('connectTitle'), () {
              widget.onClose();
              openConnect(context);
            }),
          ]),
          if (rec.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(t('recommended'),
                style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
            for (final a in rec)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: AppIcon(a, size: 32),
                title: Text(a.name, style: TextStyle(color: fg)),
                subtitle: Text(t('frequentlyUsed'),
                    style: TextStyle(color: fade(fg, 0.6), fontSize: 11)),
                onTap: () async {
                  widget.onClose();
                  await openApp(context, a);
                },
              ),
          ],
        ],
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 560, maxHeight: height),
      child: Glass(
        radius: 14,
        blur: 30,
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  controller: _q,
                  style: TextStyle(color: fg),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) Native.webSearch(v.trim());
                  },
                  decoration: InputDecoration(
                    hintText: t('typeToSearch'),
                    hintStyle: TextStyle(color: fade(fg, 0.5)),
                    prefixIcon: Icon(Icons.search, color: fade(fg, 0.7)),
                    filled: true,
                    fillColor: fade(fg, 0.07),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              if (_all && query.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(children: [
                    TextButton.icon(
                      onPressed: () => setState(() => _all = false),
                      icon: const Icon(Icons.chevron_left),
                      label: Text(t('back')),
                    ),
                    const Spacer(),
                    Text(t('allApps'),
                        style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
                    const SizedBox(width: 12),
                  ]),
                ),
              Expanded(child: body),
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: fade(fg, 0.04),
                  border: Border(top: BorderSide(color: fade(fg, 0.08))),
                ),
                child: Row(children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: accent,
                    child: Text(
                      s.userName.isEmpty ? 'N' : s.userName[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.userName.isEmpty ? 'NMT User' : s.userName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fg)),
                  ),
                  IconButton(
                    tooltip: t('switchMode'),
                    onPressed: () {
                      widget.onClose();
                      showModeSwitcher(context);
                    },
                    icon: Icon(Icons.swap_horiz_rounded, color: fg),
                  ),
                  IconButton(
                    tooltip: t('nmtSettings'),
                    onPressed: () {
                      widget.onClose();
                      openNmtSettings(context);
                    },
                    icon: Icon(Icons.settings_outlined, color: fg),
                  ),
                  IconButton(
                    tooltip: t('lock'),
                    onPressed: () {
                      widget.onClose();
                      lockPhone(context);
                    },
                    icon: Icon(Icons.power_settings_new, color: fg),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Pill(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      onPressed: onTap,
    );
  }
}

class _AllAppsList extends StatelessWidget {
  final Color fg;
  final VoidCallback onLaunched;
  const _AllAppsList({required this.fg, required this.onLaunched});

  @override
  Widget build(BuildContext context) {
    final apps = launcher.visibleApps;
    return ListView.builder(
      itemCount: apps.length,
      itemBuilder: (context, i) {
        final a = apps[i];
        final letter = a.name.isEmpty ? '#' : a.name[0].toUpperCase();
        final prev = i == 0 || apps[i - 1].name.isEmpty
            ? ''
            : apps[i - 1].name[0].toUpperCase();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (letter != prev)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 0, 2),
                child: Text(letter,
                    style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
              ),
            ListTile(
              dense: true,
              leading: AppIcon(a, size: 30),
              title: Text(a.name, style: TextStyle(color: fg)),
              onTap: () async {
                onLaunched();
                await openApp(context, a);
              },
              onLongPress: () => showAppMenu(context, a),
            ),
          ],
        );
      },
    );
  }
}

// ======================= Quick settings & calendar =======================

class _QuickSettings extends StatelessWidget {
  final VoidCallback onClose;
  const _QuickSettings({required this.onClose});

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final fg = s.dark ? Colors.white : Colors.black87;
    Widget tile(IconData i, String label, VoidCallback onTap, {bool active = false}) {
      return Material(
        color: active ? accent : fade(fg, 0.08),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(i, color: active ? Colors.white : fg, size: 22),
              const SizedBox(height: 6),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: active ? Colors.white : fg, fontSize: 11)),
            ]),
          ),
        ),
      );
    }

    void sys(String action) {
      onClose();
      Native.openSettings(action);
    }

    return SizedBox(
      width: 330,
      child: Glass(
        radius: 14,
        blur: 30,
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.35,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                tile(Icons.wifi, t('sWifi'), () => sys('android.settings.WIFI_SETTINGS')),
                tile(Icons.bluetooth, t('sBluetooth'),
                    () => sys('android.settings.BLUETOOTH_SETTINGS')),
                tile(Icons.airplanemode_active, t('sAirplane'),
                    () => sys('android.settings.AIRPLANE_MODE_SETTINGS')),
                tile(Icons.location_on_outlined, t('sLocation'),
                    () => sys('android.settings.LOCATION_SOURCE_SETTINGS')),
                tile(Icons.brightness_6, t('sDisplay'),
                    () => sys('android.settings.DISPLAY_SETTINGS')),
                tile(Icons.volume_up, t('sSound'),
                    () => sys('android.settings.SOUND_SETTINGS')),
                tile(s.dark ? Icons.dark_mode : Icons.light_mode, t('darkMode'),
                    () => launcher.update((p) => p.dark = !p.dark),
                    active: s.dark),
                tile(Icons.center_focus_strong, t('focusMode'), () {
                  onClose();
                  openFocus(context);
                }, active: launcher.focusActive),
                tile(Icons.lock_outline, t('lock'), () {
                  onClose();
                  lockPhone(context);
                }),
              ],
            ),
            const SizedBox(height: 12),
            Row(children: [
              BatteryIndicator(fg: fg, size: 18),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  onClose();
                  Native.expandNotifications();
                },
                icon: const Icon(Icons.notifications_none, size: 18),
                label: Text(t('notifications')),
              ),
              IconButton(
                onPressed: () => sys('android.settings.SETTINGS'),
                icon: Icon(Icons.settings_outlined, color: fg, size: 20),
              ),
            ]),
            if (s.ussd.isNotEmpty) ...[
              const SizedBox(height: 6),
              const UssdChips(compact: true),
            ],
          ],
        ),
      ),
    );
  }
}

class _CalendarPanel extends StatelessWidget {
  const _CalendarPanel();

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final fg = s.dark ? Colors.white : Colors.black87;
    final now = DateTime.now();
    return SizedBox(
      width: 330,
      child: Glass(
        radius: 14,
        blur: 30,
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(longDate(now),
                style: TextStyle(
                    color: fg, fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            WeatherChip(fg: fg),
            SizedBox(
              height: 360,
              child: CalendarDatePicker(
                initialDate: now,
                firstDate: DateTime(now.year - 5),
                lastDate: DateTime(now.year + 5),
                onDateChanged: (_) {},
              ),
            ),
          ],
        ),
      ),
    );
  }
}
