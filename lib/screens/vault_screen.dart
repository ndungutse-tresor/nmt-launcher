import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/state.dart';
import '../widgets/app_actions.dart';
import '../widgets/common.dart';

/// Private vault: hidden apps live here (opened only after PIN/fingerprint).
class VaultScreen extends StatelessWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LauncherBuilder(builder: (context) {
      final hidden = launcher.hiddenApps;
      final cols =
          (MediaQuery.of(context).size.width / 96).floor().clamp(3, 8).toInt();
      final fg = Theme.of(context).colorScheme.onSurface;
      return Scaffold(
        appBar: AppBar(
          title: Row(children: [
            const Icon(Icons.shield_outlined),
            const SizedBox(width: 8),
            Text(t('hiddenApps')),
          ]),
        ),
        body: hidden.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(t('vaultEmpty'), textAlign: TextAlign.center),
                ),
              )
            : GridView.count(
                padding: const EdgeInsets.all(12),
                crossAxisCount: cols,
                childAspectRatio: 0.8,
                children: [
                  for (final a in hidden)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => openApp(context, a),
                      onLongPress: () => showAppMenu(context, a),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIcon(a, size: 48),
                          const SizedBox(height: 6),
                          Text(a.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: fg, fontSize: 12)),
                        ],
                      ),
                    ),
                ],
              ),
      );
    });
  }
}
