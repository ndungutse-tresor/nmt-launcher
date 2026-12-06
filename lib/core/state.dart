import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'native.dart';
import 'weather.dart';

/// The one global launcher state. Widgets rebuild with AnimatedBuilder(animation: launcher).
final LauncherState launcher = LauncherState();

const accentColors = <Color>[
  Color(0xFF2F7CF6), // blue
  Color(0xFF00B894), // green
  Color(0xFFFF7A00), // orange
  Color(0xFFE84393), // pink
  Color(0xFF8E44AD), // purple
  Color(0xFFE53935), // red
  Color(0xFF00BCD4), // cyan
  Color(0xFFFFB300), // amber
];

/// Everything the user can change. Saved as one JSON blob.
class Prefs {
  LauncherMode? mode;
  String userName = '';
  bool dark = true;
  int accent = 0;
  int columns = 4;
  double iconSize = 52;
  String font = 'default'; // default | serif | mono
  String lang = 'en'; // en | rw
  String wallpaper = 'theme'; // theme | system | image
  String? wallpaperPath;
  String phoneStyle = 'icons'; // icons | minimal
  bool suggestions = true;
  bool swipeDownNotifications = true;
  bool doubleTapLock = true;
  bool useBiometric = true;
  bool stickyNote = true;
  bool seeded = false;
  String? pinHash;
  Set<String> hidden = {};
  Set<String> locked = {};
  Set<String> focusApps = {};
  int? focusUntil;
  List<String> favorites = [];
  List<String> dock = [];
  List<String> desktop = [];
  List<String> taskbar = [];
  String note = '';
  List<TodoItem> todos = [];
  List<UssdCode> ussd = [UssdCode('MoMo', '*182#')];
  String city = 'Kigali';
  double lat = -1.9441;
  double lon = 30.0619;
  Map<String, int> launches = {};

  Map<String, dynamic> toJson() => {
        'mode': mode?.name,
        'userName': userName,
        'dark': dark,
        'accent': accent,
        'columns': columns,
        'iconSize': iconSize,
        'font': font,
        'lang': lang,
        'wallpaper': wallpaper,
        'wallpaperPath': wallpaperPath,
        'phoneStyle': phoneStyle,
        'suggestions': suggestions,
        'swipeDownNotifications': swipeDownNotifications,
        'doubleTapLock': doubleTapLock,
        'useBiometric': useBiometric,
        'stickyNote': stickyNote,
        'seeded': seeded,
        'pinHash': pinHash,
        'hidden': hidden.toList(),
        'locked': locked.toList(),
        'focusApps': focusApps.toList(),
        'focusUntil': focusUntil,
        'favorites': favorites,
        'dock': dock,
        'desktop': desktop,
        'taskbar': taskbar,
        'note': note,
        'todos': todos.map((e) => e.toJson()).toList(),
        'ussd': ussd.map((e) => e.toJson()).toList(),
        'city': city,
        'lat': lat,
        'lon': lon,
        'launches': launches,
      };

  static List<String> _strings(dynamic v) =>
      v is List ? v.map((e) => '$e').toList() : <String>[];

  static Prefs fromJson(Map<String, dynamic> j) {
    final p = Prefs();
    p.mode = modeFromName(j['mode'] as String?);
    p.userName = '${j['userName'] ?? ''}';
    p.dark = j['dark'] != false;
    p.accent = (j['accent'] as num?)?.toInt() ?? 0;
    if (p.accent < 0 || p.accent >= accentColors.length) p.accent = 0;
    p.columns = ((j['columns'] as num?)?.toInt() ?? 4).clamp(3, 6).toInt();
    p.iconSize = ((j['iconSize'] as num?)?.toDouble() ?? 52).clamp(36.0, 72.0).toDouble();
    p.font = '${j['font'] ?? 'default'}';
    p.lang = j['lang'] == 'rw' ? 'rw' : 'en';
    p.wallpaper = '${j['wallpaper'] ?? 'theme'}';
    p.wallpaperPath = j['wallpaperPath'] as String?;
    p.phoneStyle = j['phoneStyle'] == 'minimal' ? 'minimal' : 'icons';
    p.suggestions = j['suggestions'] != false;
    p.swipeDownNotifications = j['swipeDownNotifications'] != false;
    p.doubleTapLock = j['doubleTapLock'] != false;
    p.useBiometric = j['useBiometric'] != false;
    p.stickyNote = j['stickyNote'] != false;
    p.seeded = j['seeded'] == true;
    p.pinHash = j['pinHash'] as String?;
    p.hidden = _strings(j['hidden']).toSet();
    p.locked = _strings(j['locked']).toSet();
    p.focusApps = _strings(j['focusApps']).toSet();
    p.focusUntil = (j['focusUntil'] as num?)?.toInt();
    p.favorites = _strings(j['favorites']);
    p.dock = _strings(j['dock']);
    p.desktop = _strings(j['desktop']);
    p.taskbar = _strings(j['taskbar']);
    p.note = '${j['note'] ?? ''}';
    final todos = j['todos'];
    if (todos is List) p.todos = todos.map(TodoItem.fromJson).toList();
    final ussd = j['ussd'];
    if (ussd is List) p.ussd = ussd.map(UssdCode.fromJson).toList();
    p.city = '${j['city'] ?? 'Kigali'}';
    p.lat = (j['lat'] as num?)?.toDouble() ?? -1.9441;
    p.lon = (j['lon'] as num?)?.toDouble() ?? 30.0619;
    final l = j['launches'];
    if (l is Map) {
      l.forEach((k, v) {
        if (v is num) p.launches['$k'] = v.toInt();
      });
    }
    return p;
  }
}

class LauncherState extends ChangeNotifier {
  static const _key = 'nmt_state_v1';

  Prefs s = Prefs();
  List<AppInfo> apps = [];
  bool appsLoaded = false;
  Weather? weather;
  DateTime? _weatherAt;
  Timer? _focusTimer;
  SharedPreferences? _sp;

  /// Bumped when the home button is pressed so open menus can close.
  final ValueNotifier<int> homeTick = ValueNotifier<int>(0);

  Future<void> init() async {
    try {
      _sp = await SharedPreferences.getInstance();
      final raw = _sp!.getString(_key);
      if (raw != null) {
        s = Prefs.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('prefs load failed: $e');
    }
    Native.init();
    Native.onAppsChanged = () => loadApps();
    Native.onHomePressed = () => homeTick.value++;
    loadApps();
    _armFocusTimer();
    refreshWeather();
  }

  void save() {
    saveQuiet();
    notifyListeners();
  }

  /// Persist without rebuilding the UI (used while typing notes).
  void saveQuiet() {
    _sp?.setString(_key, jsonEncode(s.toJson()));
  }

  void update(void Function(Prefs p) change) {
    change(s);
    save();
  }

  /// Replace all settings (used by Import backup).
  bool importJson(String raw) {
    try {
      s = Prefs.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      save();
      _armFocusTimer();
      return true;
    } catch (e) {
      return false;
    }
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert(s.toJson());

  Future<void> loadApps() async {
    final list = await Native.getApps();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    apps = list;
    appsLoaded = true;
    if (!s.seeded && apps.isNotEmpty) _seedDefaults();
    notifyListeners();
  }

  void onResume() {
    _armFocusTimer();
    final at = _weatherAt;
    if (at == null || DateTime.now().difference(at).inMinutes > 30) {
      refreshWeather();
    }
    notifyListeners();
  }

  // ---------- Apps ----------

  AppInfo? byPkg(String pkg) {
    for (final a in apps) {
      if (a.package == pkg) return a;
    }
    return null;
  }

  bool get focusActive =>
      s.focusUntil != null &&
      DateTime.now().millisecondsSinceEpoch < s.focusUntil!;

  bool isBlocked(AppInfo a) => focusActive && s.focusApps.contains(a.package);

  bool isHidden(AppInfo a) => s.hidden.contains(a.package);

  bool isLocked(AppInfo a) => s.locked.contains(a.package);

  /// Apps that should appear in normal lists (not hidden, not blocked by focus).
  List<AppInfo> get visibleApps =>
      apps.where((a) => !isHidden(a) && !isBlocked(a)).toList();

  List<AppInfo> get hiddenApps => apps.where(isHidden).toList();

  List<AppInfo> appsFor(List<String> pkgs) {
    final out = <AppInfo>[];
    for (final p in pkgs) {
      final a = byPkg(p);
      if (a != null && !isHidden(a) && !isBlocked(a)) out.add(a);
    }
    return out;
  }

  void toggleInList(List<String> list, String pkg, {int? max}) {
    if (list.contains(pkg)) {
      list.remove(pkg);
    } else {
      if (max != null && list.length >= max) list.removeAt(0);
      list.add(pkg);
    }
    save();
  }

  void toggleInSet(Set<String> set, String pkg) {
    if (!set.remove(pkg)) set.add(pkg);
    save();
  }

  // ---------- Suggestions ----------

  String _slot() {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'morning';
    if (h >= 12 && h < 17) return 'afternoon';
    if (h >= 17 && h < 22) return 'evening';
    return 'night';
  }

  void recordLaunch(String pkg) {
    final k1 = '${_slot()}|$pkg';
    final k2 = 'all|$pkg';
    s.launches[k1] = (s.launches[k1] ?? 0) + 1;
    s.launches[k2] = (s.launches[k2] ?? 0) + 1;
    save();
  }

  List<AppInfo> suggestions({int n = 4, Set<String> exclude = const {}}) {
    final slot = _slot();
    final scores = <String, int>{};
    s.launches.forEach((k, v) {
      final i = k.indexOf('|');
      if (i < 0) return;
      final prefix = k.substring(0, i);
      final pkg = k.substring(i + 1);
      if (prefix == slot) scores[pkg] = (scores[pkg] ?? 0) + v * 3;
      if (prefix == 'all') scores[pkg] = (scores[pkg] ?? 0) + v;
    });
    final ranked = scores.keys.toList()
      ..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    final out = <AppInfo>[];
    for (final p in ranked) {
      if (exclude.contains(p)) continue;
      final a = byPkg(p);
      if (a != null && !isHidden(a) && !isBlocked(a)) out.add(a);
      if (out.length >= n) break;
    }
    return out;
  }

  // ---------- First run defaults ----------

  String? _firstInstalled(List<String> candidates) {
    for (final c in candidates) {
      if (byPkg(c) != null) return c;
    }
    return null;
  }

  void _seedDefaults() {
    final dock = <String>[];
    for (final group in const [
      ['com.google.android.dialer', 'com.samsung.android.dialer', 'com.android.dialer', 'com.transsion.dialer'],
      ['com.google.android.apps.messaging', 'com.samsung.android.messaging', 'com.android.mms'],
      ['com.android.chrome', 'com.sec.android.app.sbrowser', 'org.mozilla.firefox', 'com.opera.browser'],
      ['com.google.android.GoogleCamera', 'com.sec.android.app.camera', 'com.android.camera', 'com.android.camera2', 'com.transsion.camera'],
    ]) {
      final p = _firstInstalled(group);
      if (p != null) dock.add(p);
    }
    final favs = <String>[];
    for (final p in const [
      'com.whatsapp',
      'com.google.android.youtube',
      'com.google.android.gm',
      'com.google.android.apps.maps',
      'com.instagram.android',
      'com.google.android.apps.photos',
      'com.spotify.music',
      'com.android.settings',
    ]) {
      if (byPkg(p) != null && !dock.contains(p)) favs.add(p);
    }
    for (final a in apps) {
      if (favs.length >= 8) break;
      if (!dock.contains(a.package) && !favs.contains(a.package)) {
        favs.add(a.package);
      }
    }
    while (dock.length < 4) {
      final extra = apps
          .map((a) => a.package)
          .where((p) => !dock.contains(p) && !favs.contains(p));
      if (extra.isEmpty) break;
      dock.add(extra.first);
    }
    s.dock = dock;
    s.favorites = favs;
    s.taskbar = List.of(dock);
    s.desktop = List.of(favs);
    s.seeded = true;
    save();
  }

  // ---------- Focus mode ----------

  void startFocus(int minutes, Set<String> apps) {
    s.focusApps = apps;
    s.focusUntil =
        DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;
    save();
    _armFocusTimer();
  }

  void stopFocus() {
    s.focusUntil = null;
    save();
    _armFocusTimer();
  }

  void _armFocusTimer() {
    _focusTimer?.cancel();
    final until = s.focusUntil;
    if (until == null) return;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    if (left <= 0) {
      s.focusUntil = null;
      save();
      return;
    }
    _focusTimer = Timer(Duration(milliseconds: left + 500), () {
      s.focusUntil = null;
      save();
    });
  }

  // ---------- Weather ----------

  Future<void> refreshWeather() async {
    final w = await fetchWeather(s.city, s.lat, s.lon);
    if (w != null) {
      weather = w;
      _weatherAt = DateTime.now();
      notifyListeners();
    }
  }

  Future<bool> setCity(String name) async {
    final place = await geocodeCity(name);
    if (place == null) return false;
    s.city = place.name;
    s.lat = place.lat;
    s.lon = place.lon;
    save();
    await refreshWeather();
    return true;
  }
}
