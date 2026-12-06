import 'dart:async';

import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/state.dart';
import '../widgets/auth.dart';
import '../widgets/common.dart';

/// Focus mode: hide & block distracting apps for a while.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  late Set<String> _picked;
  int _minutes = 25;

  @override
  void initState() {
    super.initState();
    _picked = {...launcher.s.focusApps};
  }

  @override
  Widget build(BuildContext context) {
    return LauncherBuilder(builder: (context) {
      final active = launcher.focusActive;
      final apps = launcher.apps.where((a) => !launcher.isHidden(a)).toList();
      return Scaffold(
        appBar: AppBar(title: Text(t('focusMode'))),
        body: active
            ? const Center(
                child: Padding(padding: EdgeInsets.all(24), child: FocusBanner(big: true)))
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(t('focusExplain')),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final m in const [15, 25, 45, 60, 90, 120])
                          ChoiceChip(
                            label: Text('$m min'),
                            selected: _minutes == m,
                            onSelected: (_) => setState(() => _minutes = m),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Text('${t('blockTheseApps')} (${_picked.length})',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: apps.length,
                      itemBuilder: (context, i) {
                        final a = apps[i];
                        return CheckboxListTile(
                          value: _picked.contains(a.package),
                          secondary: AppIcon(a, size: 34, badges: false),
                          title: Text(a.name),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _picked.add(a.package);
                            } else {
                              _picked.remove(a.package);
                            }
                          }),
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _picked.isEmpty
                              ? null
                              : () {
                                  launcher.startFocus(_minutes, {..._picked});
                                  toast(context, t('focusStarted'));
                                },
                          icon: const Icon(Icons.center_focus_strong),
                          label: Text('${t('startFocus')} · $_minutes min'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      );
    });
  }
}

/// Shows time left; ending early needs your PIN so you stay honest.
class FocusBanner extends StatefulWidget {
  final bool big;
  const FocusBanner({super.key, this.big = false});

  @override
  State<FocusBanner> createState() => _FocusBannerState();
}

class _FocusBannerState extends State<FocusBanner> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final until = launcher.s.focusUntil;
    if (until == null) return const SizedBox.shrink();
    final left = until - DateTime.now().millisecondsSinceEpoch;
    if (left <= 0) return const SizedBox.shrink();
    final text =
        '${t('focusOn')} · ${formatDuration(left)} ${t('left')} · ${launcher.s.focusApps.length} ${t('appsBlocked')}';
    return Glass(
      radius: 16,
      color: fade(const Color(0xFF16A34A), 0.85),
      padding: EdgeInsets.symmetric(
          horizontal: 14, vertical: widget.big ? 18 : 8),
      child: Row(children: [
        Icon(Icons.center_focus_strong,
            color: Colors.white, size: widget.big ? 28 : 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: widget.big ? 16 : 13,
                  fontWeight: FontWeight.w600)),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.white),
          onPressed: () async {
            if (await unlock(context, reason: t('endFocus'))) {
              launcher.stopFocus();
            }
          },
          child: Text(t('end')),
        ),
      ]),
    );
  }
}
