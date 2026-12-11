import 'package:flutter/material.dart';

import '../../core/calc.dart';
import '../../core/connect_server.dart';
import '../../core/i18n.dart';
import '../../core/models.dart';
import '../../core/native.dart';
import '../../core/state.dart';
import '../../widgets/app_actions.dart';
import '../../widgets/common.dart';
import '../../widgets/extras.dart';
import '../routes.dart';

const _green = Color(0xFF4ADE80);
const _blue = Color(0xFF60A5FA);
const _white = Color(0xFFE5E7EB);
const _grey = Color(0xFF9CA3AF);
const _red = Color(0xFFF87171);
const _yellow = Color(0xFFFACC15);

class TermLine {
  final String text;
  final Color color;
  final bool prompt;
  const TermLine(this.text, [this.color = _white, this.prompt = false]);
}

const _commands = <String, String>{
  'help': 'show this list',
  'ls': 'list apps (ls whats → filter)',
  'open': 'open an app → open whatsapp',
  'search': 'search the web → search kigali news',
  'calc': 'calculator → calc 15000*12 (or just type 2+2)',
  'neofetch': 'show device info',
  'battery': 'battery level',
  'weather': 'current weather',
  'date': 'date and time',
  'todo': 'todo | todo add <task> | todo done <n> | todo rm <n>',
  'note': 'show note | note <text> to add a line',
  'momo': 'list quick codes | momo <name> to dial',
  'dial': 'dial a number or USSD → dial *182#',
  'focus': 'focus 25 | focus stop',
  'mode': 'switch mode → mode phone | mode windows',
  'theme': 'theme dark | theme light',
  'lang': 'lang en | lang rw',
  'settings': 'NMT settings (also: screentime, vault, notes)',
  'connect': 'access this phone from your PC (connect | connect stop)',
  'update': 'check GitHub for a new version and install it',
  'wifi': 'Wi‑Fi settings (also: bluetooth, display)',
  'lock': 'lock the screen',
  'info': 'app info → info chrome',
  'uninstall': 'uninstall an app → uninstall someapp',
  'history': 'commands you typed',
  'whoami': 'your user name',
  'uname': 'system name',
  'echo': 'print text',
  'clear': 'clear the screen',
  'exit': 'close the terminal',
};

class LinuxTerminal extends StatefulWidget {
  final VoidCallback onClose;
  const LinuxTerminal({super.key, required this.onClose});

  @override
  State<LinuxTerminal> createState() => _LinuxTerminalState();
}

class _LinuxTerminalState extends State<LinuxTerminal> {
  final _lines = <TermLine>[];
  final _history = <String>[];
  int _histPos = -1;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  String get _user {
    final n = launcher.s.userName.trim().toLowerCase().replaceAll(' ', '');
    return n.isEmpty ? 'user' : n;
  }

  String get _prompt => '$_user@nmt:~\$ ';

  @override
  void initState() {
    super.initState();
    _print('NMT Linux mode — nmtsh 1.0', _green);
    _print("Type 'help' to see commands. Try: neofetch, ls, open <app>", _grey);
    _print('');
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _print(String text, [Color color = _white]) {
    _lines.add(TermLine(text, color));
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  List<AppInfo> _matchApps(String q) {
    final query = q.trim().toLowerCase();
    if (query.isEmpty) return [];
    final apps = launcher.visibleApps;
    final exact = apps.where((a) => a.name.toLowerCase() == query).toList();
    if (exact.isNotEmpty) return exact;
    final starts =
        apps.where((a) => a.name.toLowerCase().startsWith(query)).toList();
    if (starts.isNotEmpty) return starts;
    return apps
        .where((a) =>
            a.name.toLowerCase().contains(query) ||
            a.package.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _submit(String raw) async {
    final input = raw.trim();
    setState(() {
      _lines.add(TermLine('$_prompt$input', _white, true));
    });
    _input.clear();
    if (input.isNotEmpty) {
      _history.add(input);
      _histPos = -1;
      await _run(input);
    }
    if (mounted) {
      setState(() {});
      _scrollDown();
      _focus.requestFocus();
    }
  }

  Future<void> _run(String input) async {
    final parts = input.split(RegExp(r'\s+'));
    final cmd = parts.first.toLowerCase();
    final arg = parts.length > 1 ? input.substring(input.indexOf(' ') + 1).trim() : '';
    final s = launcher.s;

    switch (cmd) {
      case 'help':
      case '?':
        _print('Available commands:', _yellow);
        _commands.forEach((k, v) => _print('  ${k.padRight(10)} $v', _grey));
        return;
      case 'clear':
      case 'cls':
        _lines.clear();
        return;
      case 'ls':
      case 'apps':
        final list = launcher.visibleApps
            .where((a) => arg.isEmpty || arg == '-l' || a.name.toLowerCase().contains(arg.toLowerCase()))
            .toList();
        for (final a in list) {
          _print(arg == '-l' ? '${a.name.padRight(22)} ${a.package}' : a.name,
              launcher.isLocked(a) ? _yellow : _blue);
        }
        _print('${list.length} apps', _grey);
        return;
      case 'open':
      case 'run':
      case 'start':
        if (arg.isEmpty) {
          _print('usage: open <app name>', _red);
          return;
        }
        final matches = _matchApps(arg);
        if (matches.isEmpty) {
          _print("open: no app called '$arg'", _red);
        } else if (matches.length > 1 &&
            matches.first.name.toLowerCase() != arg.toLowerCase()) {
          _print('Did you mean:', _yellow);
          for (final a in matches.take(8)) {
            _print('  ${a.name}', _blue);
          }
        } else {
          _print('Opening ${matches.first.name}…', _green);
          await openApp(context, matches.first);
        }
        return;
      case 'search':
      case 'google':
        if (arg.isEmpty) {
          _print('usage: search <words>', _red);
        } else {
          _print('Searching the web for "$arg"…', _green);
          await Native.webSearch(arg);
        }
        return;
      case 'calc':
        final result = Calc.tryEval(arg);
        _print(result == null ? 'calc: cannot read "$arg"' : Calc.format(result),
            result == null ? _red : _green);
        return;
      case 'date':
        final now = DateTime.now();
        _print('${longDate(now)}  ${hhmm(now)}:${two(now.second)}');
        return;
      case 'time':
        _print(hhmm(DateTime.now()));
        return;
      case 'whoami':
        _print(_user);
        return;
      case 'hostname':
        _print('nmt');
        return;
      case 'pwd':
        _print('/home/$_user');
        return;
      case 'cd':
        _print('cd: you are already home 🏠', _grey);
        return;
      case 'echo':
        _print(arg);
        return;
      case 'history':
        for (var i = 0; i < _history.length; i++) {
          _print('${(i + 1).toString().padLeft(4)}  ${_history[i]}', _grey);
        }
        return;
      case 'uname':
        final info = await Native.deviceInfo();
        _print(arg == '-a'
            ? 'NMT-Linux nmt android-${info['android']} API${info['sdk']} ${info['cpu']} GNU/Android'
            : 'NMT-Linux');
        return;
      case 'neofetch':
      case 'fastfetch':
        await _neofetch();
        return;
      case 'battery':
        final b = await Native.battery();
        _print('Battery: ${b['level']}%${b['charging'] == true ? ' (charging)' : ''}', _green);
        return;
      case 'weather':
        await launcher.refreshWeather();
        final w = launcher.weather;
        _print(w == null
            ? 'weather: offline'
            : '${w.city}: ${w.tempText} ${w.description}'
                '${w.max != null ? '  (max ${w.max!.round()}° / min ${w.min?.round()}°)' : ''}');
        return;
      case 'todo':
        _todo(arg);
        return;
      case 'note':
        if (arg.isEmpty) {
          _print(s.note.trim().isEmpty ? '(note is empty)' : s.note, _white);
        } else {
          launcher.update((p) => p.note = p.note.trim().isEmpty ? arg : '${p.note}\n$arg');
          _print('note saved ✓', _green);
        }
        return;
      case 'momo':
      case 'ussd':
        if (arg.isEmpty) {
          for (var i = 0; i < s.ussd.length; i++) {
            _print('  ${i + 1}. ${s.ussd[i].label.padRight(12)} ${s.ussd[i].code}', _yellow);
          }
          _print("type 'momo <name>' or 'dial <code>'", _grey);
        } else {
          UssdCode? hit;
          for (final c in s.ussd) {
            if (c.label.toLowerCase() == arg.toLowerCase() || c.code == arg) hit = c;
          }
          final idx = int.tryParse(arg);
          if (hit == null && idx != null && idx >= 1 && idx <= s.ussd.length) {
            hit = s.ussd[idx - 1];
          }
          if (hit == null) {
            _print('momo: no code "$arg"', _red);
          } else {
            _print('Dialling ${hit.code}…', _green);
            await Native.dial(hit.code);
          }
        }
        return;
      case 'dial':
      case 'call':
        if (arg.isEmpty) {
          _print('usage: dial <number or code>', _red);
        } else {
          _print('Dialling $arg…', _green);
          await Native.dial(arg);
        }
        return;
      case 'focus':
        if (arg == 'stop' || arg == 'off') {
          launcher.stopFocus();
          _print('Focus mode stopped', _green);
        } else if (int.tryParse(arg) != null) {
          if (s.focusApps.isEmpty) {
            _print('No focus apps chosen yet — opening Focus settings…', _yellow);
            openFocus(context);
          } else {
            launcher.startFocus(int.parse(arg), s.focusApps);
            _print('Focus on for $arg min. ${s.focusApps.length} apps blocked.', _green);
          }
        } else {
          _print(launcher.focusActive
              ? 'Focus is ON until ${hhmm(DateTime.fromMillisecondsSinceEpoch(s.focusUntil!))}'
              : 'Focus is off. Use: focus 25', _grey);
        }
        return;
      case 'mode':
        final newMode = modeFromName(arg.toLowerCase());
        if (newMode == null) {
          _print('usage: mode phone | windows | linux', _red);
        } else {
          launcher.update((p) => p.mode = newMode);
        }
        return;
      case 'theme':
        if (arg == 'dark' || arg == 'light') {
          launcher.update((p) => p.dark = arg == 'dark');
          _print('theme → $arg', _green);
        } else {
          _print('usage: theme dark | theme light', _red);
        }
        return;
      case 'lang':
        if (arg == 'en' || arg == 'rw') {
          launcher.update((p) => p.lang = arg);
          _print('language → $arg', _green);
        } else {
          _print('usage: lang en | lang rw', _red);
        }
        return;
      case 'settings':
        openNmtSettings(context);
        return;
      case 'update':
      case 'upgrade':
        _print('Opening updates…', _green);
        openUpdate(context);
        return;
      case 'connect':
      case 'pc':
        if (arg == 'stop' || arg == 'off') {
          await connect.stop();
          _print('NMT Connect stopped', _green);
        } else if (connect.running) {
          _print('NMT Connect is ON', _green);
          _print('  URL: ${connect.url.isEmpty ? "(no Wi-Fi)" : connect.url}', _white);
          _print('  PIN: ${connect.pin}', _yellow);
          _print("  open that URL in your PC browser. 'connect stop' to turn off.", _grey);
        } else {
          _print('Starting NMT Connect…', _green);
          final ok = await connect.start();
          if (ok) {
            _print('  URL: ${connect.url.isEmpty ? "(no Wi-Fi)" : connect.url}', _white);
            _print('  PIN: ${connect.pin}', _yellow);
            _print('  open that URL in your PC browser.', _grey);
          } else {
            _print('  could not start the server', _red);
          }
          openConnect(context);
        }
        return;
      case 'screentime':
        openScreenTime(context);
        return;
      case 'vault':
        await openVault(context);
        return;
      case 'notes':
        showNotesSheet(context);
        return;
      case 'wifi':
        await Native.openSettings('android.settings.WIFI_SETTINGS');
        return;
      case 'bluetooth':
        await Native.openSettings('android.settings.BLUETOOTH_SETTINGS');
        return;
      case 'display':
        await Native.openSettings('android.settings.DISPLAY_SETTINGS');
        return;
      case 'lock':
        await lockPhone(context);
        return;
      case 'info':
      case 'uninstall':
        final targets = _matchApps(arg);
        if (arg.isEmpty || targets.isEmpty) {
          _print('$cmd: app not found', _red);
        } else if (cmd == 'info') {
          await Native.appInfo(targets.first.package);
        } else {
          await Native.uninstall(targets.first.package);
        }
        return;
      case 'sudo':
        _print('[sudo] password for $_user: ********', _grey);
        _print('$_user is not in the sudoers file. This incident will be reported. 😄', _red);
        return;
      case 'reboot':
      case 'shutdown':
      case 'poweroff':
        _print('$cmd: permission denied (use the power button)', _red);
        return;
      case 'exit':
        widget.onClose();
        return;
    }

    final value = Calc.tryEval(input);
    if (value != null) {
      _print(Calc.format(value), _green);
      return;
    }
    _print("$cmd: command not found. Type 'help'.", _red);
  }

  void _todo(String arg) {
    final todos = launcher.s.todos;
    final parts = arg.split(RegExp(r'\s+'));
    final sub = parts.first.toLowerCase();
    final rest = arg.length > sub.length ? arg.substring(sub.length).trim() : '';
    if (arg.isEmpty || sub == 'ls' || sub == 'list') {
      if (todos.isEmpty) _print('(no tasks) — todo add <task>', _grey);
      for (var i = 0; i < todos.length; i++) {
        _print('  ${i + 1}. [${todos[i].done ? 'x' : ' '}] ${todos[i].text}',
            todos[i].done ? _grey : _white);
      }
      return;
    }
    if (sub == 'add' && rest.isNotEmpty) {
      launcher.update((p) => p.todos.add(TodoItem(rest)));
      _print('added ✓', _green);
      return;
    }
    if (sub == 'clear') {
      launcher.update((p) => p.todos.removeWhere((e) => e.done));
      _print('removed finished tasks ✓', _green);
      return;
    }
    final n = int.tryParse(rest);
    if ((sub == 'done' || sub == 'rm') && n != null && n >= 1 && n <= todos.length) {
      if (sub == 'done') {
        launcher.update((p) => p.todos[n - 1].done = true);
        _print('done ✓', _green);
      } else {
        launcher.update((p) => p.todos.removeAt(n - 1));
        _print('removed ✓', _green);
      }
      return;
    }
    _print('usage: todo | todo add <task> | todo done <n> | todo rm <n> | todo clear', _red);
  }

  Future<void> _neofetch() async {
    final info = await Native.deviceInfo();
    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final logo = <String>[
      r' _   _ __  __ _____ ',
      r'| \ | |  \/  |_   _|',
      r'|  \| | |\/| | | |  ',
      r'| |\  | |  | | | |  ',
      r'|_| \_|_|  |_| |_|  ',
    ];
    for (final l in logo) {
      _print(l, accent);
    }
    _print('');
    final used = ((info['totalRam'] as num?) ?? 0) - ((info['availRam'] as num?) ?? 0);
    final rows = <List<String>>[
      ['', '$_user@nmt'],
      ['', '-' * ('$_user@nmt'.length)],
      ['OS', 'NMT Linux mode on Android ${info['android']}'],
      ['Host', '${info['manufacturer']} ${info['model']}'],
      ['Kernel', 'android API ${info['sdk']}'],
      ['Uptime', formatUptime(info['uptime'] as num?)],
      ['Packages', '${launcher.apps.length} (apps)'],
      ['Shell', 'nmtsh 1.0'],
      ['Resolution', '${(size.width * dpr).round()}x${(size.height * dpr).round()}'],
      ['Theme', launcher.s.dark ? 'NMT Dark' : 'NMT Light'],
      ['CPU', '${info['cpu']} (${info['cores']})'],
      ['Memory', '${formatBytes(used)} / ${formatBytes(info['totalRam'] as num?)}'],
      ['Disk', '${formatBytes(info['freeStorage'] as num?)} free'],
      ['Battery', '${info['battery']}%${info['charging'] == true ? ' ⚡' : ''}'],
    ];
    for (final r in rows) {
      if (r[0].isEmpty) {
        _print(r[1], _green);
      } else {
        _print('${'${r[0]}:'.padRight(12)}${r[1]}', _white);
      }
    }
  }

  void _historyStep(int dir) {
    if (_history.isEmpty) return;
    if (_histPos == -1) {
      _histPos = dir < 0 ? _history.length - 1 : -1;
    } else {
      _histPos += dir;
    }
    if (_histPos < 0 || _histPos >= _history.length) {
      _histPos = -1;
      _input.clear();
    } else {
      _input.text = _history[_histPos];
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    }
  }

  void _complete() {
    final text = _input.text;
    final parts = text.split(' ');
    if (parts.length == 1) {
      final hits = _commands.keys.where((c) => c.startsWith(parts[0])).toList();
      if (hits.length == 1) {
        _input.text = '${hits.first} ';
      } else if (hits.length > 1) {
        setState(() => _print(hits.join('  '), _grey));
        _scrollDown();
      }
    } else {
      final cmd = parts.first;
      final rest = parts.sublist(1).join(' ');
      final apps = _matchApps(rest);
      if (apps.length == 1) {
        _input.text = '$cmd ${apps.first.name.toLowerCase()}';
      } else if (apps.length > 1) {
        setState(() => _print(apps.take(10).map((a) => a.name).join('  '), _grey));
        _scrollDown();
      }
    }
    _input.selection = TextSelection.collapsed(offset: _input.text.length);
  }

  @override
  Widget build(BuildContext context) {
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.35);
    return Container(
      color: const Color(0xF20C0C0F),
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _focus.requestFocus(),
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                itemCount: _lines.length + 1,
                itemBuilder: (context, i) {
                  if (i == _lines.length) {
                    return Row(
                      children: [
                        Text('$_user@nmt', style: mono.copyWith(color: _green, fontWeight: FontWeight.bold)),
                        Text(':', style: mono.copyWith(color: _white)),
                        Text('~', style: mono.copyWith(color: _blue, fontWeight: FontWeight.bold)),
                        Text('\$ ', style: mono.copyWith(color: _white)),
                        Expanded(
                          child: TextField(
                            controller: _input,
                            focusNode: _focus,
                            autofocus: false,
                            autocorrect: false,
                            enableSuggestions: false,
                            cursorColor: _green,
                            style: mono.copyWith(color: _white),
                            textInputAction: TextInputAction.send,
                            onSubmitted: _submit,
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  final l = _lines[i];
                  if (l.prompt) {
                    final cmd = l.text.substring(_prompt.length.clamp(0, l.text.length).toInt());
                    return Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$_user@nmt', style: mono.copyWith(color: _green, fontWeight: FontWeight.bold)),
                        TextSpan(text: ':', style: mono.copyWith(color: _white)),
                        TextSpan(text: '~', style: mono.copyWith(color: _blue, fontWeight: FontWeight.bold)),
                        TextSpan(text: '\$ $cmd', style: mono.copyWith(color: _white)),
                      ]),
                    );
                  }
                  return SelectableText(l.text, style: mono.copyWith(color: l.color));
                },
              ),
            ),
          ),
          Container(
            color: const Color(0xFF16161C),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _Key('Tab', _complete),
                _Key('↑', () => _historyStep(-1)),
                _Key('↓', () => _historyStep(1)),
                _Key('help', () => _submit('help')),
                _Key('ls', () => _submit('ls')),
                _Key('neofetch', () => _submit('neofetch')),
                _Key('clear', () => _submit('clear')),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _Key(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Material(
        color: const Color(0xFF26262E),
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Text(label,
                style: const TextStyle(
                    color: _white, fontFamily: 'monospace', fontSize: 12)),
          ),
        ),
      ),
    );
  }
}
