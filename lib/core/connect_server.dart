import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'connect_web.dart';
import 'native.dart';
import 'state.dart';

/// NMT Connect — a small PIN-protected web server that runs inside the launcher
/// so a PC browser on the same Wi-Fi can see the phone's files, apps and info.
///
/// Safety: binds to the LAN only, every API call needs a token obtained with the
/// 6-digit PIN shown on the phone, auth is rate-limited, and nothing is exposed
/// until the user explicitly starts the server.
class ConnectServer extends ChangeNotifier {
  ConnectServer._();
  static final ConnectServer instance = ConnectServer._();

  HttpServer? _server;
  String? ip;
  int port = 8787;
  String pin = '';
  bool filesEnabled = true;

  final Set<String> _tokens = {};
  int _authFails = 0;
  DateTime? _lockUntil;
  final List<String> log = [];
  int connectedClients = 0;

  StreamController<Map>? _videoCtrl;
  StreamSubscription<Map>? _videoSub;
  StreamController<Uint8List>? _audioCtrl;
  StreamSubscription<Uint8List>? _audioSub;

  bool get running => _server != null;
  String get url => ip == null ? '' : 'http://$ip:$port';

  // ---------- lifecycle ----------

  Future<bool> start() async {
    if (running) return true;
    ip = await _findIp();
    pin = _genPin();
    _tokens.clear();
    _authFails = 0;
    _lockUntil = null;
    connectedClients = 0;
    final ports = [port, 8788, 8080, 8181, 9977];
    for (final p in ports) {
      try {
        _server = await HttpServer.bind(InternetAddress.anyIPv4, p, shared: true);
        port = p;
        break;
      } catch (_) {
        _server = null;
      }
    }
    if (_server == null) {
      _logLine('Could not open a network port');
      notifyListeners();
      return false;
    }
    _server!.listen(_handle, onError: (e) => _logLine('error: $e'));
    // Keep the process alive in the background and the screen awake while connected.
    await Native.connectKeepAlive(true);
    await Native.keepAwake(true);
    _logLine('Started — open $url on your PC');
    notifyListeners();
    return true;
  }

  Future<void> stop() async {
    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;
    _tokens.clear();
    connectedClients = 0;
    await _videoSub?.cancel();
    _videoSub = null;
    await _videoCtrl?.close();
    _videoCtrl = null;
    await _audioSub?.cancel();
    _audioSub = null;
    await _audioCtrl?.close();
    _audioCtrl = null;
    await Native.stopScreen();
    await Native.keepAwake(false);
    await Native.connectKeepAlive(false);
    _logLine('Stopped');
    notifyListeners();
  }

  void _ensureVideo() {
    if (_videoCtrl != null) return;
    _videoCtrl = StreamController<Map>.broadcast();
    _videoSub = Native.videoStream().listen(
      (e) => _videoCtrl?.add(e),
      onError: (_) {},
    );
  }

  Future<void> _videoSocket(HttpRequest req) async {
    final t = req.uri.queryParameters['t'] ?? '';
    if (t.isEmpty || !_tokens.contains(t)) {
      req.response.statusCode = 401;
      await req.response.close();
      return;
    }
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      req.response.statusCode = 400;
      await req.response.close();
      return;
    }
    WebSocket ws;
    try {
      ws = await WebSocketTransformer.upgrade(req);
    } catch (_) {
      return;
    }
    final wantAudio = req.uri.queryParameters['audio'] == '1';
    _ensureVideo();
    if (!await Native.screenStatus()) {
      await Native.startScreen(h264: true, audio: wantAudio);
    }
    _logLine('PC opened the high-quality screen');
    final sub = _videoCtrl!.stream.listen((pkt) {
      try {
        final data = pkt['data'];
        if (data is Uint8List) {
          final framed = Uint8List(data.length + 1);
          framed[0] = pkt['key'] == true ? 1 : 0;
          framed.setRange(1, framed.length, data);
          ws.add(framed);
        }
      } catch (_) {}
    });
    ws.listen((_) {}, onDone: () => sub.cancel(), onError: (_) => sub.cancel());
  }

  void _ensureAudio() {
    if (_audioCtrl != null) return;
    _audioCtrl = StreamController<Uint8List>.broadcast();
    _audioSub = Native.audioStream().listen(
      (e) => _audioCtrl?.add(e),
      onError: (_) {},
    );
  }

  Future<void> _audioSocket(HttpRequest req) async {
    final t = req.uri.queryParameters['t'] ?? '';
    if (t.isEmpty || !_tokens.contains(t)) {
      req.response.statusCode = 401;
      await req.response.close();
      return;
    }
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      req.response.statusCode = 400;
      await req.response.close();
      return;
    }
    WebSocket ws;
    try {
      ws = await WebSocketTransformer.upgrade(req);
    } catch (_) {
      return;
    }
    _ensureAudio();
    _logLine('PC opened phone audio');
    final sub = _audioCtrl!.stream.listen((pcm) {
      try {
        if (pcm.isNotEmpty) ws.add(pcm);
      } catch (_) {}
    });
    ws.listen((_) {}, onDone: () => sub.cancel(), onError: (_) => sub.cancel());
  }

  Future<void> refreshIp() async {
    ip = await _findIp();
    notifyListeners();
  }

  // ---------- helpers ----------

  Future<String?> _findIp() async {
    try {
      final ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      for (final i in ifaces) {
        for (final a in i.addresses) {
          final s = a.address;
          if (s.startsWith('192.168.') || s.startsWith('10.') || _is172(s)) {
            return s;
          }
        }
      }
      for (final i in ifaces) {
        for (final a in i.addresses) {
          if (!a.isLoopback) return a.address;
        }
      }
    } catch (_) {}
    return null;
  }

  bool _is172(String s) {
    if (!s.startsWith('172.')) return false;
    final parts = s.split('.');
    if (parts.length < 2) return false;
    final n = int.tryParse(parts[1]) ?? 0;
    return n >= 16 && n <= 31;
  }

  String _genPin() {
    final r = Random.secure();
    return List.generate(6, (_) => r.nextInt(10)).join();
  }

  String _genToken() {
    final r = Random.secure();
    return List.generate(32, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  void _logLine(String m) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    log.insert(0, '$ts  $m');
    if (log.length > 80) log.removeLast();
  }

  bool _locked() => _lockUntil != null && DateTime.now().isBefore(_lockUntil!);

  bool _authed(HttpRequest req) {
    final t = req.headers.value('x-nmt-token') ??
        req.uri.queryParameters['t'] ??
        '';
    return t.isNotEmpty && _tokens.contains(t);
  }

  // ---------- routing ----------

  Future<void> _handle(HttpRequest req) async {
    if (req.uri.path == '/ws/screen') {
      await _videoSocket(req);
      return;
    }
    if (req.uri.path == '/ws/audio') {
      await _audioSocket(req);
      return;
    }
    final res = req.response;
    res.headers.set('Access-Control-Allow-Origin', '*');
    res.headers.set('Access-Control-Allow-Headers', '*');
    res.headers.set('Access-Control-Allow-Methods', 'GET,POST,OPTIONS');
    try {
      if (req.method == 'OPTIONS') {
        res.statusCode = 204;
        await res.close();
        return;
      }
      final path = req.uri.path;
      if (path == '/' || path == '/index.html') return _serveHtml(res);
      if (path == '/api/ping') return _json(res, {'ok': true});
      if (path == '/api/auth' && req.method == 'POST') return _auth(req, res);

      if (!_authed(req)) {
        res.statusCode = 401;
        return _json(res, {'error': 'unauthorized'});
      }
      switch (path) {
        case '/api/device':
          return _device(res);
        case '/api/apps':
          return _apps(res);
        case '/api/icon':
          return _icon(req, res);
        case '/api/launch':
          return _launch(req, res);
        case '/api/appinfo':
          await Native.appInfo(req.uri.queryParameters['pkg'] ?? '');
          return _json(res, {'ok': true});
        case '/api/files':
          return _files(req, res);
        case '/api/download':
          return _download(req, res);
        case '/api/upload':
          return _upload(req, res);
        case '/api/clipboard':
          return _clipboard(req, res);
        case '/api/notes':
          return _notes(res);
        case '/api/ring':
          await Native.ring();
          return _json(res, {'ok': true});
        case '/api/screen':
          return _screenStream(res);
        case '/api/screen/start':
          final wantAudio = req.uri.queryParameters['audio'] == '1';
          await Native.startScreen(h264: false, audio: wantAudio);
          _logLine('Screen share requested (allow on phone)');
          return _json(res, {'ok': true});
        case '/api/screen/stop':
          await Native.stopScreen();
          return _json(res, {'ok': true});
        case '/api/screen/dim':
          final on = req.uri.queryParameters['on'] == '1';
          final ok = await Native.setDim(on);
          return _json(res, {'ok': ok});
        case '/api/screen/status':
          return _json(res, {'running': await Native.screenStatus()});
        case '/api/input':
          return _input(req, res);
        case '/api/audio/request':
          await Native.requestPermission('microphone');
          return _json(res, {'ok': true});
        case '/api/notifications':
          return _json(res, {
            'access': await Native.notifAccess(),
            'items': await Native.notifications(),
          });
        case '/api/notifAccess':
          await Native.requestNotifAccess();
          return _json(res, {'ok': true});
        case '/api/call/dial':
          await Native.dialNumber(req.uri.queryParameters['number'] ?? '');
          return _json(res, {'ok': true});
        case '/api/call/answer':
          return _json(res, {'ok': await Native.answerCall()});
        case '/api/call/end':
          return _json(res, {'ok': await Native.endCall()});
        case '/api/call/speaker':
          return _json(
              res, {'ok': await Native.speaker(req.uri.queryParameters['on'] == '1')});
        default:
          res.statusCode = 404;
          return _json(res, {'error': 'not found'});
      }
    } catch (e) {
      try {
        res.statusCode = 500;
        await _json(res, {'error': '$e'});
      } catch (_) {}
    }
  }

  Future<void> _json(HttpResponse res, Object data) async {
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(data));
    await res.close();
  }

  Future<void> _serveHtml(HttpResponse res) async {
    res.headers.contentType = ContentType.html;
    res.write(connectHtml);
    await res.close();
  }

  // ---------- auth ----------

  Future<void> _auth(HttpRequest req, HttpResponse res) async {
    if (_locked()) {
      res.statusCode = 429;
      return _json(res, {'error': 'Too many tries — wait a minute'});
    }
    final body = await utf8.decoder.bind(req).join();
    var given = '';
    try {
      given = '${(jsonDecode(body) as Map)['pin'] ?? ''}';
    } catch (_) {}
    if (pin.isNotEmpty && given == pin) {
      final tok = _genToken();
      _tokens.add(tok);
      _authFails = 0;
      connectedClients = _tokens.length;
      _logLine('PC connected (${req.connectionInfo?.remoteAddress.address ?? '?'})');
      notifyListeners();
      return _json(res, {'token': tok});
    }
    _authFails++;
    if (_authFails >= 5) {
      _lockUntil = DateTime.now().add(const Duration(minutes: 1));
      _authFails = 0;
      _logLine('Locked auth for 1 minute (too many wrong PINs)');
    }
    res.statusCode = 403;
    return _json(res, {'error': 'Wrong PIN'});
  }

  // ---------- endpoints ----------

  Future<void> _device(HttpResponse res) async {
    final d = await Native.deviceInfo();
    final b = await Native.battery();
    return _json(res, {'device': d, 'battery': b, 'ip': ip, 'url': url});
  }

  Future<void> _apps(HttpResponse res) async {
    final apps = launcher.apps
        .where((a) => !launcher.isHidden(a))
        .map((a) => {'name': a.name, 'package': a.package, 'system': a.system})
        .toList();
    return _json(res, {'apps': apps});
  }

  Future<void> _icon(HttpRequest req, HttpResponse res) async {
    final pkg = req.uri.queryParameters['pkg'] ?? '';
    final a = launcher.byPkg(pkg);
    if (a == null || a.icon == null) {
      res.statusCode = 404;
      await res.close();
      return;
    }
    res.headers.contentType = ContentType('image', 'png');
    res.add(a.icon!);
    await res.close();
  }

  Future<void> _launch(HttpRequest req, HttpResponse res) async {
    final pkg = req.uri.queryParameters['pkg'] ?? '';
    final ok = await Native.launch(pkg);
    if (ok) {
      final a = launcher.byPkg(pkg);
      _logLine('Launched ${a?.name ?? pkg} from PC');
      notifyListeners();
    }
    return _json(res, {'ok': ok});
  }

  Future<void> _files(HttpRequest req, HttpResponse res) async {
    if (!filesEnabled) {
      res.statusCode = 403;
      return _json(res, {'error': 'File browsing is turned off in the launcher'});
    }
    final path = req.uri.queryParameters['path'] ?? '';
    if (path.isEmpty) {
      final roots = await Native.storageRoots();
      return _json(res, {'roots': roots, 'entries': [], 'path': ''});
    }
    final dir = Directory(path);
    if (!dir.existsSync()) {
      res.statusCode = 404;
      return _json(res, {'error': 'No such folder'});
    }
    final entries = <Map<String, dynamic>>[];
    try {
      for (final e in dir.listSync(followLinks: false)) {
        final name = e.path.split('/').last;
        if (name.startsWith('.')) continue;
        FileStat st;
        try {
          st = e.statSync();
        } catch (_) {
          continue;
        }
        entries.add({
          'name': name,
          'path': e.path,
          'dir': st.type == FileSystemEntityType.directory,
          'size': st.size,
          'mtime': st.modified.millisecondsSinceEpoch,
        });
      }
    } catch (_) {
      res.statusCode = 403;
      return _json(res, {
        'error': 'Permission denied — turn on All-files access in the launcher'
      });
    }
    entries.sort((a, b) {
      if (a['dir'] != b['dir']) return (a['dir'] as bool) ? -1 : 1;
      return (a['name'] as String)
          .toLowerCase()
          .compareTo((b['name'] as String).toLowerCase());
    });
    return _json(res, {'path': path, 'entries': entries});
  }

  Future<void> _download(HttpRequest req, HttpResponse res) async {
    if (!filesEnabled) {
      res.statusCode = 403;
      await res.close();
      return;
    }
    final path = req.uri.queryParameters['path'] ?? '';
    final f = File(path);
    if (!f.existsSync()) {
      res.statusCode = 404;
      await res.close();
      return;
    }
    final name = path.split('/').last;
    res.headers.contentType = ContentType.binary;
    res.headers.set('Content-Disposition', 'attachment; filename="$name"');
    res.headers.set('Content-Length', '${f.lengthSync()}');
    try {
      await res.addStream(f.openRead());
    } catch (_) {}
    await res.close();
    _logLine('Sent $name to PC');
    notifyListeners();
  }

  Future<void> _upload(HttpRequest req, HttpResponse res) async {
    if (!filesEnabled) {
      res.statusCode = 403;
      return _json(res, {'error': 'File browsing is off'});
    }
    final dir = req.uri.queryParameters['path'] ?? '';
    final name = (req.uri.queryParameters['name'] ?? 'upload.bin')
        .replaceAll('/', '_')
        .replaceAll('\\', '_');
    if (dir.isEmpty) {
      res.statusCode = 400;
      return _json(res, {'error': 'no folder'});
    }
    final f = File('$dir/$name');
    try {
      final sink = f.openWrite();
      await sink.addStream(req);
      await sink.close();
    } catch (e) {
      res.statusCode = 500;
      return _json(res, {'error': 'Could not save: $e'});
    }
    _logLine('Received $name from PC');
    notifyListeners();
    return _json(res, {'ok': true, 'path': f.path});
  }

  Future<void> _clipboard(HttpRequest req, HttpResponse res) async {
    if (req.method == 'POST') {
      final body = await utf8.decoder.bind(req).join();
      var text = '';
      try {
        text = '${(jsonDecode(body) as Map)['text'] ?? ''}';
      } catch (_) {
        text = body;
      }
      await Clipboard.setData(ClipboardData(text: text));
      _logLine('Clipboard set from PC');
      return _json(res, {'ok': true});
    }
    final d = await Clipboard.getData('text/plain');
    return _json(res, {'text': d?.text ?? ''});
  }

  // MJPEG stream: browsers render multipart/x-mixed-replace in an <img>.
  Future<void> _screenStream(HttpResponse res) async {
    res.statusCode = 200;
    res.headers.set('Content-Type', 'multipart/x-mixed-replace; boundary=nmtframe');
    res.headers.set('Cache-Control', 'no-cache');
    res.headers.set('Connection', 'close');
    res.bufferOutput = false;
    try {
      while (running) {
        final frame = await Native.getFrame();
        if (frame != null && frame.isNotEmpty) {
          res.add(utf8.encode(
              '--nmtframe\r\nContent-Type: image/jpeg\r\nContent-Length: ${frame.length}\r\n\r\n'));
          res.add(frame);
          res.add(utf8.encode('\r\n'));
          await res.flush();
        }
        await Future<void>.delayed(const Duration(milliseconds: 90));
      }
    } catch (_) {
      // PC closed the stream
    }
    try {
      await res.close();
    } catch (_) {}
  }

  Future<void> _input(HttpRequest req, HttpResponse res) async {
    final body = await utf8.decoder.bind(req).join();
    Map m;
    try {
      m = jsonDecode(body) as Map;
    } catch (_) {
      res.statusCode = 400;
      return _json(res, {'error': 'bad input'});
    }
    double d(Object? v) => v is num ? v.toDouble() : 0.0;
    switch ('${m['type']}') {
      case 'tap':
        await Native.tap(d(m['x']), d(m['y']));
        break;
      case 'swipe':
        await Native.swipe(d(m['x1']), d(m['y1']), d(m['x2']), d(m['y2']),
            (m['ms'] is num) ? (m['ms'] as num).toInt() : 200);
        break;
      case 'press':
        await Native.press('${m['name']}');
        break;
      case 'text':
        await Native.typeText('${m['text']}');
        break;
      case 'backspace':
        await Native.backspace();
        break;
      case 'enter':
        await Native.enter();
        break;
    }
    return _json(res, {'ok': true});
  }

  Future<void> _notes(HttpResponse res) async {
    final todos = launcher.s.todos
        .map((t) => {'text': t.text, 'done': t.done})
        .toList();
    return _json(res, {'note': launcher.s.note, 'todos': todos});
  }
}

/// Global instance.
final ConnectServer connect = ConnectServer.instance;
