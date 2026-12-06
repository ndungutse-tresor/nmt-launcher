import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import '../widgets/common.dart';

/// First screen: choose Phone, Windows or Linux.
class ModePickerScreen extends StatefulWidget {
  const ModePickerScreen({super.key});

  @override
  State<ModePickerScreen> createState() => _ModePickerScreenState();
}

class _ModePickerScreenState extends State<ModePickerScreen> {
  LauncherMode _selected = LauncherMode.phone;
  final _name = TextEditingController(text: launcher.s.userName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _start() {
    launcher.update((p) {
      p.userName = _name.text.trim();
      p.mode = _selected;
    });
    Native.isDefaultLauncher().then((isDefault) {
      if (!isDefault) Native.openHomeSettings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D17),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth > 700;
          final cards = [
            for (final m in LauncherMode.values)
              _ModeCard(
                mode: m,
                selected: _selected == m,
                onTap: () => setState(() => _selected = m),
              ),
          ];
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const NmtLogo(size: 44),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('NMT Launcher',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800)),
                  ),
                  _LangToggle(onChanged: () => setState(() {})),
                ]),
                const SizedBox(height: 8),
                Text(t('chooseExperience'),
                    style: const TextStyle(color: Colors.white70, fontSize: 15)),
                const SizedBox(height: 20),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final c in cards)
                        Expanded(
                            child: Padding(
                                padding: const EdgeInsets.all(6), child: c)),
                    ],
                  )
                else
                  for (final c in cards)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 14), child: c),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  style: const TextStyle(color: Colors.white),
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: t('yourName'),
                    labelStyle: const TextStyle(color: Colors.white70),
                    prefixIcon:
                        const Icon(Icons.person_outline, color: Colors.white70),
                    filled: true,
                    fillColor: fade(Colors.white, 0.06),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: cs.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _start,
                    icon: const Icon(Icons.rocket_launch_outlined),
                    label: Text(
                        '${t('startWith')} ${_label(_selected)}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(t('changeLater'),
                      style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

String _label(LauncherMode m) => switch (m) {
      LauncherMode.phone => t('modePhone'),
      LauncherMode.windows => t('modeWindows'),
      LauncherMode.linux => t('modeLinux'),
    };

class _LangToggle extends StatelessWidget {
  final VoidCallback onChanged;
  const _LangToggle({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final rw = launcher.s.lang == 'rw';
    return TextButton.icon(
      onPressed: () {
        launcher.update((p) => p.lang = rw ? 'en' : 'rw');
        onChanged();
      },
      icon: const Icon(Icons.translate, color: Colors.white70, size: 18),
      label: Text(rw ? 'Kinyarwanda' : 'English',
          style: const TextStyle(color: Colors.white70)),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final LauncherMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ModeCard(
      {required this.mode, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = switch (mode) {
      LauncherMode.phone => const Color(0xFF7C4DFF),
      LauncherMode.windows => const Color(0xFF2F7CF6),
      LauncherMode.linux => const Color(0xFF22C55E),
    };
    final desc = switch (mode) {
      LauncherMode.phone => t('modePhoneDesc'),
      LauncherMode.windows => t('modeWindowsDesc'),
      LauncherMode.linux => t('modeLinuxDesc'),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: fade(Colors.white, selected ? 0.1 : 0.04),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
            color: selected ? color : fade(Colors.white, 0.08), width: 2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: 130,
                    width: double.infinity,
                    child: _Preview(mode: mode, color: color),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Text(_label(mode),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    color: selected ? color : Colors.white38,
                  ),
                ]),
                const SizedBox(height: 4),
                Text(desc,
                    style: const TextStyle(color: Colors.white60, fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiny drawn preview of each mode.
class _Preview extends StatelessWidget {
  final LauncherMode mode;
  final Color color;
  const _Preview({required this.mode, required this.color});

  Widget _dot(Color c, [double s = 14]) => Container(
        width: s,
        height: s,
        decoration:
            BoxDecoration(color: c, borderRadius: BorderRadius.circular(s * 0.3)),
      );

  @override
  Widget build(BuildContext context) {
    switch (mode) {
      case LauncherMode.phone:
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color, const Color(0xFF0B0D17)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            const Text('12:45',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w300)),
            const SizedBox(height: 8),
            Container(
                height: 12,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(8))),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _dot(Colors.greenAccent),
                _dot(Colors.amber),
                _dot(Colors.lightBlueAccent),
                _dot(Colors.pinkAccent),
              ],
            ),
          ]),
        );
      case LauncherMode.windows:
        return Container(
          color: const Color(0xFF0B2A5B),
          child: Column(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Column(children: [
                    _dot(Colors.amber),
                    const SizedBox(height: 8),
                    _dot(Colors.lightBlueAccent),
                    const SizedBox(height: 8),
                    _dot(Colors.greenAccent),
                  ]),
                ),
              ),
            ),
            Container(
              height: 26,
              color: Colors.black54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _dot(color, 12),
                  const SizedBox(width: 6),
                  _dot(Colors.white54, 12),
                  const SizedBox(width: 6),
                  _dot(Colors.amber, 12),
                  const SizedBox(width: 6),
                  _dot(Colors.greenAccent, 12),
                ],
              ),
            ),
          ]),
        );
      case LauncherMode.linux:
        return Container(
          color: const Color(0xFF0D1117),
          child: Column(children: [
            Container(
              height: 16,
              color: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: const Row(children: [
                Text('Activities',
                    style: TextStyle(color: Colors.white, fontSize: 9)),
                Spacer(),
                Text('12:45', style: TextStyle(color: Colors.white, fontSize: 9)),
                Spacer(),
                Icon(Icons.power_settings_new, size: 10, color: Colors.white),
              ]),
            ),
            Expanded(
              child: Row(children: [
                Container(
                  width: 26,
                  color: Colors.black38,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _dot(Colors.orange, 12),
                      const SizedBox(height: 6),
                      _dot(color, 12),
                      const SizedBox(height: 6),
                      _dot(Colors.lightBlueAccent, 12),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('user@nmt:~\$ neofetch',
                        style: TextStyle(
                            color: color, fontSize: 9, fontFamily: 'monospace')),
                  ),
                ),
              ]),
            ),
          ]),
        );
    }
  }
}

/// NMT logo mark (original design).
class NmtLogo extends StatelessWidget {
  final double size;
  const NmtLogo({super.key, this.size = 36});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: const LinearGradient(
          colors: [Color(0xFF7C4DFF), Color(0xFF2F7CF6), Color(0xFF22C55E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text('N',
          style: TextStyle(
              color: Colors.white,
              fontSize: size * 0.55,
              fontWeight: FontWeight.w900)),
    );
  }
}
