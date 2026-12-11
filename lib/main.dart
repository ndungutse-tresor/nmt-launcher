import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/models.dart';
import 'core/state.dart';
import 'core/updater.dart';
import 'screens/linux/linux_home.dart';
import 'screens/mode_picker.dart';
import 'screens/phone/phone_home.dart';
import 'screens/windows/windows_home.dart';
import 'widgets/common.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  ));
  await launcher.init();
  // Quietly check GitHub for a newer build (updates the Settings badge).
  Updater.checkQuietly();
  runApp(const NmtApp());
}

class NmtApp extends StatefulWidget {
  const NmtApp({super.key});

  @override
  State<NmtApp> createState() => _NmtAppState();
}

class _NmtAppState extends State<NmtApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    launcher.homeTick.addListener(_onHome);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    launcher.homeTick.removeListener(_onHome);
    super.dispose();
  }

  // Home button: close any open page/menu and go back to the desktop.
  void _onHome() {
    navKey.currentState?.popUntil((r) => r.isFirst);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) launcher.onResume();
  }

  ThemeData _theme(Brightness b) {
    final s = launcher.s;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorSchemeSeed: accentColors[s.accent],
      fontFamily: fontFamilyFor(s.font),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: launcher,
      builder: (context, _) {
        final s = launcher.s;
        return MaterialApp(
          navigatorKey: navKey,
          title: 'NMT Launcher',
          debugShowCheckedModeBanner: false,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: s.dark ? ThemeMode.dark : ThemeMode.light,
          home: const RootScreen(),
        );
      },
    );
  }
}

class RootScreen extends StatelessWidget {
  const RootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: launcher,
      builder: (context, _) {
        final mode = launcher.s.mode;
        Widget child;
        switch (mode) {
          case null:
            child = const ModePickerScreen();
            break;
          case LauncherMode.phone:
            child = const PhoneHome();
            break;
          case LauncherMode.windows:
            child = const WindowsHome();
            break;
          case LauncherMode.linux:
            child = const LinuxHome();
            break;
        }
        // A launcher must never close on Back.
        return PopScope(
          canPop: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: KeyedSubtree(key: ValueKey(mode), child: child),
          ),
        );
      },
    );
  }
}
