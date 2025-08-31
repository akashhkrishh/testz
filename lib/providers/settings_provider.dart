import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/background_music_service.dart';

class SettingsProvider with ChangeNotifier {
  static const String _themeModeKey = 'theme_mode';
  static const String _fontScaleKey = 'font_scale';
  static const String _isMusicEnabledKey = 'is_music_enabled';
  static const String _isSfxEnabledKey = 'is_sfx_enabled';

  late SharedPreferences _prefs;
  bool _isInitialized = false;
  final BackgroundMusicService _musicService = BackgroundMusicService();

  ThemeMode _themeMode = ThemeMode.system;
  double _fontScale = 1.0;
  bool _isMusicEnabled = true;
  bool _isSfxEnabled = true;

  // Getters
  ThemeMode get themeMode => _themeMode;
  double get fontScale => _fontScale;
  bool get isMusicEnabled => _isMusicEnabled;
  bool get isSfxEnabled => _isSfxEnabled;
  bool get isInitialized => _isInitialized;

  // Initialize settings from SharedPreferences
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    
    // Load theme mode
    final themeModeString = _prefs.getString(_themeModeKey);
    if (themeModeString != null) {
      _themeMode = ThemeMode.values.firstWhere(
        (e) => e.toString() == themeModeString,
        orElse: () => ThemeMode.system,
      );
    }

    // Load font scale
    _fontScale = _prefs.getDouble(_fontScaleKey) ?? 1.0;

    // Load audio settings
    _isMusicEnabled = _prefs.getBool(_isMusicEnabledKey) ?? true;
    _isSfxEnabled = _prefs.getBool(_isSfxEnabledKey) ?? true;

    _isInitialized = true;
    
    // Start background music if enabled
    if (_isMusicEnabled) {
      await _musicService.playBackgroundMusic();
    }
    
    notifyListeners();
  }

  // Save theme mode
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _prefs.setString(_themeModeKey, mode.toString());
    notifyListeners();
  }

  // Save font scale
  Future<void> setFontScale(double scale) async {
    _fontScale = scale;
    await _prefs.setDouble(_fontScaleKey, scale);
    notifyListeners();
  }

  // Save music setting
  Future<void> setMusicEnabled(bool enabled) async {
    _isMusicEnabled = enabled;
    await _prefs.setBool(_isMusicEnabledKey, enabled);
    
    // Play or stop background music based on setting
    if (enabled) {
      await _musicService.playBackgroundMusic();
    } else {
      await _musicService.stopBackgroundMusic();
    }
    
    notifyListeners();
  }

  // Save SFX setting
  Future<void> setSfxEnabled(bool enabled) async {
    _isSfxEnabled = enabled;
    await _prefs.setBool(_isSfxEnabledKey, enabled);
    notifyListeners();
  }

  // Clean up resources
  void dispose() {
    _musicService.dispose();
    super.dispose();
  }
}
