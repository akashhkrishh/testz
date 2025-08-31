import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../providers/settings_provider.dart';

class SoundService {
  static final SoundService _instance = SoundService._internal();
  factory SoundService() => _instance;
  SoundService._internal();

  final AudioPlayer _correctPlayer = AudioPlayer();
  final AudioPlayer _incorrectPlayer = AudioPlayer();
  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    await _correctPlayer.setVolume(0.7); // Slightly lower than background music
    await _incorrectPlayer.setVolume(0.7);
    _isInitialized = true;
  }

  Future<void> playCorrectSound() async {
    try {
      await initialize();
      await _correctPlayer.play(AssetSource('correct.mp3'));
    } catch (e) {
      if (kDebugMode) {
        print('Error playing correct sound: $e');
      }
    }
  }

  Future<void> playIncorrectSound() async {
    try {
      await initialize();
      await _incorrectPlayer.play(AssetSource('incorrect.mp3'));
    } catch (e) {
      if (kDebugMode) {
        print('Error playing incorrect sound: $e');
      }
    }
  }

  Future<void> dispose() async {
    await _correctPlayer.dispose();
    await _incorrectPlayer.dispose();
    _isInitialized = false;
  }
} 