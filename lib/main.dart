import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app.dart';
import 'config/app_flags.dart';
import 'config/settings.dart';
import 'data/database.dart';
import 'data/task_store.dart';
import 'l10n/l10n.dart';
import 'notifications/notification_service.dart';
import 'sync/google_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  for (final locale in L10n.dateLocales) {
    await initializeDateFormatting(locale);
  }
  tzdata.initializeTimeZones();
  await AppFlags.load();
  final settings = Settings();
  await settings.load();
  final notifications = NotificationService();
  await notifications.init();
  final database = AppDatabase();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => TaskStore(
            database,
            notifications,
            GoogleAuth.forPlatform(),
            settings,
          ),
        ),
      ],
      child: const App(),
    ),
  );
}
