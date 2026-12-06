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

/// PHONE MODE — a modern Android home screen.
class PhoneHome extends StatelessWidget {
  const PhoneHome({super.key});

  void _openDrawer(BuildContext context) {
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => const AppDrawerPage(),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ));
  }

  void _openSearch(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SearchScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: LauncherBuilder(builder: (context) {
        final s = launcher.s;
        final minimal = s.phoneStyle == 'minimal';
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -250) {
              _openDrawer(context);
            } else if (v > 250 && s.swipeDownNotifications) {
              Native.expandNotifications();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Wallpaper(mode: LauncherMode.phone),
              // Empty-space gestures (double-tap to lock, long-press for menu).
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onDoubleTap: s.doubleTapLock ? () => lockPhone(context) : null,
                  onLongPress: () => showHomeMenu(context),
                ),
              ),
              SafeArea(
                child: minimal
                    ? _MinimalHome(
                        onDrawer: () => _openDrawer(context),
                        onSearch: () => _openSearch(context))
                    : _IconHome(
                        onDrawer: () => _openDrawer(context),
                        onSearch: () => _openSearch(context)),
              ),
            ],
          ),
        );
      }),
    );
  }
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return t('goodMorning');
  if (h < 17) return t('goodAfternoon');
  return t('goodEvening');
}

class _IconHome extends StatelessWidget {
  final VoidCallback onDrawer;
  final VoidCallback onSearch;
  const _IconHome({required this.onDrawer, required this.onSearch});

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    const fg = Colors.white;
    final favs = launcher.appsFor(s.favorites);
    final dock = launcher.appsFor(s.dock);
    final sugg = s.suggestions
        ? launcher.suggestions(
            n: s.columns, exclude: {...s.favorites, ...s.dock})
        : <AppInfo>[];
    final name = s.userName.isEmpty ? '' : ', ${s.userName}';

    return Column(
      children: [
        const DefaultLauncherBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
          child: Clock(builder: (context, now) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hhmm(now),
                    style: const TextStyle(
                        color: fg,
                        fontSize: 64,
                        fontWeight: FontWeight.w200,
                        height: 1,
                        shadows: [Shadow(blurRadius: 8, color: Colors.black38)])),
                const SizedBox(height: 6),
                Text(longDate(now),
                    style: const TextStyle(
                        color: fg, fontSize: 16, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Row(children: [
                  Flexible(
                    child: Text('${greeting()}$name',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: fade(fg, 0.8), fontSize: 14)),
                  ),
                  const SizedBox(width: 12),
                  const WeatherChip(showCity: false),
                ]),
              ],
            );
          }),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GestureDetector(
            onTap: onSearch,
            child: Glass(
              radius: 30,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(children: [
                Icon(Icons.search, color: fade(fg, 0.85)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('searchHint'),
                      style: TextStyle(color: fade(fg, 0.7))),
                ),
                Icon(Icons.calculate_outlined, color: fade(fg, 0.5), size: 18),
              ]),
            ),
          ),
        ),
        if (launcher.focusActive)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: FocusBanner(),
          ),
        if (sugg.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Row(children: [
              Icon(Icons.auto_awesome, size: 14, color: fade(fg, 0.7)),
              const SizedBox(width: 6),
              Text(t('suggested'),
                  style: TextStyle(color: fade(fg, 0.7), fontSize: 12)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (final a in sugg)
                Expanded(child: AppTile(a, iconSize: s.iconSize * 0.85)),
              for (var i = sugg.length; i < s.columns; i++)
                const Expanded(child: SizedBox()),
            ]),
          ),
        ],
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: LayoutBuilder(builder: (context, box) {
              final cellH = s.iconSize + 40;
              final rows = (box.maxHeight / cellH).floor().clamp(0, 10).toInt();
              final shown = favs.take(rows * s.columns).toList();
              if (favs.isEmpty) {
                return Center(
                  child: Text(t('emptyHomeHint'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: fade(fg, 0.7))),
                );
              }
              return Align(
                alignment: Alignment.bottomCenter,
                child: GridView.count(
                  crossAxisCount: s.columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: (box.maxWidth / s.columns) / cellH,
                  children: [
                    for (final a in shown) AppTile(a, iconSize: s.iconSize),
                  ],
                ),
              );
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const UssdChips(compact: true),
                _NotesChip(onTap: () => showNotesSheet(context)),
              ],
            ),
          ),
        ),
        GestureDetector(
          onTap: onDrawer,
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Icon(Icons.keyboard_arrow_up_rounded,
                color: fade(fg, 0.8), size: 28),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Glass(
            radius: 28,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: Row(
              children: [
                for (final a in dock)
                  Expanded(
                      child: AppTile(a,
                          iconSize: s.iconSize * 0.95, showLabel: false)),
                if (dock.isEmpty)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(t('emptyDockHint'),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: fade(fg, 0.7), fontSize: 12)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NotesChip extends StatelessWidget {
  final VoidCallback onTap;
  const _NotesChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final open = launcher.s.todos.where((e) => !e.done).length;
    return Material(
      color: fade(Colors.white, 0.18),
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_circle_outline, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(open == 0 ? t('notes') : '${t('todo')} · $open',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

/// Text-only home (like a minimalist launcher) — fewer distractions.
class _MinimalHome extends StatelessWidget {
  final VoidCallback onDrawer;
  final VoidCallback onSearch;
  const _MinimalHome({required this.onDrawer, required this.onSearch});

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    const fg = Colors.white;
    final favs = launcher.appsFor(s.favorites).take(8).toList();
    final dock = launcher.appsFor(s.dock);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DefaultLauncherBanner(),
          Clock(builder: (context, now) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hhmm(now),
                    style: const TextStyle(
                        color: fg, fontSize: 56, fontWeight: FontWeight.w200)),
                Text(longDate(now),
                    style: TextStyle(color: fade(fg, 0.8), fontSize: 15)),
                const SizedBox(height: 6),
                const WeatherChip(),
              ],
            );
          }),
          if (launcher.focusActive)
            const Padding(
                padding: EdgeInsets.only(top: 16), child: FocusBanner()),
          const Spacer(),
          for (final a in favs)
            InkWell(
              onTap: () => openApp(context, a),
              onLongPress: () => showAppMenu(context, a),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(a.name,
                    style: const TextStyle(
                        color: fg, fontSize: 24, fontWeight: FontWeight.w400)),
              ),
            ),
          if (favs.isEmpty)
            Text(t('emptyHomeHint'), style: TextStyle(color: fade(fg, 0.7))),
          const Spacer(),
          Row(children: [
            if (dock.isNotEmpty)
              IconButton(
                onPressed: () => openApp(context, dock.first),
                icon: const Icon(Icons.call_outlined, color: fg),
              ),
            const Spacer(),
            IconButton(
                onPressed: onSearch,
                icon: const Icon(Icons.search, color: fg)),
            IconButton(
                onPressed: onDrawer,
                icon: const Icon(Icons.keyboard_arrow_up_rounded, color: fg)),
            const Spacer(),
            if (dock.length > 1)
              IconButton(
                onPressed: () => openApp(context, dock.last),
                icon: const Icon(Icons.photo_camera_outlined, color: fg),
              ),
          ]),
        ],
      ),
    );
  }
}

// ======================= App drawer (A–Z) =======================

class AppDrawerPage extends StatefulWidget {
  const AppDrawerPage({super.key});

  @override
  State<AppDrawerPage> createState() => _AppDrawerPageState();
}

class _Entry {
  final String? letter;
  final AppInfo? app;
  const _Entry.header(this.letter) : app = null;
  const _Entry.app(this.app) : letter = null;
}

class _AppDrawerPageState extends State<AppDrawerPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  static const _headerH = 34.0;

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  String _letterOf(AppInfo a) {
    if (a.name.isEmpty) return '#';
    final c = a.name[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(c) ? c : '#';
  }

  @override
  Widget build(BuildContext context) {
    final s = launcher.s;
    final minimal = s.phoneStyle == 'minimal';
    final rowH = minimal ? 52.0 : 62.0;
    const fg = Colors.white;
    final q = _search.text.trim().toLowerCase();
    final apps = launcher.visibleApps
        .where((a) => q.isEmpty || a.name.toLowerCase().contains(q))
        .toList();

    final entries = <_Entry>[];
    final offsets = <String, double>{};
    double y = 0;
    String? last;
    for (final a in apps) {
      final l = _letterOf(a);
      if (l != last) {
        offsets[l] = y;
        entries.add(_Entry.header(l));
        y += _headerH;
        last = l;
      }
      entries.add(_Entry.app(a));
      y += rowH;
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          color: fade(Colors.black, 0.55),
          child: SafeArea(
            child: Column(
              children: [
                GestureDetector(
                  onVerticalDragEnd: (d) {
                    if ((d.primaryVelocity ?? 0) > 200) Navigator.pop(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: Row(children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded,
                            color: fg, size: 30),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _search,
                          style: const TextStyle(color: fg),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) async {
                            if (apps.length == 1) {
                              final ok = await openApp(context, apps.first);
                              if (ok && context.mounted) {
                                Navigator.maybePop(context);
                              }
                            } else if (apps.isEmpty && q.isNotEmpty) {
                              Native.webSearch(_search.text.trim());
                            }
                          },
                          decoration: InputDecoration(
                            hintText: '${t('searchApps')} (${apps.length})',
                            hintStyle: TextStyle(color: fade(fg, 0.6)),
                            prefixIcon: Icon(Icons.search, color: fade(fg, 0.7)),
                            filled: true,
                            fillColor: fade(Colors.white, 0.1),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(30),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: t('nmtSettings'),
                        onPressed: () => openNmtSettings(context),
                        icon: const Icon(Icons.tune, color: fg),
                      ),
                    ]),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: entries.isEmpty
                            ? Center(
                                child: TextButton.icon(
                                  onPressed: () =>
                                      Native.webSearch(_search.text.trim()),
                                  icon: const Icon(Icons.travel_explore),
                                  label: Text(
                                      '${t('searchWebFor')} "${_search.text.trim()}"'),
                                ),
                              )
                            : ListView.builder(
                                controller: _scroll,
                                itemCount: entries.length,
                                itemBuilder: (context, i) {
                                  final e = entries[i];
                                  if (e.letter != null) {
                                    return SizedBox(
                                      height: _headerH,
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                            left: 24, top: 10),
                                        child: Text(e.letter!,
                                            style: TextStyle(
                                                color: accent,
                                                fontWeight: FontWeight.w700)),
                                      ),
                                    );
                                  }
                                  final a = e.app!;
                                  return SizedBox(
                                    height: rowH,
                                    child: InkWell(
                                      onTap: () async {
                                        final ok = await openApp(context, a);
                                        if (ok && context.mounted) {
                                          Navigator.maybePop(context);
                                        }
                                      },
                                      onLongPress: () =>
                                          showAppMenu(context, a),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 20),
                                        child: Row(children: [
                                          if (!minimal) ...[
                                            AppIcon(a, size: 42),
                                            const SizedBox(width: 16),
                                          ],
                                          Expanded(
                                            child: Text(a.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    color: fg,
                                                    fontSize:
                                                        minimal ? 20 : 16)),
                                          ),
                                        ]),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      if (q.isEmpty && offsets.length > 3)
                        _AlphaIndex(
                          letters: offsets.keys.toList(),
                          onLetter: (l) {
                            final target = offsets[l] ?? 0;
                            final max = _scroll.position.maxScrollExtent;
                            _scroll.jumpTo(target > max ? max : target);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AlphaIndex extends StatelessWidget {
  final List<String> letters;
  final void Function(String) onLetter;
  const _AlphaIndex({required this.letters, required this.onLetter});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight / letters.length;
      void hit(double dy) {
        final i = (dy / h).floor().clamp(0, letters.length - 1).toInt();
        onLetter(letters[i]);
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => hit(d.localPosition.dy),
        onVerticalDragUpdate: (d) => hit(d.localPosition.dy),
        child: SizedBox(
          width: 28,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final l in letters)
                Text(l,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    });
  }
}
