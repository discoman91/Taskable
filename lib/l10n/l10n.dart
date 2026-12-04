import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:intl/intl.dart';

import 'strings.dart';

/// Langue choisie dans les Réglages : celle du téléphone / de Windows
/// ([system], par défaut), ou une langue précise.
enum AppLanguage {
  system,
  fr,
  // Anglais des États-Unis (« en », par défaut) et du Royaume-Uni (« en_GB »).
  en,
  enGb,
  de,
  // Ajoutées le 28/11/2026.
  es,
  // Portugais du Brésil (« pt ») et du Portugal (« pt_PT »).
  pt,
  ptPt,
  ru,
  ar,
  hi,
  id,
  ja,
  ko;

  /// Valeur enregistrée dans les préférences, et clé des textes de
  /// `strings.dart` : le nom, sauf les variantes régionales « en_GB » et
  /// « pt_PT ».
  String get code => switch (this) {
    enGb => 'en_GB',
    ptPt => 'pt_PT',
    _ => name,
  };

  static AppLanguage fromCode(String? code) => AppLanguage.values.firstWhere(
    (l) => l.code == code,
    orElse: () => AppLanguage.system,
  );
}

/// Langue de l'interface (textes, dates, notifications). Les textes viennent
/// de [appStrings] (voir `strings.dart` et `traductions.xlsx`).
class L10n {
  L10n._();

  /// Langues gérées, la première servant de secours.
  static const supported = [
    'fr',
    'en',
    'en_GB',
    'de',
    'es',
    'pt',
    'pt_PT',
    'ru',
    'ar',
    'hi',
    'id',
    'ja',
    'ko',
  ];

  /// Locales de dates (`intl`) de toutes les langues gérées, à charger
  /// (`initializeDateFormatting`) au démarrage et dans les isolats.
  static const dateLocales = [
    'fr_FR',
    'en_US',
    'en_GB',
    'de_DE',
    'es_ES',
    'pt_BR',
    'pt_PT',
    'ru_RU',
    'ar',
    'hi_IN',
    'id_ID',
    'ja_JP',
    'ko_KR',
  ];

  /// Langue en cours (`fr`, `en`, `de`…). Français par défaut (tests, isolats
  /// d'arrière-plan avant lecture des réglages).
  static String code = 'fr';

  /// Locale des dates et heures (`intl`) : `fr_FR`, `en_US`, `de_DE`…
  /// (portugais : du Brésil ; arabe : sans pays).
  static String get locale => switch (code) {
    'en' => 'en_US',
    'en_GB' => 'en_GB',
    'de' => 'de_DE',
    'es' => 'es_ES',
    'pt' => 'pt_BR',
    'pt_PT' => 'pt_PT',
    'ru' => 'ru_RU',
    'ar' => 'ar',
    'hi' => 'hi_IN',
    'id' => 'id_ID',
    'ja' => 'ja_JP',
    'ko' => 'ko_KR',
    _ => 'fr_FR',
  };

  /// Jour du mois dans les formats de date : « 24 » ou, en allemand, « 24. ».
  static String get dayPattern => code == 'de' ? 'd.' : 'd';

  /// Heures sur 24 h ou en AM/PM, selon l'appareil (`Settings.refreshHour24`).
  static bool hour24 = true;

  /// Format d'une heure : « 18:30 » ou « 6:30 PM » ([padded] : « 06:30 PM »,
  /// pour aligner une liste).
  static DateFormat timeFormat({bool seconds = false, bool padded = false}) {
    final s = seconds ? ':ss' : '';
    if (hour24) return DateFormat('HH:mm$s', locale);
    return DateFormat('${padded ? 'hh' : 'h'}:mm$s a', locale);
  }

  /// Format de date [pattern] (en 24 h) selon le format de l'heure.
  static String datePattern(String pattern) => hour24
      ? pattern
      : pattern
            .replaceAll('HH:mm:ss', 'h:mm:ss a')
            .replaceAll('HH:mm', 'h:mm a');

  /// Heure d'une roue : « 18 » ou « 6 PM ».
  static String hourLabel(int hour) => hour24
      ? hour.toString().padLeft(2, '0')
      : DateFormat('h a', locale).format(DateTime(2000, 1, 1, hour));

  /// Applique le réglage [language] : la langue du système si elle est gérée
  /// (sinon l'anglais), ou la langue choisie.
  static void apply(AppLanguage language) {
    code = language == AppLanguage.system ? systemCode() : language.code;
    Intl.defaultLocale = locale;
  }

  /// Remplaçable par les tests.
  static PlatformDispatcher dispatcher = PlatformDispatcher.instance;

  /// Langue du système (Android, Windows), ramenée aux langues gérées :
  /// l'anglais (des États-Unis) si elle n'est pas gérée. La région de
  /// l'appareil départage les variantes (28/11/2026) : anglais du
  /// Royaume-Uni si la région est « GB », portugais du Portugal si « PT » ;
  /// sinon l'anglais des États-Unis, le portugais du Brésil.
  static String systemCode() {
    final locale = dispatcher.locale;
    // Région de l'appareil inconnue : anglais des États-Unis (28/11/2026).
    final region = locale.countryCode;
    if (region == null || region.isEmpty) return 'en';
    final variant = variantFor(locale.languageCode, region);
    if (variant != null) return variant;
    final system = locale.languageCode;
    return supported.contains(system) ? system : 'en';
  }

  /// Régions d'Android (codes pays ISO) rattachées à une variante régionale
  /// ; les autres régions prennent la langue de base (anglais des
  /// États-Unis, portugais du Brésil).
  static const _variantRegions = <String, Set<String>>{
    // Orthographe britannique : Royaume-Uni, Irlande, Commonwealth.
    'en_GB': {
      'GB', 'IE', 'IM', 'JE', 'GG', 'GI', 'FK', 'SH', 'MT', 'CY', //
      'AU', 'NZ', 'CA', 'ZA', 'IN', 'PK', 'BD', 'LK', 'MV', 'NP', //
      'SG', 'MY', 'BN', 'HK', 'KE', 'UG', 'TZ', 'RW', 'NG', 'GH', //
      'SL', 'GM', 'CM', 'ZM', 'ZW', 'MW', 'BW', 'NA', 'SZ', 'LS', //
      'MU', 'SC', 'JM', 'TT', 'BB', 'BS', 'BZ', 'GY', 'AG', 'DM', //
      'GD', 'KN', 'LC', 'VC', 'BM', 'KY', 'VG', 'AI', 'MS', 'TC', //
      'FJ', 'PG', 'SB', 'VU', 'WS', 'TO', 'KI', 'NR', 'TV', 'CK', //
    },
    // Portugais européen : Portugal et pays lusophones hors Brésil.
    'pt_PT': {'PT', 'AO', 'MZ', 'CV', 'GW', 'ST', 'TL', 'MO', 'GQ', 'LU'},
  };

  /// Variante régionale de [language] pour la région [country]
  /// (« en », « AU » → « en_GB ») ; null sans variante propre.
  static String? variantFor(String language, String? country) {
    final region = country?.toUpperCase();
    if (region == null || region.isEmpty) return null;
    for (final entry in _variantRegions.entries) {
      if (entry.key.startsWith('${language}_') &&
          entry.value.contains(region)) {
        return entry.key;
      }
    }
    return null;
  }

  /// Locale Flutter d'un code de langue (« pt_PT » : portugais, Portugal).
  static Locale localeOf(String code) {
    final parts = code.split('_');
    return parts.length > 1 ? Locale(parts[0], parts[1]) : Locale(code);
  }
}

/// Texte traduit de la clé [key] dans la langue en cours, avec ses
/// paramètres `{nom}` remplacés par [args]. Texte non traduit dans cette
/// langue : l'anglais, puis le français, puis la clé elle-même (repérable à
/// l'écran).
String tr(String key, [Map<String, Object?> args = const {}]) {
  final entry = appStrings[key];
  var text = entry?[L10n.code] ?? entry?['en'] ?? entry?['fr'] ?? key;
  args.forEach((name, value) => text = text.replaceAll('{$name}', '$value'));
  return text;
}

/// Comme [tr], au singulier (`<key>.one`) ou au pluriel (`<key>.other`)
/// selon [count], disponible comme paramètre `{n}`. Français : 0 et 1 au
/// singulier ; anglais et allemand : 1 seulement.
String trPlural(String key, int count, [Map<String, Object?> args = const {}]) {
  final one = L10n.code == 'fr' ? count.abs() < 2 : count == 1;
  return tr(one ? '$key.one' : '$key.other', {'n': count, ...args});
}
