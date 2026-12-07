import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/settings.dart';
import '../l10n/l10n.dart';
import 'settings_style.dart';

/// Réglages › Développeur (`taskable.ini`) : horloge avec secondes et synchro
/// inter-applications.
class DeveloperPage extends StatelessWidget {
  const DeveloperPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('settings.developer'))),
      body: settingsTileTheme(
        context,
        child: ListView(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.timer_outlined),
              title: Text(tr('developer.clockSeconds')),
              value: settings.clockSeconds,
              onChanged: settings.setClockSeconds,
            ),
            // Snoozable s'ouvre par un « intent » : Android seulement.
            if (defaultTargetPlatform == TargetPlatform.android)
              SwitchListTile(
                secondary: const Icon(Icons.sync_alt),
                title: Text(tr('developer.interApp')),
                subtitle: Text(
                  tr(settings.interApp ? 'common.yes' : 'common.no'),
                ),
                value: settings.interApp,
                onChanged: settings.setInterApp,
              ),
          ],
        ),
      ),
    );
  }
}
