import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/settings_controller.dart';

/// UI sound effects. File names match `assets/sounds/<name>.wav`.
enum Sfx { sale, expense, delete, undo, error }

/// Plays sounds and vibrations, respecting the user's settings. Failures are
/// swallowed: feedback must never break saving data.
class AppFeedback {
  AppFeedback(this._settings);

  final SettingsController _settings;
  final Map<Sfx, AudioPlayer> _players = {};

  void play(Sfx sfx) {
    if (_settings.vibration) _vibrate(sfx);
    if (_settings.sounds) _playSound(sfx);
  }

  /// A light tick for selections (tabs, chips).
  void tap() {
    if (_settings.vibration) HapticFeedback.selectionClick();
  }

  Future<void> _playSound(Sfx sfx) async {
    try {
      final player = _players[sfx] ??= AudioPlayer()
        ..setReleaseMode(ReleaseMode.stop)
        ..setPlayerMode(PlayerMode.mediaPlayer);
      await player.stop();
      await player.play(AssetSource('sounds/${sfx.name}.wav'), volume: 0.8);
    } catch (e) {
      debugPrint('Sound failed: $e');
    }
  }

  void _vibrate(Sfx sfx) {
    switch (sfx) {
      case Sfx.sale:
        HapticFeedback.mediumImpact();
      case Sfx.expense:
      case Sfx.undo:
        HapticFeedback.lightImpact();
      case Sfx.delete:
      case Sfx.error:
        HapticFeedback.heavyImpact();
    }
  }

  Future<void> dispose() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    _players.clear();
  }
}
