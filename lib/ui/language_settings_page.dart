import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/settings.dart';
import '../data/task_store.dart';
import '../l10n/l10n.dart';
import 'language_flag.dart';
import 'settings_style.dart';

/// Pays du drapeau d'une langue de la liste (« Automatique » : la région
/// de l'appareil).
String languageFlagCountry(AppLanguage language) =>
    language == AppLanguage.system
    ? systemFlagCountry()
    : flagCountryFor(language.code);

/// Libellé d'un choix de langue, chaque langue dans sa propre langue.
String languageLabel(AppLanguage language) => switch (language) {
  AppLanguage.system => tr('language.system'),
  AppLanguage.fr => 'Français',
  AppLanguage.en => 'English (US)',
  AppLanguage.enGb => 'English (UK)',
  AppLanguage.de => 'Deutsch',
  AppLanguage.es => 'Español',
  AppLanguage.pt => 'Português (Brasil)',
  AppLanguage.ptPt => 'Português (Portugal)',
  AppLanguage.ru => 'Русский',
  AppLanguage.ar => 'العربية',
  AppLanguage.hi => 'हिन्दी',
  AppLanguage.id => 'Bahasa Indonesia',
  AppLanguage.ja => '日本語',
  AppLanguage.ko => '한국어',
};

/// Sous-menu des Réglages « Langue » : celle de l'appareil (par défaut) ou une
/// langue précise. Le changement s'applique tout de suite à l'interface et
/// aux notifications programmées.
class LanguageSettingsPage extends StatelessWidget {
  const LanguageSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    return Scaffold(
      appBar: AppBar(title: Text(tr('language.title'))),
      body: SettingsOptions(
        child: RadioGroup<AppLanguage>(
          groupValue: settings.language,
          onChanged: (language) async {
            if (language == null) return;
            final store = context.read<TaskStore>();
            await settings.setLanguage(language);
            rebuildAllScreens();
            // Notifications déjà programmées : refaites dans la nouvelle langue.
            store.rescheduleAlerts();
          },
          child: ListView(
            children: [
              for (final language in AppLanguage.values)
                RadioListTile<AppLanguage>(
                  value: language,
                  title: Text(languageLabel(language)),
                  subtitle: language == AppLanguage.system
                      ? Text(
                          languageLabel(
                            AppLanguage.fromCode(L10n.systemCode()),
                          ),
                        )
                      : null,
                  secondary: CountryFlagIcon(languageFlagCountry(language)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reconstruit tous les écrans ouverts (langue, format de l'heure, couleur) :
/// leurs textes viennent de [tr] et de [L10n], lus à la construction.
void rebuildAllScreens() {
  void mark(Element element) {
    element.markNeedsBuild();
    element.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}
