import 'package:flutter/material.dart';
import 'package:fox/models/note_colors.dart';
import 'package:fox/services/settings_service.dart';

/// Owns the effective light/dark mode and the accent colour.
///
/// The app follows the system brightness at launch and while open. A tap sets
/// a session-only override; [load] never restores a theme from storage, so a
/// relaunch follows the system again.
class ThemeProvider extends ChangeNotifier with WidgetsBindingObserver {
  ThemeProvider({SettingsService? settingsRepository})
      : _settingsRepository = settingsRepository ?? SettingsService() {
    _lastEffective = effectiveBrightness;
    WidgetsBinding.instance.addObserver(this);
  }

  final SettingsService _settingsRepository;
  Color _accentColor = accentColorOptions.first;
  Brightness? _override;
  late Brightness _lastEffective;

  Color get accentColor => _accentColor;

  /// Effective brightness: the session override, or the system brightness when
  /// no tap has happened this session.
  Brightness get effectiveBrightness => _override ?? _systemBrightness();

  /// Effective theme mode, always a concrete light or dark (never system).
  ThemeMode get themeMode =>
      effectiveBrightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light;

  static Brightness _systemBrightness() =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  /// Load persisted preferences. The theme mode is deliberately not persisted:
  /// every launch follows the system brightness.
  Future<void> load() async {
    try {
      final accentColor = parseHexColor(_settingsRepository.getAccentColor());
      if (accentColor != null) _accentColor = accentColor;
    } catch (e) {
      // Loading is best effort: fall back to the default accent in memory.
      debugPrint('ThemeProvider: failed to load theme: $e');
    }
  }

  @override
  void didChangePlatformBrightness() {
    final effective = effectiveBrightness;
    if (effective == _lastEffective) return;
    _lastEffective = effective;
    notifyListeners();
  }

  /// Flip to the other mode for this session only. The override is not
  /// persisted, so the next launch follows the system again.
  void toggleTheme() {
    _override = effectiveBrightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    _lastEffective = effectiveBrightness;
    notifyListeners();
  }

  /// Set a new accent colour and persist it. Returns false when the write
  /// failed; the colour still applies for the rest of the session.
  Future<bool> setAccentColor(Color color) async {
    _accentColor = color;
    var saved = true;
    try {
      await _settingsRepository.setAccentColor(colorToHex(color));
    } catch (e) {
      saved = false;
      debugPrint('ThemeProvider: failed to persist accent color: $e');
    }
    notifyListeners();
    return saved;
  }

  /// Icon for the effective mode: a moon in dark mode, a sun in light mode.
  IconData getThemeIcon() {
    return effectiveBrightness == Brightness.dark
        ? Icons.nightlight_round
        : Icons.wb_sunny_outlined;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
