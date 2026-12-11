import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import '../core/updater.dart';
import '../widgets/auth.dart';
import '../widgets/common.dart';
import '../widgets/extras.dart';
import 'routes.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _isDefault = false;
  bool _a11yOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final d = await Native.isDefaultLauncher();
    final a = await Native.accessibilityOn();
    if (mounted) {
      setState(() {
        _isDefault = d;
        _a11yOn = a;
      });
    }
  }

  Future<String?> _askText(String title, String initial, {String? hint}) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(t('save'))),
        ],
      ),
    );
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker()
          .pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 92);
      if (x == null) return;
      final dir = await getApplicationDocumentsDirectory();
      final dest = File(
          '${dir.path}/wallpaper_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await File(x.path).copy(dest.path);
      final old = launcher.s.wallpaperPath;
      launcher.update((p) {
        p.wallpaper = 'image';
        p.wallpaperPath = dest.path;
      });
      if (old != null && old != dest.path) {
        final f = File(old);
        if (await f.exists()) await f.delete();
      }
    } catch (e) {
      if (mounted) toast(context, t('photoFailed'));
    }
  }

  Future<void> _import() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('importBackup')),
        content: Text(t('importExplain')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(t('import'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = text.trim().startsWith('{') && launcher.importJson(text);
    toast(context, done ? t('importDone') : t('importFailed'));
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 6),
        child: Text(title.toUpperCase(),
            style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 12,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700)),
      );

  Widget _chips<T>(List<T> values, T current, String Function(T) label,
      void Function(T) onPick) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label(v)),
            selected: v == current,
            onSelected: (_) => onPick(v),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LauncherBuilder(builder: (context) {
      final s = launcher.s;
      return Scaffold(
        appBar: AppBar(title: Text(t('nmtSettings'))),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            // ---------- Experience ----------
            _section(t('experience')),
            _chips<LauncherMode>(LauncherMode.values, s.mode ?? LauncherMode.phone,
                modeLabel, (m) => launcher.update((p) => p.mode = m)),
            ListTile(
              leading: Icon(_isDefault ? Icons.check_circle : Icons.home_outlined,
                  color: _isDefault ? Colors.green : null),
              title: Text(t('defaultLauncher')),
              subtitle: Text(_isDefault ? t('isDefault') : t('notDefault')),
              onTap: Native.openHomeSettings,
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(t('yourName')),
              subtitle: Text(s.userName.isEmpty ? '—' : s.userName),
              onTap: () async {
                final v = await _askText(t('yourName'), s.userName);
                if (v != null) launcher.update((p) => p.userName = v.trim());
              },
            ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(t('language')),
              subtitle: Text(s.lang == 'rw' ? 'Kinyarwanda' : 'English'),
            ),
            _chips<String>(const ['en', 'rw'], s.lang,
                (v) => v == 'rw' ? 'Kinyarwanda' : 'English',
                (v) => launcher.update((p) => p.lang = v)),

            // ---------- Appearance ----------
            _section(t('appearance')),
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: Text(t('darkMode')),
              value: s.dark,
              onChanged: (v) => launcher.update((p) => p.dark = v),
            ),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: Text(t('accentColor')),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < accentColors.length; i++)
                  GestureDetector(
                    onTap: () => launcher.update((p) => p.accent = i),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accentColors[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: s.accent == i
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: s.accent == i
                          ? const Icon(Icons.check, color: Colors.white, size: 20)
                          : null,
                    ),
                  ),
              ]),
            ),
            ListTile(
              leading: const Icon(Icons.wallpaper_outlined),
              title: Text(t('wallpaper')),
            ),
            _chips<String>(const ['theme', 'system', 'image'], s.wallpaper, (v) {
              switch (v) {
                case 'system':
                  return t('wpSystem');
                case 'image':
                  return t('wpPhoto');
                default:
                  return t('wpTheme');
              }
            }, (v) {
              if (v == 'image') {
                _pickPhoto();
              } else {
                launcher.update((p) => p.wallpaper = v);
              }
            }),
            ListTile(
              leading: const Icon(Icons.font_download_outlined),
              title: Text(t('font')),
            ),
            _chips<String>(const ['default', 'serif', 'mono'], s.font, (v) {
              switch (v) {
                case 'serif':
                  return 'Serif';
                case 'mono':
                  return 'Mono';
                default:
                  return t('fontDefault');
              }
            }, (v) => launcher.update((p) => p.font = v)),
            ListTile(
              leading: const Icon(Icons.smartphone),
              title: Text(t('phoneStyle')),
            ),
            _chips<String>(const ['icons', 'minimal'], s.phoneStyle,
                (v) => v == 'minimal' ? t('styleMinimal') : t('styleIcons'),
                (v) => launcher.update((p) => p.phoneStyle = v)),
            ListTile(
              leading: const Icon(Icons.grid_view),
              title: Text('${t('gridColumns')}: ${s.columns}'),
              subtitle: Slider(
                value: s.columns.toDouble(),
                min: 3,
                max: 6,
                divisions: 3,
                label: '${s.columns}',
                onChanged: (v) => launcher.update((p) => p.columns = v.round()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_size_select_small),
              title: Text('${t('iconSize')}: ${s.iconSize.round()}'),
              subtitle: Slider(
                value: s.iconSize,
                min: 36,
                max: 72,
                divisions: 9,
                label: '${s.iconSize.round()}',
                onChanged: (v) => launcher.update((p) => p.iconSize = v),
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.auto_awesome_outlined),
              title: Text(t('showSuggestions')),
              subtitle: Text(t('showSuggestionsSub')),
              value: s.suggestions,
              onChanged: (v) => launcher.update((p) => p.suggestions = v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.sticky_note_2_outlined),
              title: Text(t('stickyOnDesktop')),
              value: s.stickyNote,
              onChanged: (v) => launcher.update((p) => p.stickyNote = v),
            ),

            // ---------- Gestures ----------
            _section(t('gestures')),
            SwitchListTile(
              secondary: const Icon(Icons.swipe_down_outlined),
              title: Text(t('swipeDown')),
              value: s.swipeDownNotifications,
              onChanged: (v) =>
                  launcher.update((p) => p.swipeDownNotifications = v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.touch_app_outlined),
              title: Text(t('doubleTapLock')),
              subtitle: Text(_a11yOn ? t('a11yOn') : t('a11yOff')),
              value: s.doubleTapLock,
              onChanged: (v) => launcher.update((p) => p.doubleTapLock = v),
            ),
            if (!_a11yOn)
              ListTile(
                leading: const Icon(Icons.accessibility_new),
                title: Text(t('enableLockTitle')),
                subtitle: Text(t('a11yHow')),
                onTap: () => Native.openSettings(
                    'android.settings.ACCESSIBILITY_SETTINGS'),
              ),

            // ---------- Privacy ----------
            _section(t('privacy')),
            ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: Text(s.pinHash == null ? t('createPin') : t('changePin')),
              onTap: () async {
                if (s.pinHash == null) {
                  await showPinSetup(context);
                } else if (await unlock(context) && context.mounted) {
                  await showPinSetup(context, change: true);
                }
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint),
              title: Text(t('useFingerprint')),
              value: s.useBiometric,
              onChanged: (v) => launcher.update((p) => p.useBiometric = v),
            ),
            ListTile(
              leading: const Icon(Icons.visibility_off_outlined),
              title: Text(t('hiddenApps')),
              subtitle: Text('${s.hidden.length} · ${t('vaultSub')}'),
              onTap: () => openVault(context),
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(t('lockedApps')),
              subtitle: Text('${s.locked.length} · ${t('lockedSub')}'),
            ),

            // ---------- Wellbeing ----------
            _section(t('wellbeing')),
            ListTile(
              leading: const Icon(Icons.hourglass_bottom),
              title: Text(t('screenTime')),
              onTap: () => openScreenTime(context),
            ),
            ListTile(
              leading: const Icon(Icons.center_focus_strong),
              title: Text(t('focusMode')),
              subtitle: Text(launcher.focusActive ? t('focusOn') : t('focusOff')),
              onTap: () => openFocus(context),
            ),

            // ---------- Updates ----------
            _section(t('updates')),
            ValueListenableBuilder<UpdateInfo?>(
              valueListenable: Updater.available,
              builder: (context, info, _) => ListTile(
                leading: const Icon(Icons.system_update),
                title: Text(t('updates')),
                subtitle: Text(info != null
                    ? '${t('updateAvailable')} · ${info.tag}'
                    : t('checkUpdates')),
                trailing: info != null
                    ? const Icon(Icons.brightness_1, color: Colors.green, size: 12)
                    : null,
                onTap: () => openUpdate(context),
              ),
            ),

            // ---------- Connect to PC ----------
            _section(t('connectTitle')),
            ListTile(
              leading: const Icon(Icons.computer),
              title: Text(t('connectToPc')),
              subtitle: Text(t('connectSettingsSub')),
              onTap: () => openConnect(context),
            ),

            // ---------- Widgets ----------
            _section(t('widgets')),
            ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: Text(t('weatherCity')),
              subtitle: Text(s.city),
              onTap: () async {
                final v = await _askText(t('weatherCity'), s.city, hint: 'Kigali');
                if (v == null || v.trim().isEmpty) return;
                final ok = await launcher.setCity(v.trim());
                if (!ok && mounted) toast(this.context, t('cityNotFound'));
              },
            ),
            ListTile(
              leading: const Icon(Icons.dialpad),
              title: Text(t('quickCodes')),
              subtitle: Text(s.ussd.map((e) => '${e.label} ${e.code}').join(' · ')),
              onTap: () => showUssdManager(context),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text('${t('todo')} & ${t('notes')}'),
              onTap: () => showNotesSheet(context),
            ),

            // ---------- Backup ----------
            _section(t('backup')),
            ListTile(
              leading: const Icon(Icons.upload_outlined),
              title: Text(t('exportBackup')),
              subtitle: Text(t('exportSub')),
              onTap: () {
                Clipboard.setData(ClipboardData(text: launcher.exportJson()));
                toast(context, t('copied'));
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Text(t('importBackup')),
              subtitle: Text(t('importSub')),
              onTap: _import,
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: Text(t('reloadApps')),
              subtitle: Text('${launcher.apps.length} ${t('apps')}'),
              onTap: () => launcher.loadApps(),
            ),

            // ---------- About ----------
            _section(t('about')),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('NMT Launcher 1.0.0'),
              subtitle: Text('Phone · Windows · Linux — one launcher for Android'),
            ),
          ],
        ),
      );
    });
  }
}
