import 'dart:typed_data';

enum LauncherMode { phone, windows, linux }

LauncherMode? modeFromName(String? name) {
  for (final m in LauncherMode.values) {
    if (m.name == name) return m;
  }
  return null;
}

class AppInfo {
  final String name;
  final String package;
  final Uint8List? icon;
  final bool system;

  const AppInfo({
    required this.name,
    required this.package,
    this.icon,
    this.system = false,
  });
}

class TodoItem {
  String text;
  bool done;

  TodoItem(this.text, {this.done = false});

  Map<String, dynamic> toJson() => {'text': text, 'done': done};

  static TodoItem fromJson(dynamic j) {
    final m = j is Map ? j : const {};
    return TodoItem('${m['text'] ?? ''}', done: m['done'] == true);
  }
}

class UssdCode {
  String label;
  String code;

  UssdCode(this.label, this.code);

  Map<String, dynamic> toJson() => {'label': label, 'code': code};

  static UssdCode fromJson(dynamic j) {
    final m = j is Map ? j : const {};
    return UssdCode('${m['label'] ?? ''}', '${m['code'] ?? ''}');
  }
}

class ContactHit {
  final String name;
  final String number;
  const ContactHit(this.name, this.number);
}
