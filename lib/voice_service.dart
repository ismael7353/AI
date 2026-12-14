import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

/// Service de synthèse vocale locale (TTS).
/// Annonce les messages reçus sans utiliser de tokens IA.
class VoiceService {
  VoiceService._();

  static final VoiceService instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();

  bool _isEnabled = false;
  bool _isSpeaking = false;
  String _language = 'fr-FR';

  bool get isEnabled => _isEnabled;
  bool get isSpeaking => _isSpeaking;

  Future<void> init() async {
    await _tts.setLanguage(_language);
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);

    _tts.setStartHandler(() {
      _isSpeaking = true;
    });
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
    });
    _tts.setErrorHandler((message) {
      _isSpeaking = false;
    });
  }

  /// Active/désactive le mode vocal.
  Future<void> setEnabled(bool enabled) async {
    _isEnabled = enabled;
    if (!enabled) {
      await _tts.stop();
    }
  }

  /// Annonce un message reçu (ex: "Vous avez reçu un message de Jean qui dit Bonjour").
  Future<void> announceMessage({
    required String contactName,
    required String messagePreview,
  }) async {
    if (!_isEnabled || _isSpeaking) return;

    // Texte court pour économiser la synthèse vocale locale
    final text =
        'Vous avez reçu un message de $contactName qui dit $messagePreview. Voulez-vous que je réponde ?';

    await _tts.speak(text);
  }

  /// Annonce une action simple (ex: "Réponse envoyée").
  Future<void> speak(String text) async {
    if (!_isEnabled || _isSpeaking) return;
    await _tts.speak(text);
  }

  /// Arrête toute parole en cours.
  Future<void> stop() async {
    await _tts.stop();
    _isSpeaking = false;
  }

  /// Libère les ressources.
  Future<void> dispose() async {
    await _tts.stop();
    await _tts.awaitSpeakCompletion(true);
  }
}