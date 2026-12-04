import 'package:country_flags/country_flags.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';

/// Pays du drapeau d'une langue quand la région de l'appareil ne
/// correspond pas à cette langue (clé : `AppLanguage.code`).
const _defaultCountry = {
  'fr': 'FR',
  'en': 'US',
  'en_GB': 'GB',
  'de': 'DE',
  'es': 'ES',
  'pt': 'BR',
  'pt_PT': 'PT',
  'ru': 'RU',
  'ar': 'SA',
  'hi': 'IN',
  'id': 'ID',
  'ja': 'JP',
  'ko': 'KR',
};

/// Pays (code ISO) du drapeau de la langue [code] (28/11/2026) : la région
/// de l'appareil (Android, Windows) quand elle correspond à cette langue et
/// à sa variante (téléphone en « fr-CA » : Canada pour le français ; en
/// « en-AU » : Australie pour l'anglais du Royaume-Uni), sinon le pays par
/// défaut de la langue.
String flagCountryFor(String code) {
  final device = L10n.dispatcher.locale;
  final region = device.countryCode?.toUpperCase();
  if (region != null && region.isNotEmpty) {
    final deviceCode =
        L10n.variantFor(device.languageCode, region) ?? device.languageCode;
    if (deviceCode == code) return region;
  }
  return _defaultCountry[code] ?? _defaultCountry['en']!;
}

/// Pays du drapeau de « Automatique » : la région de l'appareil, sinon
/// celui de la langue retenue ([L10n.systemCode]).
String systemFlagCountry() {
  final region = L10n.dispatcher.locale.countryCode?.toUpperCase();
  if (region != null && region.isNotEmpty) return region;
  return flagCountryFor(L10n.systemCode());
}

/// Petit drapeau (24 × 16 points, coins arrondis) du pays [country]
/// (paquet `country_flags`, images vectorielles, Android et Windows ; pays
/// inconnu : drapeau neutre du paquet).
class CountryFlagIcon extends StatelessWidget {
  const CountryFlagIcon(this.country, {super.key});

  final String country;

  @override
  Widget build(BuildContext context) => CountryFlag.fromCountryCode(
    country,
    theme: const ImageTheme(width: 24, height: 16, shape: RoundedRectangle(3)),
  );
}
