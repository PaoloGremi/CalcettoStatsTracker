import 'package:shared_preferences/shared_preferences.dart';

import '../screens/settings_screen.dart' show SettingsKeys, parseBirthDate;
import 'annual_goals.dart';

/// Profilo e obiettivi annuali nel backup, come coppie chiave/valore. Solo le
/// chiavi riconosciute qui escono ed entrano: mai la chiave OpenAI.
class BackupSettings {
  static const mainPlayerKey = SettingsKeys.mainPlayerId;

  static const _profile = {
    SettingsKeys.mainPlayerId,
    SettingsKeys.birthDate,
    SettingsKeys.foot,
    SettingsKeys.nationality,
    SettingsKeys.favoriteTeam,
    SettingsKeys.jerseyNumber,
  };

  static final _goal = RegExp(
      '^goal_\\d{4}_(${AnnualGoalKind.values.map((k) => k.name).join('|')})\$');

  /// Righe di `profile_goals.csv`, intestazione esclusa.
  static Future<List<List<String>>> rows() async {
    final prefs = await SharedPreferences.getInstance();
    final values = <String, String>{
      for (final key in _profile)
        if ((prefs.getString(key) ?? '').isNotEmpty) key: prefs.getString(key)!,
      // Gli obiettivi salvati quando la chiave non aveva ancora l'anno.
      for (final e
          in (await AnnualGoalTargets.load(AnnualGoalTargets.legacyYear))
              .entries)
        if (e.value > 0)
          'goal_${AnnualGoalTargets.legacyYear}_${e.key.name}': '${e.value}',
      for (final key in prefs.getKeys().where(_goal.hasMatch))
        if ((prefs.getInt(key) ?? 0) > 0) key: '${prefs.getInt(key)}',
    };
    return [
      for (final key in values.keys.toList()..sort()) [key, values[key]!],
    ];
  }

  /// Valore da salvare per [key], o null se chiave o valore non vanno bene.
  static Object? parse(String key, String value) {
    if (_goal.hasMatch(key)) {
      final n = int.tryParse(value);
      return n == null || n < 0 ? null : n;
    }
    if (!_profile.contains(key) || value.isEmpty) return null;
    // Excel riscrive le date a modo suo: meglio tenere quella nell'app.
    if (key == SettingsKeys.birthDate && parseBirthDate(value) == null) {
      return null;
    }
    return value;
  }

  static Future<void> write(Map<String, Object> values) async {
    final prefs = await SharedPreferences.getInstance();
    for (final e in values.entries) {
      final value = e.value;
      value is int
          ? await prefs.setInt(e.key, value)
          : await prefs.setString(e.key, value as String);
    }
  }
}
