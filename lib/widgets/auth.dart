import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../core/i18n.dart';
import '../core/state.dart';

String hashPin(String pin) =>
    sha256.convert(utf8.encode('nmt-launcher::$pin')).toString();

/// Makes sure a PIN exists (asks to create one if not).
Future<bool> ensurePin(BuildContext context) async {
  if (launcher.s.pinHash != null) return true;
  return showPinSetup(context);
}

/// Fingerprint/face first (if enabled), then the NMT PIN.
Future<bool> unlock(BuildContext context, {String? reason}) async {
  if (launcher.s.pinHash == null) return showPinSetup(context);
  if (launcher.s.useBiometric) {
    try {
      final auth = LocalAuthentication();
      if (await auth.isDeviceSupported()) {
        final ok = await auth.authenticate(
          localizedReason: reason ?? t('unlockReason'),
          options: const AuthenticationOptions(stickyAuth: true),
        );
        if (ok) return true;
      }
    } on PlatformException catch (e) {
      debugPrint('biometric: ${e.code}');
    } catch (e) {
      debugPrint('biometric: $e');
    }
  }
  if (!context.mounted) return false;
  return showPinEntry(context);
}

Future<bool> showPinEntry(BuildContext context) async {
  final ctrl = TextEditingController();
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          if (hashPin(ctrl.text) == launcher.s.pinHash) {
            Navigator.pop(ctx, true);
          } else {
            setState(() => error = t('wrongPin'));
            ctrl.clear();
          }
        }

        return AlertDialog(
          icon: const Icon(Icons.lock_outline),
          title: Text(t('enterPin')),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            decoration: InputDecoration(errorText: error, counterText: ''),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('cancel'))),
            FilledButton(onPressed: submit, child: Text(t('unlock'))),
          ],
        );
      },
    ),
  );
  return ok == true;
}

Future<bool> showPinSetup(BuildContext context, {bool change = false}) async {
  final a = TextEditingController();
  final b = TextEditingController();
  String? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void save() {
          if (a.text.length < 4) {
            setState(() => error = t('pinTooShort'));
            return;
          }
          if (a.text != b.text) {
            setState(() => error = t('pinMismatch'));
            return;
          }
          launcher.update((p) => p.pinHash = hashPin(a.text));
          Navigator.pop(ctx, true);
        }

        InputDecoration deco(String label, {String? err}) => InputDecoration(
              labelText: label,
              errorText: err,
              counterText: '',
            );

        return AlertDialog(
          icon: const Icon(Icons.pin_outlined),
          title: Text(change ? t('changePin') : t('createPin')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t('pinExplain'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: a,
                autofocus: true,
                obscureText: true,
                maxLength: 8,
                keyboardType: TextInputType.number,
                decoration: deco(t('newPin')),
              ),
              TextField(
                controller: b,
                obscureText: true,
                maxLength: 8,
                keyboardType: TextInputType.number,
                decoration: deco(t('confirmPin'), err: error),
                onSubmitted: (_) => save(),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('cancel'))),
            FilledButton(onPressed: save, child: Text(t('save'))),
          ],
        );
      },
    ),
  );
  return ok == true;
}
