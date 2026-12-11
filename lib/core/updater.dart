import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'native.dart';

/// Checks GitHub Releases for a newer build and installs it in place.
class UpdateInfo {
  final int code;
  final String name;
  final String tag;
  final String assetApiUrl; // GitHub API asset URL (needs auth on private repo)
  final String assetBrowserUrl; // direct URL (works only if repo/release public)
  final String notes;

  const UpdateInfo({
    required this.code,
    required this.name,
    required this.tag,
    required this.assetApiUrl,
    required this.assetBrowserUrl,
    required this.notes,
  });
}

class Updater {
  static const owner = 'ndungutse-tresor';
  static const repo = 'nmt-launcher';
  static const _tokenKey = 'nmt_gh_token';

  /// Set when a background check finds a newer build.
  static final ValueNotifier<UpdateInfo?> available =
      ValueNotifier<UpdateInfo?>(null);

  static Future<String?> token() async {
    final sp = await SharedPreferences.getInstance();
    final t = sp.getString(_tokenKey);
    return (t == null || t.isEmpty) ? null : t;
  }

  static Future<void> setToken(String t) async {
    final sp = await SharedPreferences.getInstance();
    if (t.trim().isEmpty) {
      await sp.remove(_tokenKey);
    } else {
      await sp.setString(_tokenKey, t.trim());
    }
  }

  static Future<int> currentCode() async {
    final v = await Native.appVersion();
    return (v['code'] as num?)?.toInt() ?? 0;
  }

  static Future<String> currentName() async {
    final v = await Native.appVersion();
    return '${v['name'] ?? '1.0'}';
  }

  /// Throws a readable message on failure (401/404 => token needed).
  static Future<UpdateInfo> fetchLatest() async {
    final tok = await token();
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(
          'https://api.github.com/repos/$owner/$repo/releases/latest'));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'NMT-Launcher');
      if (tok != null) req.headers.set('Authorization', 'Bearer $tok');
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode == 401 || resp.statusCode == 404) {
        throw 'Needs a GitHub token (private repo). Add one below.';
      }
      if (resp.statusCode != 200) {
        throw 'GitHub returned ${resp.statusCode}';
      }
      final j = jsonDecode(body) as Map<String, dynamic>;
      final tag = '${j['tag_name'] ?? ''}';
      final code = int.tryParse(RegExp(r'(\d+)').firstMatch(tag)?.group(1) ?? '') ?? 0;
      final assets = (j['assets'] as List?) ?? const [];
      var api = '', browser = '';
      for (final a in assets) {
        if (a is Map && '${a['name']}'.toLowerCase().endsWith('.apk')) {
          api = '${a['url']}';
          browser = '${a['browser_download_url']}';
          break;
        }
      }
      return UpdateInfo(
        code: code,
        name: '${j['name'] ?? tag}',
        tag: tag,
        assetApiUrl: api,
        assetBrowserUrl: browser,
        notes: '${j['body'] ?? ''}',
      );
    } finally {
      client.close();
    }
  }

  /// Quiet background check used at launch; never throws.
  static Future<void> checkQuietly() async {
    try {
      final info = await fetchLatest();
      final cur = await currentCode();
      if (info.code > cur) available.value = info;
    } catch (_) {}
  }

  /// Downloads the APK, reporting 0..1 progress. Returns the file path.
  static Future<String> download(
      UpdateInfo info, void Function(double) onProgress) async {
    final tok = await token();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/nmt-update.apk');
    if (file.existsSync()) {
      try {
        file.deleteSync();
      } catch (_) {}
    }
    final client = HttpClient();
    client.autoUncompress = false;
    try {
      final bool useApi = tok != null && info.assetApiUrl.isNotEmpty;
      final start = Uri.parse(useApi ? info.assetApiUrl : info.assetBrowserUrl);
      final resp = await _getFollowingRedirects(client, start, tok, useApi);
      final total = resp.contentLength;
      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in resp) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
      await sink.flush();
      await sink.close();
      if (file.lengthSync() < 1000000) {
        throw 'Downloaded file looks too small — check your token/network';
      }
      return file.path;
    } finally {
      client.close();
    }
  }

  // Auth header is sent only to api.github.com; it is dropped on the redirect
  // to the storage host (which rejects extra auth).
  static Future<HttpClientResponse> _getFollowingRedirects(
      HttpClient client, Uri url, String? tok, bool auth) async {
    for (var i = 0; i < 6; i++) {
      final req = await client.getUrl(url);
      req.followRedirects = false;
      req.headers.set('User-Agent', 'NMT-Launcher');
      if (auth && tok != null && url.host == 'api.github.com') {
        req.headers.set('Accept', 'application/octet-stream');
        req.headers.set('Authorization', 'Bearer $tok');
      }
      final resp = await req.close();
      final sc = resp.statusCode;
      if (sc == 301 || sc == 302 || sc == 303 || sc == 307 || sc == 308) {
        final loc = resp.headers.value('location');
        await resp.drain<void>();
        if (loc == null) throw 'Redirect without a location';
        url = Uri.parse(loc);
        auth = false;
        continue;
      }
      if (sc != 200) {
        await resp.drain<void>();
        throw 'Download failed (HTTP $sc)';
      }
      return resp;
    }
    throw 'Too many redirects';
  }
}
