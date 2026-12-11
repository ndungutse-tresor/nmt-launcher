import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import '../widgets/auth.dart';
import '../widgets/common.dart';
import 'connect_screen.dart';
import 'focus_screen.dart';
import 'update_screen.dart';
import 'screen_time.dart';
import 'settings_screen.dart';
import 'vault_screen.dart';

void openNmtSettings(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

void openScreenTime(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const ScreenTimeScreen()));

void openFocus(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const FocusScreen()));

void openConnect(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const ConnectScreen()));

void openUpdate(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const UpdateScreen()));

Future<void> openVault(BuildContext context) async {
  if (await unlock(context) && context.mounted) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const VaultScreen()));
  }
}

/// Double-tap / "lock" command: uses the accessibility service if it's on.
Future<void> lockPhone(BuildContext context) async {
  final ok = await Native.lockScreen();
  if (ok || !context.mounted) return;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.lock_clock_outlined),
      title: Text(t('enableLockTitle')),
      content: Text(t('enableLockBody')),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('openSettings'))),
      ],
    ),
  );
  if (go == true) {
    await Native.openSettings('android.settings.ACCESSIBILITY_SETTINGS');
  }
}

String modeLabel(LauncherMode m) {
  switch (m) {
    case LauncherMode.phone:
      return t('modePhone');
    case LauncherMode.windows:
      return t('modeWindows');
    case LauncherMode.linux:
      return t('modeLinux');
  }
}

IconData modeIcon(LauncherMode m) {
  switch (m) {
    case LauncherMode.phone:
      return Icons.smartphone_rounded;
    case LauncherMode.windows:
      return Icons.desktop_windows_rounded;
    case LauncherMode.linux:
      return Icons.terminal_rounded;
  }
}

/// Quick sheet to jump between the 3 modes.
Future<void> showModeSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('switchMode'),
                style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final m in LauncherMode.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: _ModeButton(
                        mode: m,
                        selected: launcher.s.mode == m,
                        onTap: () {
                          Navigator.pop(ctx);
                          launcher.update((p) => p.mode = m);
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ModeButton extends StatelessWidget {
  final LauncherMode mode;
  final bool selected;
  final VoidCallback onTap;
  const _ModeButton(
      {required this.mode, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primaryContainer : fade(cs.onSurface, 0.06),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Column(children: [
            Icon(modeIcon(mode), size: 30),
            const SizedBox(height: 8),
            Text(modeLabel(mode),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

/// Long-press on empty home space (all modes).
Future<void> showHomeMenu(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      Widget item(IconData i, String label, VoidCallback onTap) => ListTile(
            leading: Icon(i),
            title: Text(label),
            onTap: () {
              Navigator.pop(ctx);
              onTap();
            },
          );
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          item(Icons.swap_horiz_rounded, t('switchMode'),
              () => showModeSwitcher(context)),
          item(Icons.computer_rounded, t('connectTitle'),
              () => openConnect(context)),
          item(Icons.system_update_rounded, t('updates'),
              () => openUpdate(context)),
          item(Icons.wallpaper_rounded, t('wallpaper'),
              () => openNmtSettings(context)),
          item(Icons.settings_rounded, t('nmtSettings'),
              () => openNmtSettings(context)),
          item(Icons.phone_android_rounded, t('phoneSettings'),
              () => Native.openSettings('android.settings.SETTINGS')),
        ]),
      );
    },
  );
}

/// Banner shown until NMT is the default home app.
class DefaultLauncherBanner extends StatefulWidget {
  final Color fg;
  const DefaultLauncherBanner({super.key, this.fg = Colors.white});

  @override
  State<DefaultLauncherBanner> createState() => _DefaultLauncherBannerState();
}

class _DefaultLauncherBannerState extends State<DefaultLauncherBanner>
    with WidgetsBindingObserver {
  bool _isDefault = true;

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
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final d = await Native.isDefaultLauncher();
    if (mounted) setState(() => _isDefault = d);
  }

  @override
  Widget build(BuildContext context) {
    if (_isDefault) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Glass(
        radius: 14,
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Row(children: [
          Icon(Icons.home_outlined, color: widget.fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
              child: Text(t('setDefaultBanner'),
                  style: TextStyle(color: widget.fg, fontSize: 13))),
          TextButton(
              onPressed: Native.openHomeSettings, child: Text(t('setNow'))),
        ]),
      ),
    );
  }
}
