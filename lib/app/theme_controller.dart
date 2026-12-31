import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppOption {
  dynamicColor(true),
  black(false),
  reduceMotion(false),
  haptics(true),
  startup(1),
  timeout(2);

  const AppOption(this.initial);
  final Object initial;
}

class ThemeController extends ChangeNotifier {
  ThemeController({
    ThemeMode initialMode = ThemeMode.system,
    SharedPreferencesAsync? preferences,
  }) : _themeMode = initialMode,
       _preferences = preferences ?? SharedPreferencesAsync();

  static const _preferenceKey = 'theme_mode';

  final SharedPreferencesAsync _preferences;
  ThemeMode _themeMode;

  final _options = <AppOption, Object>{};
  bool enabled(AppOption option) =>
      (_options[option] ?? option.initial) as bool;
  int number(AppOption option) => (_options[option] ?? option.initial) as int;
  Future<void> update(AppOption option, Object value) async {
    if (value is bool) {
      await _preferences.setBool(option.name, value);
    } else {
      await _preferences.setInt(option.name, value as int);
    }
    _options[option] = value;
    notifyListeners();
  }

  ThemeMode get themeMode => _themeMode;

  static Future<ThemeController> load({
    SharedPreferencesAsync? preferences,
  }) async {
    final prefs = preferences ?? SharedPreferencesAsync();
    final values = await prefs.getAll(
      allowList: {_preferenceKey, for (final o in AppOption.values) o.name},
    );
    final stored = values[_preferenceKey];
    final controller = ThemeController(
      initialMode: switch (stored) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      preferences: prefs,
    );
    for (final option in AppOption.values) {
      final value = values[option.name];
      if (value is bool && option.initial is bool ||
          value is int &&
              (option == AppOption.startup && value >= 0 && value <= 2 ||
                  option == AppOption.timeout && [1, 2, 5].contains(value))) {
        controller._options[option] = value!;
      }
    }
    return controller;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _preferences.setString(_preferenceKey, mode.name);
  }
}
