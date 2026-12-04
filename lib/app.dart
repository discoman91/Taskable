import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config/accent.dart';
import 'config/app_config.dart';
import 'config/font_size.dart';
import 'config/settings.dart';
import 'l10n/l10n.dart';
import 'ui/home_page.dart';
import 'ui/settings_style.dart';

/// Couleur principale de l'application : celle choisie dans les Réglages
/// ([AppAccent], orange par défaut).
Color get appColor => AppAccent.current.color;

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final seed = context.select<Settings, AppAccent>((s) => s.accent).color;
    final themeMode = context.select<Settings, ThemeMode>((s) => s.themeMode);
    // Langue choisie dans les Réglages (déjà appliquée à L10n).
    context.select<Settings, AppLanguage>((s) => s.language);
    final fontSize = context.select<Settings, FontSizeOption>(
      (s) => s.fontSize,
    );
    return MaterialApp(
      themeMode: themeMode,
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: appTheme(seed, Brightness.light),
      darkTheme: appTheme(seed, Brightness.dark),
      locale: L10n.localeOf(L10n.code),
      supportedLocales: [
        for (final code in L10n.supported) L10n.localeOf(code),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Taille du texte choisie, et titre unique de toutes les fenêtres.
      builder: (context, child) => largerTextBuilder(
        context,
        DialogTitleSize(child: child ?? const SizedBox.shrink()),
        points: fontSize.points,
      ),
      home: const HomePage(),
    );
  }
}

/// Thème de l'application : palette tirée de la couleur principale, qui est
/// elle-même la couleur primaire.
ThemeData appTheme(Color seed, Brightness brightness) {
  final onSeed = ThemeData.estimateBrightnessForColor(seed) == Brightness.dark
      ? Colors.white
      : Colors.black;
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    ).copyWith(primary: seed, onPrimary: onSeed),
    useMaterial3: true,
  );
}

/// Ajoute [points] à chaque taille de police de [child], en plus du réglage de
/// taille du système.
Widget largerTextBuilder(
  BuildContext context,
  Widget? child, {
  double points = 1,
}) {
  final media = MediaQuery.of(context);
  return MediaQuery(
    data: media.copyWith(
      textScaler: AddPointsTextScaler(media.textScaler, points),
    ),
    child: child ?? const SizedBox.shrink(),
  );
}

/// Ajoute [points] à chaque taille de police, puis applique [base]
/// (le réglage d'accessibilité du système).
class AddPointsTextScaler extends TextScaler {
  const AddPointsTextScaler(this.base, this.points);

  final TextScaler base;
  final double points;

  @override
  double scale(double fontSize) => base.scale(math.max(0, fontSize + points));

  @Deprecated('Utiliser scale()')
  @override
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is AddPointsTextScaler &&
      other.base == base &&
      other.points == points;

  @override
  int get hashCode => Object.hash(base, points);
}
