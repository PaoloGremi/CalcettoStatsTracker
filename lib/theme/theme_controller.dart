import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Gestisce le scelte di aspetto (tema chiaro/scuro e decorazioni festive) e
/// le persiste in SharedPreferences.
///
/// La palette vive in [AppTheme] come stato statico: qui la si aggiorna e si
/// notifica l'app, che ricostruisce l'intero albero (vedi `CalcettoApp`).
class ThemeController extends ChangeNotifier {
  static const prefsKey = 'theme_light';
  static const decorationsKey = 'seasonal_decorations';

  bool get isLight => AppTheme.isLight;

  /// Decorazioni di Natale, Pasqua, estate e Halloween: accese di base.
  bool get decorations => _decorations;
  bool _decorations = true;

  /// Da chiamare in `main()` prima di `runApp`.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    AppTheme.isLight = prefs.getBool(prefsKey) ?? false;
    _decorations = prefs.getBool(decorationsKey) ?? true;
  }

  Future<void> setLight(bool value) async {
    if (value == AppTheme.isLight) return;
    AppTheme.isLight = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefsKey, value);
  }

  Future<void> setDecorations(bool value) async {
    if (value == _decorations) return;
    _decorations = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(decorationsKey, value);
  }
}
