import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/native.dart';
import '../core/updater.dart';
import '../widgets/common.dart';

enum _St { idle, checking, upToDate, available, downloading, ready, error }

class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key});

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  _St _st = _St.idle;
  String _current = '…';
  UpdateInfo? _info;
  double _progress = 0;
  String _error = '';
  final _tokenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _current = await Updater.currentName();
    final tok = await Updater.token();
    if (mounted) {
      setState(() => _tokenCtrl.text = tok ?? '');
      _check();
    }
  }

  Future<void> _check() async {
    setState(() {
      _st = _St.checking;
      _error = '';
    });
    try {
      final info = await Updater.fetchLatest();
      final cur = await Updater.currentCode();
      if (!mounted) return;
      setState(() {
        _info = info;
        _st = info.code > cur ? _St.available : _St.upToDate;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _st = _St.error;
        _error = '$e';
      });
    }
  }

  Future<void> _downloadAndInstall() async {
    final info = _info;
    if (info == null) return;
    setState(() {
      _st = _St.downloading;
      _progress = 0;
    });
    try {
      final path = await Updater.download(info, (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      setState(() => _st = _St.ready);
      if (!await Native.canInstall()) {
        await Native.requestInstall();
      }
      await Native.installApk(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _st = _St.error;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t('updates'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('${t('currentVersion')}: $_current'),
              subtitle: _info == null
                  ? null
                  : Text('${t('latestVersion')}: ${_info!.tag}'),
            ),
          ),
          const SizedBox(height: 8),

          if (_st == _St.checking)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),

          if (_st == _St.upToDate)
            Card(
              color: fade(Colors.green, 0.15),
              child: ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: Text(t('upToDate')),
              ),
            ),

          if (_st == _St.available && _info != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.system_update, color: cs.primary),
                      const SizedBox(width: 10),
                      Text(t('updateAvailable'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                    ]),
                    const SizedBox(height: 6),
                    Text(_info!.name,
                        style: TextStyle(color: cs.onSurfaceVariant)),
                    if (_info!.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(t('releaseNotes'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        _info!.notes.trim().length > 500
                            ? '${_info!.notes.trim().substring(0, 500)}…'
                            : _info!.notes.trim(),
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _downloadAndInstall,
                        icon: const Icon(Icons.download),
                        label: Text(t('downloadInstall')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          if (_st == _St.downloading)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  Text('${t('downloading')} ${(_progress * 100).round()}%'),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                      value: _progress > 0 ? _progress : null),
                ]),
              ),
            ),

          if (_st == _St.ready)
            Card(
              child: ListTile(
                leading: const Icon(Icons.android),
                title: Text(t('updateReady')),
                subtitle: Text(t('updateReadySub')),
              ),
            ),

          if (_st == _St.error)
            Card(
              color: cs.errorContainer,
              child: ListTile(
                leading: Icon(Icons.error_outline, color: cs.onErrorContainer),
                title: Text(_error,
                    style: TextStyle(color: cs.onErrorContainer)),
              ),
            ),

          const SizedBox(height: 8),
          if (_st != _St.downloading)
            OutlinedButton.icon(
              onPressed: _check,
              icon: const Icon(Icons.refresh),
              label: Text(t('checkUpdates')),
            ),

          const SizedBox(height: 20),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(t('githubToken'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text(t('tokenHint'),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 8),
          TextField(
            controller: _tokenCtrl,
            obscureText: true,
            decoration: InputDecoration(
              hintText: 'ghp_… / github_pat_…',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.save),
                onPressed: () async {
                  await Updater.setToken(_tokenCtrl.text);
                  if (mounted) {
                    toast(context, t('saved'));
                    _check();
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
