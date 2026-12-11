import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'models.dart';

/// Talks to the Kotlin side (MainActivity.kt) over the "nmt/launcher" channel.
class Native {
  static const MethodChannel _ch = MethodChannel('nmt/launcher');
  static const EventChannel _video = EventChannel('nmt/video');

  static const EventChannel _audio = EventChannel('nmt/audio');

  /// Stream of H.264 packets: {'key': bool, 'data': Uint8List}.
  static Stream<Map> videoStream() =>
      _video.receiveBroadcastStream().map((e) => e as Map);

  /// Stream of raw PCM audio chunks (mono, 48kHz, 16-bit).
  static Stream<Uint8List> audioStream() => _audio
      .receiveBroadcastStream()
      .map((e) => e is Uint8List ? e : Uint8List(0));

  static VoidCallback? onAppsChanged;
  static VoidCallback? onHomePressed;

  static void init() {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'appsChanged') {
        onAppsChanged?.call();
      } else if (call.method == 'homePressed') {
        onHomePressed?.call();
      }
      return null;
    });
  }

  static Future<bool> _bool(String method, [Map<String, dynamic>? args]) async {
    try {
      final r = await _ch.invokeMethod<bool>(method, args);
      return r ?? false;
    } catch (e) {
      debugPrint('Native.$method failed: $e');
      return false;
    }
  }

  static Future<List<AppInfo>> getApps() async {
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('getApps');
      if (raw == null) return [];
      final out = <AppInfo>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final icon = item['icon'];
        out.add(AppInfo(
          name: '${item['name'] ?? ''}',
          package: '${item['package'] ?? ''}',
          icon: icon is Uint8List ? icon : null,
          system: item['system'] == true,
        ));
      }
      return out;
    } catch (e) {
      debugPrint('getApps failed: $e');
      return [];
    }
  }

  static Future<bool> launch(String pkg) => _bool('launch', {'package': pkg});
  static Future<bool> appInfo(String pkg) => _bool('appInfo', {'package': pkg});
  static Future<bool> uninstall(String pkg) => _bool('uninstall', {'package': pkg});
  static Future<bool> openUrl(String url) => _bool('openUrl', {'url': url});
  static Future<bool> openSettings(String action) =>
      _bool('openSettings', {'action': action});
  static Future<bool> openHomeSettings() => _bool('openHomeSettings');
  static Future<bool> dial(String code) => _bool('dial', {'code': code});
  static Future<bool> expandNotifications() => _bool('expandNotifications');
  static Future<bool> lockScreen() => _bool('lockScreen');
  static Future<bool> accessibilityOn() => _bool('accessibilityOn');
  static Future<bool> isDefaultLauncher() => _bool('isDefaultLauncher');
  static Future<bool> hasUsageAccess() => _bool('hasUsageAccess');
  static Future<bool> hasPermission(String name) =>
      _bool('hasPermission', {'name': name});
  static Future<bool> requestPermission(String name) =>
      _bool('requestPermission', {'name': name});

  static Future<void> webSearch(String q) => openUrl(
      'https://www.google.com/search?q=${Uri.encodeQueryComponent(q)}');

  /// Package -> milliseconds in the foreground today.
  static Future<Map<String, int>> usageToday() async {
    try {
      final raw = await _ch.invokeMethod<Map<dynamic, dynamic>>('usageToday');
      final out = <String, int>{};
      raw?.forEach((k, v) {
        if (v is int) out['$k'] = v;
      });
      return out;
    } catch (e) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> deviceInfo() async {
    try {
      final raw = await _ch.invokeMethod<Map<dynamic, dynamic>>('deviceInfo');
      return raw == null ? {} : raw.map((k, v) => MapEntry('$k', v));
    } catch (e) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> battery() async {
    try {
      final raw = await _ch.invokeMethod<Map<dynamic, dynamic>>('battery');
      return raw == null ? {} : raw.map((k, v) => MapEntry('$k', v));
    } catch (e) {
      return {};
    }
  }

  /// Returns null when contacts permission is not granted yet.
  static Future<List<ContactHit>?> searchContacts(String q) async {
    try {
      final raw =
          await _ch.invokeMethod<List<dynamic>>('searchContacts', {'query': q});
      if (raw == null) return null;
      return raw
          .whereType<Map>()
          .map((m) => ContactHit('${m['name'] ?? ''}', '${m['number'] ?? ''}'))
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ---------- NMT Connect ----------

  static Future<List<Map<String, String>>> storageRoots() async {
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('storageRoots');
      return (raw ?? [])
          .whereType<Map>()
          .map((m) => {'label': '${m['label']}', 'path': '${m['path']}'})
          .toList();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> allFilesStatus() => _bool('allFilesStatus');
  static Future<bool> requestAllFiles() => _bool('requestAllFiles');
  static Future<bool> ring() => _bool('ring');
  static Future<bool> stopRing() => _bool('stopRing');

  // ---------- Screen control ----------

  static Future<bool> screenStatus() => _bool('screenStatus');
  static Future<bool> startScreen({bool h264 = false, bool audio = false}) =>
      _bool('startScreen', {'h264': h264, 'audio': audio});
  static Future<bool> stopScreen() => _bool('stopScreen');
  static Future<bool> setDim(bool on) => _bool('setDim', {'on': on});
  static Future<bool> canWriteSettings() => _bool('canWriteSettings');
  static Future<bool> requestWriteSettings() => _bool('requestWriteSettings');
  static Future<bool> keepAwake(bool on) => _bool('keepAwake', {'on': on});
  static Future<bool> connectKeepAlive(bool on) =>
      _bool('connectKeepAlive', {'on': on});

  static Future<Uint8List?> getFrame() async {
    try {
      return await _ch.invokeMethod<Uint8List>('getFrame');
    } catch (e) {
      return null;
    }
  }

  // ---------- Updates ----------

  static Future<Map<String, dynamic>> appVersion() async {
    try {
      final r = await _ch.invokeMethod<Map>('appVersion');
      return r == null ? {} : r.map((k, v) => MapEntry('$k', v));
    } catch (e) {
      return {};
    }
  }

  static Future<bool> canInstall() => _bool('canInstall');
  static Future<bool> requestInstall() => _bool('requestInstall');
  static Future<bool> installApk(String path) =>
      _bool('installApk', {'path': path});

  static Future<bool> tap(double x, double y) => _bool('tap', {'x': x, 'y': y});
  static Future<bool> swipe(
          double x1, double y1, double x2, double y2, int ms) =>
      _bool('swipe', {'x1': x1, 'y1': y1, 'x2': x2, 'y2': y2, 'ms': ms});
  static Future<bool> press(String name) => _bool('press', {'name': name});
  static Future<bool> typeText(String text) => _bool('typeText', {'text': text});
  static Future<bool> backspace() => _bool('backspace');
  static Future<bool> enter() => _bool('enter');

  // ---------- Notifications & calls ----------

  static Future<List<Map<String, dynamic>>> notifications() async {
    try {
      final raw = await _ch.invokeMethod<List<dynamic>>('notifications');
      return (raw ?? [])
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry('$k', v)))
          .toList();
    } catch (e) {
      return [];
    }
  }

  static Future<bool> notifAccess() => _bool('notifAccess');
  static Future<bool> requestNotifAccess() => _bool('requestNotifAccess');
  static Future<bool> dialNumber(String number) =>
      _bool('dialNumber', {'number': number});
  static Future<bool> answerCall() => _bool('answerCall');
  static Future<bool> endCall() => _bool('endCall');
  static Future<bool> speaker(bool on) => _bool('speaker', {'on': on});
}
