import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'format.dart';
import 'settings_style.dart';
import 'system_insets.dart';

/// Réglages › Google : connexion, synchronisation Drive entre appareils et
/// import de Google Tasks.
class GooglePage extends StatelessWidget {
  const GooglePage({super.key});

  Future<void> _import(BuildContext context) async {
    final store = context.read<TaskStore>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await store.importGoogleTasks();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result == null
                ? store.error ?? tr('google.importFailed')
                : tr('google.imported', {
                    'added': result.added,
                    'updated': result.updated,
                  }),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TaskStore>();
    final theme = Theme.of(context);
    final account = store.account;
    final lastSync = store.lastSync;
    Widget note(String text) => Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('google.title'))),
      body: settingsTileTheme(
        context,
        child: ListView(
          padding: withSystemInsets(context, const EdgeInsets.only(bottom: 16)),
          children: [
            if (store.busy) const LinearProgressIndicator(),
            ListTile(
              leading: const Icon(Icons.account_circle_outlined),
              title: Text(account ?? tr('google.notConnected')),
              subtitle: lastSync == null
                  ? null
                  : Text(tr('google.lastSync', {'date': formatDue(lastSync)})),
            ),
            if (store.error case final error?)
              ListTile(
                leading: Icon(
                  Icons.error_outline,
                  color: theme.colorScheme.error,
                ),
                title: Text(error),
              ),
            if (account == null)
              ListTile(
                leading: const Icon(Icons.login),
                title: Text(tr('google.connect')),
                enabled: !store.busy,
                onTap: store.connect,
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text(tr('google.import')),
                subtitle: Text(tr('google.import.help')),
                enabled: !store.busy,
                onTap: () => _import(context),
              ),
              ListTile(
                leading: const Icon(Icons.sync),
                title: Text(tr('google.syncNow')),
                enabled: !store.busy,
                onTap: store.syncNow,
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(tr('google.disconnect')),
                enabled: !store.busy,
                onTap: store.disconnect,
              ),
            ],
            const Divider(),
            note(tr('google.syncHelp')),
            note(tr('google.apiLimits')),
          ],
        ),
      ),
    );
  }
}
