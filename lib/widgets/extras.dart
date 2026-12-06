import 'dart:async';

import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/models.dart';
import '../core/native.dart';
import '../core/state.dart';
import 'common.dart';

// ======================= Notes & To-do =======================

Future<void> showNotesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: const SizedBox(height: 520, child: NotesPanel()),
    ),
  ).whenComplete(launcher.save);
}

class NotesPanel extends StatefulWidget {
  const NotesPanel({super.key});

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  late final TextEditingController _note;
  final TextEditingController _todo = TextEditingController();

  @override
  void initState() {
    super.initState();
    _note = TextEditingController(text: launcher.s.note);
  }

  @override
  void dispose() {
    _note.dispose();
    _todo.dispose();
    super.dispose();
  }

  void _addTodo() {
    final text = _todo.text.trim();
    if (text.isEmpty) return;
    launcher.update((p) => p.todos.add(TodoItem(text)));
    _todo.clear();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(tabs: [
            Tab(icon: const Icon(Icons.check_circle_outline), text: t('todo')),
            Tab(icon: const Icon(Icons.sticky_note_2_outlined), text: t('notes')),
          ]),
          Expanded(
            child: TabBarView(children: [
              LauncherBuilder(builder: (context) {
                final todos = launcher.s.todos;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: TextField(
                        controller: _todo,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addTodo(),
                        decoration: InputDecoration(
                          hintText: t('addTask'),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                              onPressed: _addTodo, icon: const Icon(Icons.add)),
                        ),
                      ),
                    ),
                    Expanded(
                      child: todos.isEmpty
                          ? Center(child: Text(t('noTasks')))
                          : ListView.builder(
                              itemCount: todos.length,
                              itemBuilder: (c, i) {
                                final item = todos[i];
                                return CheckboxListTile(
                                  value: item.done,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  title: Text(
                                    item.text,
                                    style: TextStyle(
                                      decoration: item.done
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  secondary: IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () => launcher
                                        .update((p) => p.todos.removeAt(i)),
                                  ),
                                  onChanged: (v) => launcher
                                      .update((p) => item.done = v ?? false),
                                );
                              },
                            ),
                    ),
                  ],
                );
              }),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _note,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  onChanged: (v) {
                    launcher.s.note = v;
                    launcher.saveQuiet();
                  },
                  decoration: InputDecoration(
                    hintText: t('writeNote'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Small summary card (phone home screen).
class NotesCard extends StatelessWidget {
  final Color fg;
  const NotesCard({super.key, this.fg = Colors.white});

  @override
  Widget build(BuildContext context) {
    final open = launcher.s.todos.where((e) => !e.done).toList();
    return Glass(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: InkWell(
        onTap: () => showNotesSheet(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.check_circle_outline, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(t('todo'),
                  style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('${open.length}', style: TextStyle(color: fade(fg, 0.7))),
            ]),
            const SizedBox(height: 8),
            if (open.isEmpty)
              Text(t('tapToAddTask'), style: TextStyle(color: fade(fg, 0.7)))
            else
              for (final item in open.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('•  ${item.text}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg)),
                ),
          ],
        ),
      ),
    );
  }
}

// ======================= USSD / MoMo shortcuts =======================

class UssdChips extends StatelessWidget {
  final Color fg;
  final bool compact;
  const UssdChips({super.key, this.fg = Colors.white, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final codes = launcher.s.ussd;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in codes)
          Material(
            color: fade(const Color(0xFFFFCC00), 0.92),
            borderRadius: BorderRadius.circular(30),
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () => Native.dial(c.code),
              child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: compact ? 10 : 14, vertical: compact ? 6 : 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.dialpad, size: 16, color: Colors.black87),
                  const SizedBox(width: 6),
                  Text(c.label,
                      style: const TextStyle(
                          color: Colors.black87, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}

/// Manage USSD shortcuts (Settings).
Future<void> showUssdManager(BuildContext context) {
  final label = TextEditingController();
  final code = TextEditingController();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16),
      child: LauncherBuilder(builder: (context) {
        final list = launcher.s.ussd;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('quickCodes'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(t('quickCodesHelp'), style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            for (var i = 0; i < list.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dialpad),
                title: Text(list[i].label),
                subtitle: Text(list[i].code),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => launcher.update((p) => p.ussd.removeAt(i)),
                ),
              ),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: label,
                  decoration: InputDecoration(labelText: t('name')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: code,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: '*123#'),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle),
                onPressed: () {
                  if (label.text.trim().isEmpty || code.text.trim().isEmpty) {
                    return;
                  }
                  launcher.update((p) =>
                      p.ussd.add(UssdCode(label.text.trim(), code.text.trim())));
                  label.clear();
                  code.clear();
                },
              ),
            ]),
            const SizedBox(height: 20),
          ],
        );
      }),
    ),
  );
}

// ======================= Weather =======================

class WeatherChip extends StatelessWidget {
  final Color fg;
  final bool showCity;
  const WeatherChip({super.key, this.fg = Colors.white, this.showCity = true});

  @override
  Widget build(BuildContext context) {
    final w = launcher.weather;
    if (w == null) {
      return InkWell(
        onTap: () => launcher.refreshWeather(),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off_outlined, size: 16, color: fade(fg, 0.7)),
          const SizedBox(width: 6),
          Text(launcher.s.city, style: TextStyle(color: fade(fg, 0.7))),
        ]),
      );
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(w.icon, size: 18, color: fg),
      const SizedBox(width: 6),
      Text(
        showCity ? '${w.tempText}  ${w.description} · ${w.city}' : w.tempText,
        style: TextStyle(color: fg, fontWeight: FontWeight.w500),
      ),
    ]);
  }
}

// ======================= Battery =======================

class BatteryIndicator extends StatefulWidget {
  final Color fg;
  final bool showPercent;
  final double size;
  const BatteryIndicator(
      {super.key, this.fg = Colors.white, this.showPercent = true, this.size = 16});

  @override
  State<BatteryIndicator> createState() => _BatteryIndicatorState();
}

class _BatteryIndicatorState extends State<BatteryIndicator> {
  int _level = -1;
  bool _charging = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final b = await Native.battery();
    if (!mounted) return;
    setState(() {
      _level = (b['level'] as num?)?.toInt() ?? -1;
      _charging = b['charging'] == true;
    });
  }

  IconData get _icon {
    if (_charging) return Icons.battery_charging_full;
    if (_level < 0) return Icons.battery_unknown;
    if (_level > 90) return Icons.battery_full;
    if (_level > 60) return Icons.battery_5_bar;
    if (_level > 40) return Icons.battery_4_bar;
    if (_level > 20) return Icons.battery_2_bar;
    return Icons.battery_alert;
  }

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(_icon, size: widget.size, color: widget.fg),
      if (widget.showPercent && _level >= 0) ...[
        const SizedBox(width: 2),
        Text('$_level%',
            style: TextStyle(color: widget.fg, fontSize: widget.size * 0.75)),
      ],
    ]);
  }
}

// ======================= Device info =======================

String formatBytes(num? b) {
  if (b == null) return '?';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = b.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v >= 10 ? 0 : 1)} ${units[i]}';
}

String formatUptime(num? ms) {
  if (ms == null) return '?';
  final m = (ms / 60000).floor();
  final d = m ~/ 1440;
  final h = (m % 1440) ~/ 60;
  final mm = m % 60;
  if (d > 0) return '${d}d ${h}h ${mm}m';
  if (h > 0) return '${h}h ${mm}m';
  return '${mm}m';
}

Future<void> showDeviceInfo(BuildContext context) async {
  final info = await Native.deviceInfo();
  if (!context.mounted) return;
  String v(String k) => '${info[k] ?? '?'}';
  final rows = <List<String>>[
    [t('device'), '${v('manufacturer')} ${v('model')}'],
    ['Android', '${v('android')} (API ${v('sdk')})'],
    ['CPU', '${v('cpu')} · ${v('cores')} cores'],
    ['RAM', '${formatBytes(info['availRam'] as num?)} / ${formatBytes(info['totalRam'] as num?)} ${t('free')}'],
    [t('storage'), '${formatBytes(info['freeStorage'] as num?)} / ${formatBytes(info['totalStorage'] as num?)} ${t('free')}'],
    [t('battery'), '${v('battery')}%${info['charging'] == true ? ' ⚡' : ''}'],
    [t('uptime'), formatUptime(info['uptime'] as num?)],
    [t('apps'), '${launcher.apps.length}'],
  ];
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.memory_rounded),
      title: Text(t('myDevice')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(
                    width: 90,
                    child: Text(r[0],
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(child: Text(r[1])),
              ]),
            ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
      ],
    ),
  );
}
