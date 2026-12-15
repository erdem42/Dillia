import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Konuşma tanıma hazır olma durumu (spec bölüm 7, 19).
enum SpeechStatus {
  /// İngilizce (en_US) konuşma tanıma hazır.
  ready,

  /// Mikrofon izni reddedildi: bir kez mesaj ve "Ayarlara git" gösterilir.
  permissionDenied,

  /// İnternet veya İngilizce konuşma paketi yok: Söyle hiç gösterilmez.
  unavailable,
}

/// Konuşma tanıma soyutlaması (P8). Puan vermez, FSRS'e girmez, olay yazmaz.
abstract interface class SpeechRecognitionService {
  Future<SpeechStatus> checkAvailability();

  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onError,
  });

  Future<void> stopListening();
}

class DeviceSpeechRecognitionService implements SpeechRecognitionService {
  DeviceSpeechRecognitionService({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;

  @override
  Future<SpeechStatus> checkAvailability() async {
    try {
      var permissionError = false;
      final available = await _speech.initialize(
        onError: (err) {
          if (err.errorMsg.toLowerCase().contains('permission')) {
            permissionError = true;
          }
        },
      );
      _initialized = available;

      if (permissionError || !(await _speech.hasPermission)) {
        return SpeechStatus.permissionDenied;
      }
      if (!available) return SpeechStatus.unavailable;

      final locales = await _speech.locales();
      final hasEnglish = locales.any(
        (l) => l.localeId.toLowerCase().startsWith('en'),
      );
      return hasEnglish ? SpeechStatus.ready : SpeechStatus.unavailable;
    } catch (_) {
      return SpeechStatus.unavailable;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onError,
  }) async {
    try {
      if (!_initialized) {
        final status = await checkAvailability();
        if (status != SpeechStatus.ready) {
          onError?.call();
          return;
        }
      }
      await _speech.listen(
        listenOptions: SpeechListenOptions(localeId: 'en_US'),
        onResult: (result) =>
            onResult(result.recognizedWords, result.finalResult),
      );
    } catch (_) {
      onError?.call();
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _speech.stop();
    } catch (_) {
      // Sessizce yok say.
    }
  }
}

final speechServiceProvider = Provider<SpeechRecognitionService>(
  (ref) => DeviceSpeechRecognitionService(),
);
