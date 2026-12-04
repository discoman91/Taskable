import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/settings.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'settings_style.dart';

/// Réglages › Développeur (`taskable.ini`) : horloge avec secondes et tâches
/// de test à échéance très proche.
class DeveloperPage extends StatelessWidget {
  const DeveloperPage({super.key});

  /// Crée [count] tâches de test à échéance dans [minutes] minutes.
  Future<void> _create(BuildContext context, int count, int minutes) async {
    final store = context.read<TaskStore>();
    final messenger = ScaffoldMessenger.of(context);
    final at = DateTime.now().add(Duration(minutes: minutes));
    final due = DateTime(at.year, at.month, at.day, at.hour, at.minute);
    for (var i = 1; i <= count; i++) {
      await store.save(
        store.draft().copyWith(
          title: 'Test $i · ${L10n.timeFormat().format(due)}',
          dueAt: Value(due),
          hasTime: true,
          remindBeforeMinutes: const Value(0),
        ),
      );
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            trPlural('developer.created', count, {'time': formatDue(due)}),
          ),
        ),
      );
  }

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
            for (final count in const [1, 2])
              for (final minutes in const [1, 2, 4])
                ListTile(
                  leading: const Icon(Icons.add_alarm),
                  title: Text(
                    trPlural('developer.create', count, {'minutes': minutes}),
                  ),
                  onTap: () => _create(context, count, minutes),
                ),
          ],
        ),
      ),
    );
  }
}
