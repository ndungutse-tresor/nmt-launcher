import 'dart:ui' as ui;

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
import '../routes.dart';
import 'terminal.dart';

enum _Menu { none, calendar, system }

/// LINUX MODE — top bar, left dock, Activities overview and a real terminal.
class LinuxHome extends StatefulWidget {
  const LinuxHome({super.key});

  @override
  State<LinuxHome> createState() => _LinuxHomeState();
}

class _LinuxHomeState extends State<LinuxHome> {
  bool _overview = false;
  bool _terminal = true;
  _Menu _menu = _Menu.none;

  @override
  void initState() {
    super.initState();
    launcher.homeTick.addListener(_closeAll);
  }

  @override
  void dispose() {
    launcher.homeTick.removeListener(_closeAll);
    super.dispose();
  }

  void _closeAll() {
    if (!mounted) return;
    setState(() {
      _overview = false;
      _menu = _Menu.none;
    });
  }

  void _toggleMenu(_Menu m) =>
      setState(() => _menu = _menu == m ? _Menu.none : m);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    const barH = 30.0;
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: LauncherBuilder(builder: (context) {
        final s = launcher.s;
        return Stack(
          fit: StackFit.expand,
          children: [
            const Wallpaper(mode: LauncherMode.linux),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closeAll,
                onLongPress: () => showHomeMenu(context),
                onDoubleTap: s.doubleTapLock ? () => lockPhone(context) : null,
              ),
            ),
            Column(
              children: [
                _TopBar(
                  height: barH + top,
                  topPadding: top,
                  overview: _overview,
                  onActivities: () => setState(() {
                    _overview = !_overview;
                    _menu = _Menu.none;
                  }),
                  onClock: () => _toggleMenu(_Menu.calendar),
                  onSystem: () => _toggleMenu(_Menu.system),
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Dock(
                        terminalOpen: _terminal,
                        onTerminal: () => setState(() {
                          _terminal = !_terminal;
                          _overview = false;
                        }),
                        onApps: () => setState(() {
                          _overview = !_overview;
                          _menu = _Menu.none;
                        }),
                        onLaunched: _closeAll,
                      ),
                      Expanded(
                        child: Stack(children: [
                          if (_terminal)
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
                                child: _Window(
                                  title: '${s.userName.isEmpty ? 'user' : s.userName.toLowerCase().replaceAll(' ', '')}@nmt: ~',
                                  onClose: () => setState(() => _terminal = false),
                                  child: LinuxTerminal(
                                      onClose: () => setState(() => _terminal = false)),
                                ),
                              ),
                            )
                          else
                            const _DesktopHint(),
                          if (launcher.focusActive)
                            const Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: FocusBanner(),
                            ),
                          if (_overview)
                            Positioned.fill(
                              child: _Overview(onClose: _closeAll),
                            ),
                        ]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_menu == _Menu.calendar)
              Positioned(
                top: top + barH + 6,
                left: 0,
                right: 0,
                child: const Center(child: _CalendarMenu()),
              ),
            if (_menu == _Menu.system)
              Positioned(
                top: top + barH + 6,
                right: 6,
                child: _SystemMenu(onClose: _closeAll),
              ),
          ],
        );
      }),
    );
  }
}

// ======================= Top bar =======================

class _TopBar extends StatelessWidget {
  final double height;
  final double topPadding;
  final bool overview;
  final VoidCallback onActivities;
  final VoidCallback onClock;
  final VoidCallback onSystem;

  const _TopBar({
    required this.height,
    required this.topPadding,
    required this.overview,
    required this.onActivities,
    required this.onClock,
    required this.onSystem,
  });

  @override
  Widget build(BuildContext context) {
    const fg = Colors.white;
    return Container(
      height: height,
      padding: EdgeInsets.only(top: topPadding, left: 6, right: 6),
      color: const Color(0xF2000000),
      child: Row(children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onActivities,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: overview ? fade(Colors.white, 0.2) : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(t('activities'),
                style: const TextStyle(
                    color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ),
        Expanded(
          child: Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onClock,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                child: Clock(builder: (context, now) {
                  return Text('${shortDate(now)}  ${hhmm(now)}',
                      style: const TextStyle(
                          color: fg, fontSize: 13, fontWeight: FontWeight.w600));
                }),
              ),
            ),
          ),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onSystem,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Row(children: [
              Icon(Icons.wifi, size: 15, color: fg),
              SizedBox(width: 6),
              BatteryIndicator(fg: fg, size: 15),
              SizedBox(width: 6),
              Icon(Icons.power_settings_new, size: 15, color: fg),
            ]),
          ),
        ),
      ]),
    );
  }
}

// ======================= Dock =======================

class _Dock extends StatelessWidget {
  final bool terminalOpen;
  final VoidCallback onTerminal;
  final VoidCallback onApps;
  final VoidCallback onLaunched;

  const _Dock({
    required this.terminalOpen,
    required this.onTerminal,
    required this.onApps,
    required this.onLaunched,
  });

  @override
  Widget build(BuildContext context) {
    final dock = launcher.appsFor(launcher.s.dock).take(8).toList();
    Widget slot(Widget icon, VoidCallback onTap,
        {VoidCallback? onLong, bool running = false, String? tip}) {
      return Semantics(
        label: tip,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          onLongPress: onLong,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 3,
                  height: running ? 14 : 0,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE95420),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 4),
                icon,
                const SizedBox(width: 7),
              ],
            ),
          ),
        ),
      );
    }

    Widget box(IconData i, Color c) => Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(i, color: Colors.white, size: 22),
        );

    return Container(
      width: 58,
      decoration: BoxDecoration(
        color: fade(Colors.black, 0.55),
        border: Border(right: BorderSide(color: fade(Colors.white, 0.06))),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 6),
              children: [
                slot(box(Icons.terminal, const Color(0xFF2D2D2D)), onTerminal,
                    running: terminalOpen, tip: t('terminal')),
                slot(box(Icons.sticky_note_2, const Color(0xFFF59E0B)),
                    () => showNotesSheet(context),
                    tip: t('notes')),
                for (final a in dock)
                  slot(AppIcon(a, size: 38), () async {
                    onLaunched();
                    await openApp(context, a);
                  }, onLong: () => showAppMenu(context, a), tip: a.name),
                slot(box(Icons.settings, const Color(0xFF475569)),
                    () => openNmtSettings(context),
                    tip: t('nmtSettings')),
              ],
            ),
          ),
          slot(
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: fade(Colors.white, 0.1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(Icons.apps, color: Colors.white, size: 24),
            ),
            onApps,
            tip: t('showApps'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ======================= Window frame =======================

class _Window extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback onClose;
  const _Window({required this.title, required this.child, required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(blurRadius: 18, color: Colors.black54)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Column(children: [
          Container(
            height: 34,
            color: const Color(0xFF2B2B30),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              const Icon(Icons.terminal, size: 16, color: Colors.white70),
              Expanded(
                child: Text(title,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ),
              _WinBtn(Icons.remove, onClose),
              const SizedBox(width: 6),
              _WinBtn(Icons.close, onClose, red: true),
            ]),
          ),
          Expanded(child: child),
        ]),
      ),
    );
  }
}

class _WinBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool red;
  const _WinBtn(this.icon, this.onTap, {this.red = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: red ? const Color(0xFFE95420) : const Color(0xFF45454D),
        ),
        child: Icon(icon, size: 13, color: Colors.white),
      ),
    );
  }
}

class _DesktopHint extends StatelessWidget {
  const _DesktopHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(t('linuxHint'),
            textAlign: TextAlign.center,
            style: TextStyle(color: fade(Colors.white, 0.6), height: 1.5)),
      ),
    );
  }
}

// ======================= Activities overview =======================

class _Overview extends StatefulWidget {
  final VoidCallback onClose;
  const _Overview({required this.onClose});

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const fg = Colors.white;
    final apps = launcher.visibleApps;
    final query = _q.text.trim();
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          color: fade(Colors.black, 0.6),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _q,
                style: const TextStyle(color: fg),
                onChanged: (_) => setState(() {}),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) Native.webSearch(v.trim());
                },
                decoration: InputDecoration(
                  hintText: t('typeToSearch'),
                  hintStyle: TextStyle(color: fade(fg, 0.55)),
                  prefixIcon: Icon(Icons.search, color: fade(fg, 0.7)),
                  filled: true,
                  fillColor: fade(Colors.white, 0.1),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: query.isNotEmpty
                  ? UniversalSearchView(
                      query: query, fg: fg, onDone: widget.onClose)
                  : GridView.builder(
                      padding: const EdgeInsets.all(10),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 96,
                        mainAxisExtent: 96,
                      ),
                      itemCount: apps.length,
                      itemBuilder: (context, i) => AppTile(
                        apps[i],
                        iconSize: 44,
                        fontSize: 11,
                        afterLaunch: widget.onClose,
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ======================= Drop-down menus =======================

class _CalendarMenu extends StatelessWidget {
  const _CalendarMenu();

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final now = DateTime.now();
    final open = s.todos.where((e) => !e.done).take(4).toList();
    return SizedBox(
      width: 330,
      child: Glass(
        radius: 14,
        color: fade(const Color(0xFF1E1E24), 0.96),
        padding: const EdgeInsets.all(12),
        child: Theme(
          data: ThemeData(
              brightness: Brightness.dark,
              useMaterial3: true,
              colorSchemeSeed: accent,
            ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(longDate(now),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const WeatherChip(),
              SizedBox(
                height: 330,
                child: CalendarDatePicker(
                  initialDate: now,
                  firstDate: DateTime(now.year - 5),
                  lastDate: DateTime(now.year + 5),
                  onDateChanged: (_) {},
                ),
              ),
              if (open.isNotEmpty) ...[
                Text(t('todo'),
                    style: const TextStyle(
                        color: Colors.white70, fontWeight: FontWeight.w600)),
                for (final item in open)
                  Text('•  ${item.text}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SystemMenu extends StatelessWidget {
  final VoidCallback onClose;
  const _SystemMenu({required this.onClose});

  @override
  Widget build(BuildContext context) {
    Widget row(IconData i, String label, VoidCallback onTap) => ListTile(
          dense: true,
          leading: Icon(i, color: Colors.white, size: 20),
          title: Text(label, style: const TextStyle(color: Colors.white)),
          onTap: () {
            onClose();
            onTap();
          },
        );
    return SizedBox(
      width: 280,
      child: Glass(
        radius: 14,
        color: fade(const Color(0xFF1E1E24), 0.96),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(children: [
              BatteryIndicator(size: 18),
              Spacer(),
              WeatherChip(showCity: false),
            ]),
          ),
          const UssdChips(compact: true),
          const SizedBox(height: 6),
          row(Icons.wifi, t('sWifi'),
              () => Native.openSettings('android.settings.WIFI_SETTINGS')),
          row(Icons.bluetooth, t('sBluetooth'),
              () => Native.openSettings('android.settings.BLUETOOTH_SETTINGS')),
          row(Icons.center_focus_strong, t('focusMode'), () => openFocus(context)),
          row(Icons.hourglass_bottom, t('screenTime'),
              () => openScreenTime(context)),
          row(Icons.swap_horiz, t('switchMode'), () => showModeSwitcher(context)),
          row(Icons.settings_outlined, t('nmtSettings'),
              () => openNmtSettings(context)),
          row(Icons.memory, t('myDevice'), () => showDeviceInfo(context)),
          row(Icons.notifications_none, t('notifications'),
              Native.expandNotifications),
          row(Icons.lock_outline, t('lock'), () => lockPhone(context)),
        ]),
      ),
    );
  }
}
