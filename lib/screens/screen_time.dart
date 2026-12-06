import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/native.dart';
import '../core/state.dart';
import '../widgets/common.dart';

/// Today's time per app (needs "Usage access" permission).
class ScreenTimeScreen extends StatefulWidget {
  const ScreenTimeScreen({super.key});

  @override
  State<ScreenTimeScreen> createState() => _ScreenTimeScreenState();
}

class _ScreenTimeScreenState extends State<ScreenTimeScreen>
    with WidgetsBindingObserver {
  bool? _allowed;
  Map<String, int> _usage = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final ok = await Native.hasUsageAccess();
    final usage = ok ? await Native.usageToday() : <String, int>{};
    if (!mounted) return;
    setState(() {
      _allowed = ok;
      _usage = usage;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('screenTime')),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_allowed == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_allowed == false) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.hourglass_empty, size: 56),
            const SizedBox(height: 16),
            Text(t('usageNeeded'), textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  Native.openSettings('android.settings.USAGE_ACCESS_SETTINGS'),
              child: Text(t('allowAccess')),
            ),
          ]),
        ),
      );
    }

    // Only apps that are in the launcher (skips system services).
    final rows = <MapEntry<String, int>>[];
    _usage.forEach((pkg, ms) {
      if (ms >= 30000 && launcher.byPkg(pkg) != null) rows.add(MapEntry(pkg, ms));
    });
    rows.sort((a, b) => b.value.compareTo(a.value));
    final total = rows.fold<int>(0, (sum, e) => sum + e.value);
    final maxMs = rows.isEmpty ? 1 : rows.first.value;
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Text(t('today'), style: TextStyle(color: cs.onSurfaceVariant)),
              const SizedBox(height: 6),
              Text(formatDuration(total),
                  style: const TextStyle(
                      fontSize: 40, fontWeight: FontWeight.w300)),
              const SizedBox(height: 6),
              Text('${rows.length} ${t('appsUsed')}',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(t('noUsageYet'))),
          ),
        for (final e in rows)
          Builder(builder: (context) {
            final app = launcher.byPkg(e.key)!;
            return ListTile(
              leading: AppIcon(app, size: 36, badges: false),
              title: Text(app.name),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: e.value / maxMs,
                    minHeight: 6,
                  ),
                ),
              ),
              trailing: Text(formatDuration(e.value),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            );
          }),
      ],
    );
  }
}
