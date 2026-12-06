import 'dart:math' as math;

/// Tiny calculator used by the search bar and the Linux terminal.
/// Supports + - * / % ^ and brackets, e.g. "2+3*(4-1)" or "15000 x 12".
class Calc {
  static final _allowed = RegExp(r'^[0-9+\-*/^%().]+$');
  static final _hasOp = RegExp(r'[+\-*/^%]');
  static final _hasDigit = RegExp(r'[0-9]');

  static String _normalize(String input) {
    var s = input.trim().toLowerCase();
    s = s.replaceAll('×', '*').replaceAll('÷', '/').replaceAll(',', '');
    s = s.replaceAll(' ', '');
    // "3x4" -> "3*4"
    s = s.replaceAllMapped(RegExp(r'(?<=[0-9)])x(?=[0-9(])'), (m) => '*');
    return s;
  }

  /// Returns null if the text is not a math expression.
  static double? tryEval(String input) {
    final s = _normalize(input);
    if (s.isEmpty || !_allowed.hasMatch(s)) return null;
    if (!_hasOp.hasMatch(s) || !_hasDigit.hasMatch(s)) return null;
    try {
      final p = _Parser(s);
      final v = p.parseExpression();
      if (!p.done) return null;
      if (v.isNaN || v.isInfinite) return null;
      return v;
    } catch (_) {
      return null;
    }
  }

  static String format(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e15) {
      return v.toInt().toString();
    }
    var s = v.toStringAsFixed(8);
    s = s.replaceFirst(RegExp(r'0+$'), '');
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    return s;
  }
}

class _Parser {
  final String s;
  int i = 0;

  _Parser(this.s);

  bool get done => i >= s.length;

  String? get _peek => i < s.length ? s[i] : null;

  double parseExpression() {
    var v = _term();
    while (true) {
      final c = _peek;
      if (c == '+') {
        i++;
        v += _term();
      } else if (c == '-') {
        i++;
        v -= _term();
      } else {
        break;
      }
    }
    return v;
  }

  double _term() {
    var v = _power();
    while (true) {
      final c = _peek;
      if (c == '*') {
        i++;
        v *= _power();
      } else if (c == '/') {
        i++;
        v /= _power();
      } else if (c == '%') {
        i++;
        v = v % _power();
      } else {
        break;
      }
    }
    return v;
  }

  double _power() {
    final base = _unary();
    if (_peek == '^') {
      i++;
      final exp = _power();
      return math.pow(base, exp).toDouble();
    }
    return base;
  }

  double _unary() {
    if (_peek == '-') {
      i++;
      return -_unary();
    }
    if (_peek == '+') {
      i++;
      return _unary();
    }
    return _primary();
  }

  double _primary() {
    if (_peek == '(') {
      i++;
      final v = parseExpression();
      if (_peek != ')') throw const FormatException('missing )');
      i++;
      return v;
    }
    final start = i;
    while (i < s.length && (_isDigit(s[i]) || s[i] == '.')) {
      i++;
    }
    if (start == i) throw const FormatException('number expected');
    return double.parse(s.substring(start, i));
  }

  bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
}
