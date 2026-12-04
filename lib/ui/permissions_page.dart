import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'settings_style.dart';
import 'task_actions.dart';

/// Réglages › Autres › Permissions (Android) : notifications et alarmes à
/// l'heure exacte, avec leur état.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  bool? _notifications;
  bool? _exact;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Retour de l'écran d'Android : état relu, alertes reprogrammées.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final store = context.read<TaskStore>();
    final notifications = await store.notifications.notificationsAllowed();
    final exact = await store.notifications.exactAlarmsAllowed();
    store.rescheduleAlerts();
    if (!mounted) return;
    setState(() {
      _notifications = notifications;
      _exact = exact;
    });
  }

  Widget _tile(
    IconData icon,
    String key,
    bool? allowed,
    Future<void> Function() request,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(tr('$key.title')),
    subtitle: Text(tr('$key.help')),
    trailing: allowed == null
        ? null
        : Icon(
            allowed ? Icons.check_circle : Icons.error,
            color: allowed ? finishGreen : pauseRed,
          ),
    onTap: allowed == false
        ? () async {
            await request();
            await _refresh();
          }
        : null,
  );

  @override
  Widget build(BuildContext context) {
    final service = context.read<TaskStore>().notifications;
    return Scaffold(
      appBar: AppBar(title: Text(tr('permissions.title'))),
      body: settingsTileTheme(
        context,
        child: ListView(
          children: [
            _tile(
              Icons.notifications_active_outlined,
              'permissions.notifications',
              _notifications,
              service.requestNotifications,
            ),
            _tile(
              Icons.alarm,
              'permissions.exactAlarms',
              _exact,
              service.requestExactAlarms,
            ),
          ],
        ),
      ),
    );
  }
}
