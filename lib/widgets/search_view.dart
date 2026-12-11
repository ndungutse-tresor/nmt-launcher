import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/calc.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import '../screens/routes.dart';
import 'app_actions.dart';
import 'common.dart';
import 'extras.dart';

class SettingShortcut {
  final String key;
  final String action;
  final IconData icon;
  final List<String> words;
  const SettingShortcut(this.key, this.action, this.icon, this.words);
}

const settingShortcuts = <SettingShortcut>[
  SettingShortcut('sWifi', 'android.settings.WIFI_SETTINGS', Icons.wifi,
      ['wifi', 'wi-fi', 'internet', 'network', 'murandasi', 'interineti']),
  SettingShortcut('sBluetooth', 'android.settings.BLUETOOTH_SETTINGS',
      Icons.bluetooth, ['bluetooth', 'bt']),
  SettingShortcut('sDisplay', 'android.settings.DISPLAY_SETTINGS',
      Icons.brightness_6, ['display', 'brightness', 'screen', 'ecran', 'urumuri']),
  SettingShortcut('sSound', 'android.settings.SOUND_SETTINGS', Icons.volume_up,
      ['sound', 'volume', 'ringtone', 'ijwi']),
  SettingShortcut('sBattery', 'android.intent.action.POWER_USAGE_SUMMARY',
      Icons.battery_charging_full, ['battery', 'power', 'bateri']),
  SettingShortcut('sLocation', 'android.settings.LOCATION_SOURCE_SETTINGS',
      Icons.location_on_outlined, ['location', 'gps', 'aho uri']),
  SettingShortcut('sAirplane', 'android.settings.AIRPLANE_MODE_SETTINGS',
      Icons.airplanemode_active, ['airplane', 'flight', 'indege']),
  SettingShortcut('sData', 'android.settings.DATA_ROAMING_SETTINGS',
      Icons.signal_cellular_alt, ['data', 'mobile', 'sim', 'roaming']),
  SettingShortcut('sApps', 'android.settings.APPLICATION_SETTINGS', Icons.apps,
      ['apps', 'applications', 'porogaramu']),
  SettingShortcut('sStorage', 'android.settings.INTERNAL_STORAGE_SETTINGS',
      Icons.sd_storage_outlined, ['storage', 'memory', 'ububiko']),
  SettingShortcut('sDate', 'android.settings.DATE_SETTINGS', Icons.schedule,
      ['date', 'time', 'clock', 'isaha', 'itariki']),
  SettingShortcut('sLanguage', 'android.settings.LOCALE_SETTINGS',
      Icons.translate, ['language', 'ururimi', 'keyboard']),
  SettingShortcut('sSecurity', 'android.settings.SECURITY_SETTINGS',
      Icons.security, ['security', 'password', 'fingerprint', 'umutekano']),
  SettingShortcut('sHome', 'android.settings.HOME_SETTINGS', Icons.home_outlined,
      ['default', 'home', 'launcher']),
  SettingShortcut('sAll', 'android.settings.SETTINGS', Icons.settings_outlined,
      ['settings', 'igenamiterere', 'system']),
];

class _Internal {
  final String key;
  final IconData icon;
  final List<String> words;
  final void Function(BuildContext) run;
  const _Internal(this.key, this.icon, this.words, this.run);
}

final _internal = <_Internal>[
  _Internal('nmtSettings', Icons.tune, ['nmt', 'launcher', 'settings', 'theme', 'wallpaper', 'igenamiterere'],
      openNmtSettings),
  _Internal('screenTime', Icons.hourglass_bottom, ['screen time', 'usage', 'wellbeing', 'igihe'],
      openScreenTime),
  _Internal('focusMode', Icons.center_focus_strong, ['focus', 'study', 'kwiga', 'kwibanda'], openFocus),
  _Internal('notes', Icons.sticky_note_2_outlined, ['note', 'notes', 'todo', 'task', 'inyandiko'],
      (c) => showNotesSheet(c)),
  _Internal('switchMode', Icons.swap_horiz, ['mode', 'windows', 'linux', 'phone', 'switch'],
      (c) => showModeSwitcher(c)),
  _Internal('connectTitle', Icons.computer, ['pc', 'computer', 'connect', 'desktop', 'remote', 'wifi', 'mudasobwa'],
      openConnect),
  _Internal('updates', Icons.system_update, ['update', 'upgrade', 'version', 'github', 'kuvugurura'],
      openUpdate),
  _Internal('hiddenApps', Icons.visibility_off_outlined, ['hidden', 'vault', 'private', 'zihishe'],
      (c) => openVault(c)),
];

/// One search for apps, contacts, calculator, settings, USSD codes and the web.
class UniversalSearchView extends StatefulWidget {
  final String query;
  final Color fg;
  final VoidCallback? onDone;

  const UniversalSearchView({
    super.key,
    required this.query,
    this.fg = Colors.white,
    this.onDone,
  });

  @override
  State<UniversalSearchView> createState() => _UniversalSearchViewState();
}

class _UniversalSearchViewState extends State<UniversalSearchView> {
  List<ContactHit>? _contacts = const [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchContacts();
  }

  @override
  void didUpdateWidget(covariant UniversalSearchView old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) {
      _debounce?.cancel();
      _debounce =
          Timer(const Duration(milliseconds: 250), () => _searchContacts());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _searchContacts() async {
    final q = widget.query.trim();
    if (q.length < 2) {
      if (mounted) setState(() => _contacts = const []);
      return;
    }
    final r = await Native.searchContacts(q);
    if (mounted && widget.query.trim() == q) setState(() => _contacts = r);
  }

  bool _match(String text, String q) => text.toLowerCase().contains(q);

  @override
  Widget build(BuildContext context) {
    final q = widget.query.trim().toLowerCase();
    final fg = widget.fg;
    if (q.isEmpty) return const SizedBox.shrink();

    final calc = Calc.tryEval(widget.query);
    final apps = launcher.visibleApps.where((a) => _match(a.name, q)).toList()
      ..sort((a, b) {
        final ra = a.name.toLowerCase().startsWith(q) ? 0 : 1;
        final rb = b.name.toLowerCase().startsWith(q) ? 0 : 1;
        return ra.compareTo(rb);
      });
    final settings = settingShortcuts
        .where((s) => _match(t(s.key), q) || s.words.any((w) => w.contains(q)))
        .take(4)
        .toList();
    final internal = _internal
        .where((s) => _match(t(s.key), q) || s.words.any((w) => w.contains(q)))
        .take(3)
        .toList();
    final codes = launcher.s.ussd
        .where((c) => _match(c.label, q) || c.code.contains(q))
        .toList();

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Text(text.toUpperCase(),
              style: TextStyle(
                  color: fade(fg, 0.6),
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600)),
        );

    Widget row(Widget leading, String title,
            {String? subtitle, required VoidCallback onTap, VoidCallback? onLong}) =>
        ListTile(
          leading: leading,
          title: Text(title, style: TextStyle(color: fg)),
          subtitle: subtitle == null
              ? null
              : Text(subtitle, style: TextStyle(color: fade(fg, 0.6))),
          onTap: onTap,
          onLongPress: onLong,
          dense: true,
        );

    void done() => widget.onDone?.call();

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (calc != null) ...[
          header(t('calculator')),
          row(
            Icon(Icons.calculate_outlined, color: accent),
            '= ${Calc.format(calc)}',
            subtitle: t('tapToCopy'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: Calc.format(calc)));
              toast(context, t('copied'));
            },
          ),
        ],
        if (apps.isNotEmpty) ...[
          header(t('apps')),
          for (final a in apps.take(8))
            row(AppIcon(a, size: 36), a.name, onTap: () async {
              await openApp(context, a);
              done();
            }, onLong: () => showAppMenu(context, a)),
        ],
        if (_contacts == null) ...[
          header(t('contacts')),
          row(Icon(Icons.contacts_outlined, color: fg), t('allowContacts'),
              onTap: () async {
            await Native.requestPermission('contacts');
            _searchContacts();
          }),
        ] else if (_contacts!.isNotEmpty) ...[
          header(t('contacts')),
          for (final c in _contacts!)
            row(
              CircleAvatar(
                  radius: 18,
                  child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase())),
              c.name,
              subtitle: c.number,
              onTap: () {
                Native.dial(c.number);
                done();
              },
            ),
        ],
        if (codes.isNotEmpty) ...[
          header(t('quickCodes')),
          for (final c in codes)
            row(const Icon(Icons.dialpad, color: Color(0xFFFFCC00)), c.label,
                subtitle: c.code, onTap: () => Native.dial(c.code)),
        ],
        if (internal.isNotEmpty || settings.isNotEmpty) ...[
          header(t('settings')),
          for (final s in internal)
            row(Icon(s.icon, color: accent), t(s.key), subtitle: 'NMT',
                onTap: () => s.run(context)),
          for (final s in settings)
            row(Icon(s.icon, color: fg), t(s.key), subtitle: 'Android',
                onTap: () {
              Native.openSettings(s.action);
              done();
            }),
        ],
        header(t('web')),
        row(Icon(Icons.travel_explore, color: fg),
            '${t('searchWebFor')} "${widget.query.trim()}"', onTap: () {
          Native.webSearch(widget.query.trim());
          done();
        }),
      ],
    );
  }
}

/// Full-screen search page (phone mode search bar).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                onSubmitted: (v) {
                  final q = v.trim();
                  if (q.isEmpty) return;
                  final apps = launcher.visibleApps
                      .where((a) => a.name.toLowerCase().contains(q.toLowerCase()))
                      .toList();
                  if (apps.length == 1) {
                    openApp(context, apps.first);
                    Navigator.pop(context);
                  } else if (apps.isEmpty && Calc.tryEval(q) == null) {
                    Native.webSearch(q);
                    Navigator.pop(context);
                  }
                },
                decoration: InputDecoration(
                  hintText: t('searchHint'),
                  prefixIcon: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                  suffixIcon: _ctrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => _ctrl.clear()),
                        ),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _ctrl.text.trim().isEmpty
                  ? _EmptySearch(fg: fg)
                  : UniversalSearchView(
                      query: _ctrl.text,
                      fg: fg,
                      onDone: () {
                        if (Navigator.canPop(context)) Navigator.pop(context);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySearch extends StatelessWidget {
  final Color fg;
  const _EmptySearch({required this.fg});

  @override
  Widget build(BuildContext context) {
    final sugg = launcher.suggestions(n: 5);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (sugg.isNotEmpty) ...[
          Text(t('suggested'), style: TextStyle(color: fade(fg, 0.6))),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final a in sugg)
                Expanded(
                  child: AppTile(a,
                      iconSize: 46,
                      labelColor: fg,
                      afterLaunch: () => Navigator.maybePop(context)),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        Text(t('searchTips'), style: TextStyle(color: fade(fg, 0.6), height: 1.5)),
      ],
    );
  }
}

/// Helper used by modes: does a launcher mode exist with this name?
LauncherMode? parseMode(String s) => modeFromName(s.trim().toLowerCase());
