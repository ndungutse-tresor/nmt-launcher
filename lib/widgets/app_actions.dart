import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import 'auth.dart';
import 'common.dart';

/// Opens an app, respecting Focus mode and app locks. Returns true if it opened.
Future<bool> openApp(BuildContext context, AppInfo app) async {
  if (launcher.isBlocked(app)) {
    final until = DateTime.fromMillisecondsSinceEpoch(launcher.s.focusUntil!);
    toast(context, '${t('blockedByFocus')} ${hhmm(until)}');
    return false;
  }
  if (launcher.isLocked(app)) {
    final ok = await unlock(context, reason: '${t('unlockApp')} ${app.name}');
    if (!ok) return false;
  }
  launcher.recordLaunch(app.package);
  final ok = await Native.launch(app.package);
  if (!ok && context.mounted) toast(context, t('cantOpen'));
  return ok;
}

/// Long-press menu on any app, in every mode.
Future<void> showAppMenu(BuildContext context, AppInfo app) async {
  final s = launcher.s;
  final mode = s.mode ?? LauncherMode.phone;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      Widget item(IconData icon, String label, VoidCallback onTap,
          {Color? color}) {
        return ListTile(
          leading: Icon(icon, color: color),
          title: Text(label, style: TextStyle(color: color)),
          onTap: () {
            Navigator.pop(ctx);
            onTap();
          },
        );
      }

      final inFav = s.favorites.contains(app.package);
      final inDock = s.dock.contains(app.package);
      final inDesk = s.desktop.contains(app.package);
      final inBar = s.taskbar.contains(app.package);
      final locked = s.locked.contains(app.package);
      final hidden = s.hidden.contains(app.package);

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: AppIcon(app, size: 44, badges: false),
                title: Text(app.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(app.package,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const Divider(height: 1),
              item(Icons.open_in_new, t('open'), () => openApp(context, app)),
              if (mode == LauncherMode.phone) ...[
                item(inFav ? Icons.remove_circle_outline : Icons.add_to_home_screen,
                    inFav ? t('removeFromHome') : t('addToHome'),
                    () => launcher.toggleInList(s.favorites, app.package)),
                item(inDock ? Icons.remove_circle_outline : Icons.dock,
                    inDock ? t('removeFromDock') : t('addToDock'),
                    () => launcher.toggleInList(s.dock, app.package, max: 5)),
              ],
              if (mode == LauncherMode.windows) ...[
                item(inDesk ? Icons.remove_circle_outline : Icons.desktop_windows_outlined,
                    inDesk ? t('removeFromDesktop') : t('addToDesktop'),
                    () => launcher.toggleInList(s.desktop, app.package)),
                item(inBar ? Icons.push_pin : Icons.push_pin_outlined,
                    inBar ? t('unpinTaskbar') : t('pinTaskbar'),
                    () => launcher.toggleInList(s.taskbar, app.package, max: 6)),
              ],
              if (mode == LauncherMode.linux)
                item(inDock ? Icons.remove_circle_outline : Icons.star_outline,
                    inDock ? t('removeFromDock') : t('addToDock'),
                    () => launcher.toggleInList(s.dock, app.package, max: 8)),
              item(locked ? Icons.lock_open : Icons.lock_outline,
                  locked ? t('unlockAppAction') : t('lockApp'), () async {
                if (locked) {
                  if (await unlock(context)) {
                    launcher.toggleInSet(s.locked, app.package);
                  }
                } else if (await ensurePin(context)) {
                  launcher.toggleInSet(s.locked, app.package);
                }
              }),
              item(hidden ? Icons.visibility : Icons.visibility_off_outlined,
                  hidden ? t('unhide') : t('hideApp'), () async {
                if (hidden) {
                  if (await unlock(context)) {
                    launcher.toggleInSet(s.hidden, app.package);
                  }
                } else if (await ensurePin(context)) {
                  launcher.toggleInSet(s.hidden, app.package);
                  if (context.mounted) toast(context, t('hiddenToast'));
                }
              }),
              item(Icons.info_outline, t('appInfo'),
                  () => Native.appInfo(app.package)),
              if (!app.system)
                item(Icons.delete_outline, t('uninstall'),
                    () => Native.uninstall(app.package),
                    color: Colors.redAccent),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}
