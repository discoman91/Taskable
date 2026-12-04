import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/accent.dart';
import '../config/app_flags.dart';
import '../config/font_size.dart';
import '../config/settings.dart';
import '../data/task_extensions.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'about_page.dart';
import 'backup_page.dart';
import 'developer_page.dart';
import 'format.dart';
import 'google_page.dart';
import 'language_flag.dart';
import 'language_settings_page.dart';
import 'lists_page.dart';
import 'permissions_page.dart';
import 'settings_style.dart';
import 'system_insets.dart';
import 'theme_settings_page.dart';
import 'two_columns.dart';
import 'wheel_time_picker.dart';

/// Titre d'une section des Réglages, dans la couleur du thème.
class SettingsSection extends StatelessWidget {
  const SettingsSection(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
    child: Text(
      label,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

Widget _tile(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  required VoidCallback onTap,
}) => ListTile(
  leading: Icon(icon),
  title: Text(title),
  subtitle: subtitle == null ? null : Text(subtitle),
  trailing: const SettingsTrailing(Icons.chevron_right),
  onTap: onTap,
);

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(scaledRoute(context, (_) => page));

/// Réglages, présentés comme ceux de Snoozable : sections Affichage, Tâches,
/// Sauvegarde / restauration et Autres.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    final store = context.watch<TaskStore>();
    final android = defaultTargetPlatform == TargetPlatform.android;
    final defaultList = store.listById(store.newTaskListId);

    final left = <Widget>[
      const Divider(height: 8),
      // Section Affichage : police 1 point plus petite.
      DisplayMenuText(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsSection(tr('settings.display')),
            _tile(
              context,
              icon: Icons.palette_outlined,
              title: tr('settings.personalization'),
              subtitle:
                  '${themeLabels[settings.themeMode]} · '
                  '${tr('settings.fontSummary', {'size': settings.fontSize.label})} · '
                  '${settings.accent.label}',
              onTap: () => _open(context, const _PersonalizationPage()),
            ),
            _tile(
              context,
              icon: Icons.public,
              title: tr('settings.region'),
              subtitle: settings.language == AppLanguage.system
                  ? tr('common.default')
                  : languageLabel(settings.language),
              onTap: () => _open(context, const _RegionPage()),
            ),
          ],
        ),
      ),
      const Divider(height: 8),
      SettingsSection(tr('settings.tasksSection')),
      _tile(
        context,
        icon: Icons.format_list_bulleted,
        title: tr('settings.lists'),
        subtitle:
            '${trPlural('settings.lists.count', store.lists.length)}'
            '${defaultList == null ? '' : ' · ${defaultList.label}'}',
        onTap: () => _open(context, const ListsPage()),
      ),
      _tile(
        context,
        icon: Icons.alarm,
        title: tr('settings.allDayAlert'),
        subtitle: minuteLabel(settings.allDayMinute),
        onTap: () async {
          final time = await showWheelTimePicker(
            context,
            initial: TimeOfDay(
              hour: settings.allDayMinute ~/ 60,
              minute: settings.allDayMinute % 60,
            ),
          );
          if (time != null) {
            await settings.setAllDayMinute(time.hour * 60 + time.minute);
          }
        },
      ),
    ];

    final right = <Widget>[
      const Divider(height: 8),
      SettingsSection(tr('settings.backupSection')),
      _tile(
        context,
        icon: store.account == null
            ? Icons.cloud_outlined
            : store.error == null
            ? Icons.cloud_done_outlined
            : Icons.cloud_off_outlined,
        title: tr('google.title'),
        subtitle: store.account ?? tr('google.notConnected'),
        onTap: () => _open(context, const GooglePage()),
      ),
      _tile(
        context,
        icon: Icons.sd_storage_outlined,
        title: tr('backup.menu.title'),
        subtitle: tr('backup.menu.subtitle'),
        onTap: () => _open(context, const BackupPage()),
      ),
      const Divider(height: 8),
      SettingsSection(tr('settings.otherSection')),
      if (android)
        _tile(
          context,
          icon: Icons.verified_user_outlined,
          title: tr('permissions.title'),
          onTap: () => _open(context, const PermissionsPage()),
        ),
      _tile(
        context,
        icon: Icons.info_outline,
        title: tr('about.title'),
        onTap: () => _open(context, const AboutPage()),
      ),
      // Sous-menu « Développeur » : affiché ou non selon taskable.ini.
      if (AppFlags.developer) ...[
        const Divider(height: 8),
        _tile(
          context,
          icon: Icons.developer_mode_outlined,
          title: tr('settings.developer'),
          subtitle: tr('settings.developer.subtitle'),
          onTap: () => _open(context, const DeveloperPage()),
        ),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(tr('tab.settings'))),
      body: settingsTileTheme(
        context,
        minTileHeight: 44,
        minVerticalPadding: 4,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = withSystemInsets(
              context,
              const EdgeInsets.only(bottom: 16),
            );
            if (constraints.maxWidth < twoColumnMinWidth) {
              return ListView(padding: padding, children: [...left, ...right]);
            }
            Widget column(List<Widget> children) => Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            );
            return SingleChildScrollView(
              padding: padding,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  column(left),
                  const SizedBox(width: 12),
                  column(right),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Fenêtre de choix des Réglages : un appui choisit et ferme.
Future<T?> _pick<T>(
  BuildContext context, {
  required String title,
  required T current,
  required List<T> values,
  required Widget Function(T value) tile,
}) => showDisplayMenuDialog<T>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    contentPadding: const EdgeInsets.only(top: 12),
    content: SettingsOptions(
      child: RadioGroup<T>(
        groupValue: current,
        onChanged: (v) => Navigator.of(context).pop(v),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (final v in values) tile(v)],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr('common.cancelUpper')),
      ),
    ],
  ),
);

/// « Personnalisation » : thème d'affichage, taille du texte et couleur.
class _PersonalizationPage extends StatelessWidget {
  const _PersonalizationPage();

  Future<void> _pickFontSize(BuildContext context) async {
    final settings = context.read<Settings>();
    final picked = await _pick<FontSizeOption>(
      context,
      title: tr('settings.fontSize'),
      current: settings.fontSize,
      values: FontSizeOption.values,
      // Aperçu : chaque option à la taille qu'elle donne.
      tile: (o) => RadioListTile<FontSizeOption>(
        value: o,
        title: ShiftedText(
          points: o.points - settings.fontSize.points,
          child: Text(o.label),
        ),
      ),
    );
    if (picked != null) await settings.setFontSize(picked);
  }

  Future<void> _pickAccent(BuildContext context) async {
    final settings = context.read<Settings>();
    final picked = await _pick<AppAccent>(
      context,
      title: tr('accent.title'),
      current: settings.accent,
      values: AppAccent.values,
      tile: (a) => RadioListTile<AppAccent>(
        value: a,
        title: Text(a.label),
        secondary: CircleAvatar(radius: 12, backgroundColor: a.color),
      ),
    );
    if (picked == null) return;
    await settings.setAccent(picked);
    // Éléments qui lisent la couleur sans passer par le thème : refaits.
    rebuildAllScreens();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('settings.personalization'))),
      body: settingsTileTheme(
        context,
        child: ListView(
          children: [
            _tile(
              context,
              icon: themeIcons[settings.themeMode]!,
              title: tr('theme.title'),
              subtitle: themeLabels[settings.themeMode],
              onTap: () => showThemePicker(context),
            ),
            _tile(
              context,
              icon: Icons.format_size,
              title: tr('settings.fontSize'),
              subtitle: settings.fontSize.label,
              onTap: () => _pickFontSize(context),
            ),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: Text(tr('accent.title')),
              subtitle: Text(settings.accent.label),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 9,
                    backgroundColor: settings.accent.color,
                  ),
                  const SettingsTrailing(Icons.chevron_right),
                ],
              ),
              onTap: () => _pickAccent(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Langue et région » : premier jour de la semaine, format de l'heure,
/// langue.
class _RegionPage extends StatelessWidget {
  const _RegionPage();

  Future<void> _pickFirstWeekday(BuildContext context) async {
    final settings = context.read<Settings>();
    final picked = await _pick<int>(
      context,
      title: tr('settings.firstWeekday'),
      current: settings.firstWeekdayChoice,
      values: const [Settings.followPhone, DateTime.monday, DateTime.sunday],
      tile: (d) => RadioListTile<int>(
        value: d,
        title: Text(
          d == Settings.followPhone ? tr('hourFormat.system') : weekDayName(d),
        ),
      ),
    );
    if (picked == null) return;
    await settings.setFirstWeekday(picked);
    rebuildAllScreens();
  }

  Future<void> _pickClockFormat(BuildContext context) async {
    final settings = context.read<Settings>();
    final store = context.read<TaskStore>();
    final picked = await _pick<ClockFormat>(
      context,
      title: tr('settings.hourFormat'),
      current: settings.clockFormat,
      values: ClockFormat.values,
      tile: (f) => RadioListTile<ClockFormat>(value: f, title: Text(f.label)),
    );
    if (picked == null || picked == settings.clockFormat) return;
    await settings.setClockFormat(picked);
    rebuildAllScreens();
    store.rescheduleAlerts();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('settings.region'))),
      body: settingsTileTheme(
        context,
        child: ListView(
          children: [
            _tile(
              context,
              icon: Icons.calendar_view_week_outlined,
              title: tr('settings.firstWeekday'),
              subtitle: settings.firstWeekdayChoice == Settings.followPhone
                  ? '${tr('common.default')} (${weekDayName(settings.firstWeekday)})'
                  : weekDayName(settings.firstWeekday),
              onTap: () => _pickFirstWeekday(context),
            ),
            _tile(
              context,
              icon: Icons.schedule,
              title: tr('settings.hourFormat'),
              subtitle: settings.clockFormat == ClockFormat.system
                  ? tr('common.default')
                  : settings.clockFormat.label,
              onTap: () => _pickClockFormat(context),
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(tr('language.title')),
              subtitle: Text(
                settings.language == AppLanguage.system
                    ? tr('common.default')
                    : languageLabel(settings.language),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountryFlagIcon(languageFlagCountry(settings.language)),
                  const SizedBox(width: 6),
                  const SettingsTrailing(Icons.chevron_right),
                ],
              ),
              onTap: () => _open(context, const LanguageSettingsPage()),
            ),
          ],
        ),
      ),
    );
  }
}
