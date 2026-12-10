import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/connect_server.dart';
import '../core/i18n.dart';
import '../core/native.dart';
import '../widgets/common.dart';

/// NMT Connect: start/stop the PC-access server and show the URL + PIN.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> with WidgetsBindingObserver {
  bool _allFiles = true;
  bool _a11y = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
      if (connect.running) connect.refreshIp();
    }
  }

  Future<void> _check() async {
    final a = await Native.allFilesStatus();
    final acc = await Native.accessibilityOn();
    if (mounted) {
      setState(() {
        _allFiles = a;
        _a11y = acc;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t('connectTitle'))),
      body: AnimatedBuilder(
        animation: connect,
        builder: (context, _) {
          final running = connect.running;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(t('connectIntro'),
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
              const SizedBox(height: 16),

              // Start / stop
              Card(
                child: SwitchListTile(
                  secondary: Icon(
                      running ? Icons.wifi_tethering : Icons.wifi_tethering_off,
                      color: running ? cs.primary : null),
                  title: Text(running ? t('connectOn') : t('connectOff'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(running ? t('connectOnSub') : t('connectOffSub')),
                  value: running,
                  onChanged: (v) async {
                    if (v) {
                      final ok = await connect.start();
                      if (!ok && mounted) {
                        toast(context, t('connectFailed'));
                      }
                    } else {
                      await connect.stop();
                    }
                  },
                ),
              ),

              if (running) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        if (connect.ip == null)
                          Text(t('connectNoWifi'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: cs.error))
                        else ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: QrImageView(
                              data: connect.url,
                              version: QrVersions.auto,
                              size: 170,
                              gapless: true,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(t('openOnPc'),
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          SelectableText(
                            connect.url,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w700),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: connect.url));
                              toast(context, t('copied'));
                            },
                            icon: const Icon(Icons.copy, size: 16),
                            label: Text(t('copyLink')),
                          ),
                          const Divider(height: 24),
                          Text(t('pinLabel'),
                              style: TextStyle(color: cs.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          Text(
                            connect.pin,
                            style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 10),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    connect.connectedClients > 0
                        ? '${connect.connectedClients} ${t('connectClients')}'
                        : t('connectWaiting'),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              ],

              // Accessibility (needed for remote control: taps + typing)
              if (!_a11y)
                Card(
                  color: cs.errorContainer,
                  child: ListTile(
                    leading: Icon(Icons.touch_app_outlined,
                        color: cs.onErrorContainer),
                    title: Text(t('a11yControlOff'),
                        style: TextStyle(color: cs.onErrorContainer)),
                    subtitle: Text(t('a11yControlOffSub'),
                        style: TextStyle(color: cs.onErrorContainer)),
                    trailing: FilledButton(
                      onPressed: () => Native.openSettings(
                          'android.settings.ACCESSIBILITY_SETTINGS'),
                      child: Text(t('enable')),
                    ),
                  ),
                ),

              // File access
              if (!_allFiles)
                Card(
                  color: cs.errorContainer,
                  child: ListTile(
                    leading: Icon(Icons.folder_off_outlined,
                        color: cs.onErrorContainer),
                    title: Text(t('fileAccessOff'),
                        style: TextStyle(color: cs.onErrorContainer)),
                    subtitle: Text(t('fileAccessOffSub'),
                        style: TextStyle(color: cs.onErrorContainer)),
                    trailing: FilledButton(
                      onPressed: () async {
                        await Native.requestAllFiles();
                      },
                      child: Text(t('allow')),
                    ),
                  ),
                ),
              Card(
                child: SwitchListTile(
                  secondary: const Icon(Icons.folder_outlined),
                  title: Text(t('allowFileBrowsing')),
                  subtitle: Text(t('allowFileBrowsingSub')),
                  value: connect.filesEnabled,
                  onChanged: (v) => setState(() => connect.filesEnabled = v),
                ),
              ),

              // Warning
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fade(Colors.orange, 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: fade(Colors.orange, 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_outlined,
                        color: Colors.orange, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t('connectWarning'),
                          style: const TextStyle(fontSize: 13, height: 1.4)),
                    ),
                  ],
                ),
              ),

              // What you can do
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('connectFeatures'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      _feat(Icons.screen_share_outlined, t('featScreen')),
                      _feat(Icons.insert_drive_file_outlined, t('featFiles')),
                      _feat(Icons.apps, t('featApps')),
                      _feat(Icons.content_paste, t('featClipboard')),
                      _feat(Icons.info_outline, t('featDevice')),
                      _feat(Icons.notifications_active_outlined, t('featRing')),
                    ],
                  ),
                ),
              ),

              if (connect.log.isNotEmpty)
                Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.history),
                    title: Text(t('activity')),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      for (final line in connect.log.take(20))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(line,
                              style: const TextStyle(
                                  fontFamily: 'monospace', fontSize: 12)),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _feat(IconData i, String label) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(i, size: 18, color: accent),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ]),
      );
}
