import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import '../ui/format.dart';
import 'accent.dart';
import 'device_state.dart';
import 'font_size.dart';

/// Réglage « Format de l'heure ».
enum ClockFormat {
  /// Comme l'appareil.
  system,

  /// 24 heures : 13:00.
  h24,

  /// 12 heures : 1:00 PM.
  h12;

  String get label => tr('hourFormat.$name');

  static ClockFormat fromName(String? name) =>
      values.asNameMap()[name] ?? ClockFormat.system;
}

/// Préférences de l'appareil.
class Settings extends ChangeNotifier {
  static const _themeKey = 'theme_mode';
  static const _accentKey = 'app_accent';
  static const _fontSizeKey = 'font_size';
  static const _languageKey = 'language';
  static const _firstWeekdayKey = 'first_weekday';
  static const _hourFormatKey = 'hour_format';
  static const _defaultListKey = 'default_list';
  static const _allDayKey = 'all_day_alert_minute';
  static const _clockSecondsKey = 'dev_clock_seconds';

  /// Valeur de « Premier jour de la semaine » : comme l'appareil.
  static const followPhone = 0;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  AppAccent _accent = AppAccent.orange;
  AppAccent get accent => _accent;

  FontSizeOption _fontSize = FontSizeOption.normal;
  FontSizeOption get fontSize => _fontSize;

  AppLanguage _language = AppLanguage.system;
  AppLanguage get language => _language;

  int _firstWeekdayChoice = followPhone;
  int get firstWeekdayChoice => _firstWeekdayChoice;

  int _firstWeekday = DateTime.monday;
  int get firstWeekday => _firstWeekday;

  ClockFormat _clockFormat = ClockFormat.system;
  ClockFormat get clockFormat => _clockFormat;

  String? _defaultListId;
  String? get defaultListId => _defaultListId;

  /// Heure (minutes depuis minuit) des alertes des tâches sans heure.
  int _allDayMinute = 9 * 60;
  int get allDayMinute => _allDayMinute;

  /// Mode développeur : horloge avec les secondes sur l'accueil.
  bool _clockSeconds = false;
  bool get clockSeconds => _clockSeconds;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _themeMode =
          ThemeMode.values.asNameMap()[prefs.getString(_themeKey)] ??
          ThemeMode.system;
      _accent = AppAccent.fromName(prefs.getString(_accentKey));
      _fontSize = FontSizeOption.fromName(prefs.getString(_fontSizeKey));
      _language = AppLanguage.fromCode(prefs.getString(_languageKey));
      _firstWeekdayChoice = prefs.getInt(_firstWeekdayKey) ?? followPhone;
      _clockFormat = ClockFormat.fromName(prefs.getString(_hourFormatKey));
      _defaultListId = prefs.getString(_defaultListKey);
      _allDayMinute = prefs.getInt(_allDayKey) ?? 9 * 60;
      _clockSeconds = prefs.getBool(_clockSecondsKey) ?? false;
    } catch (e) {
      debugPrint('Lecture des préférences impossible : $e');
    }
    AppAccent.current = _accent;
    L10n.apply(_language);
    await refreshRegion();
  }

  Future<void> _save(String key, Object? value) async {
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      switch (value) {
        case final bool v:
          await prefs.setBool(key, v);
        case final int v:
          await prefs.setInt(key, v);
        case final String v:
          await prefs.setString(key, v);
        case null:
          await prefs.remove(key);
      }
    } catch (e) {
      debugPrint('Enregistrement des préférences impossible : $e');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _save(_themeKey, mode.name);
  }

  Future<void> setAccent(AppAccent accent) async {
    _accent = accent;
    AppAccent.current = accent;
    await _save(_accentKey, accent.name);
  }

  Future<void> setFontSize(FontSizeOption option) async {
    _fontSize = option;
    await _save(_fontSizeKey, option.name);
  }

  Future<void> setLanguage(AppLanguage language) async {
    _language = language;
    L10n.apply(language);
    await _save(_languageKey, language.code);
  }

  Future<void> setFirstWeekday(int choice) async {
    _firstWeekdayChoice = choice;
    await refreshRegion();
    await _save(_firstWeekdayKey, choice);
  }

  Future<void> setClockFormat(ClockFormat format) async {
    _clockFormat = format;
    await refreshRegion();
    await _save(_hourFormatKey, format.name);
  }

  Future<void> setDefaultListId(String? id) async {
    _defaultListId = id;
    await _save(_defaultListKey, id);
  }

  Future<void> setAllDayMinute(int minute) async {
    _allDayMinute = minute;
    await _save(_allDayKey, minute);
  }

  Future<void> setClockSeconds(bool value) async {
    _clockSeconds = value;
    await _save(_clockSecondsKey, value);
  }

  /// Langue, premier jour de la semaine et format de l'heure appliqués, selon
  /// les réglages et l'appareil ; vrai si l'affichage change.
  Future<bool> refreshRegion() async {
    final code = L10n.code;
    L10n.apply(_language);
    final day = _firstWeekdayChoice == followPhone
        ? await DeviceState.firstDayOfWeek()
        : _firstWeekdayChoice;
    final hour24 = switch (_clockFormat) {
      ClockFormat.h24 => true,
      ClockFormat.h12 => false,
      ClockFormat.system => await DeviceState.is24Hour(),
    };
    final changed =
        code != L10n.code || day != _firstWeekday || hour24 != L10n.hour24;
    _firstWeekday = day;
    WeekStart.first = day;
    L10n.hour24 = hour24;
    if (changed) notifyListeners();
    return changed;
  }
}
