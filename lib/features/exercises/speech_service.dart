import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Konuşma tanıma hazır olma durumu (spec bölüm 7, 19).
enum SpeechStatus {
  /// İngilizce (en_US) konuşma tanıma hazır.
  ready,

  /// Mikrofon izni reddedildi: mesaj ve "Ayarlara git" gösterilir.
  permissionDenied,

  /// Cihazda konuşma tanıma servisi yok / başlatılamadı.
  unavailable,
}

/// Konuşma tanıma soyutlaması (P8). Puan vermez, FSRS'e girmez, olay yazmaz.
abstract interface class SpeechRecognitionService {
  Future<SpeechStatus> checkAvailability();

  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onDone,
    void Function()? onError,
  });

  Future<void> stopListening();
}

class DeviceSpeechRecognitionService implements SpeechRecognitionService {
  DeviceSpeechRecognitionService({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  String _englishLocaleId = 'en_US';
  void Function()? _activeOnDone;
  void Function()? _activeOnError;

  @override
  Future<SpeechStatus> checkAvailability() async {
    try {
      var permissionError = false;
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _activeOnDone?.call();
          }
        },
        onError: (err) {
          if (err.errorMsg.toLowerCase().contains('permission')) {
            permissionError = true;
          }
          _activeOnError?.call();
        },
      );
      _initialized = available;

      if (!available) {
        final hasPerm = await _speech.hasPermission;
        if (permissionError || !hasPerm) {
          return SpeechStatus.permissionDenied;
        }
        return SpeechStatus.unavailable;
      }

      // Android'de locales() boş dönebilir ama en_US yine de çalışır.
      // Varsa en_US / en-* seç, yoksa varsayılan en_US ile devam et.
      try {
        final locales = await _speech.locales();
        final enUs = locales
            .where((l) => l.localeId.toLowerCase().replaceAll('-', '_') == 'en_us')
            .firstOrNull;
        final anyEn = locales
            .where((l) => l.localeId.toLowerCase().startsWith('en'))
            .firstOrNull;
        _englishLocaleId = enUs?.localeId ?? anyEn?.localeId ?? 'en_US';
      } catch (_) {
        _englishLocaleId = 'en_US';
      }

      return SpeechStatus.ready;
    } catch (_) {
      return SpeechStatus.unavailable;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onDone,
    void Function()? onError,
  }) async {
    _activeOnDone = onDone;
    _activeOnError = onError;

    try {
      if (!_initialized) {
        final status = await checkAvailability();
        if (status != SpeechStatus.ready) {
          onError?.call();
          return;
        }
      }
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: _englishLocaleId,
          listenFor: const Duration(seconds: 8),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
        onResult: (result) =>
            onResult(result.recognizedWords, result.finalResult),
      );
    } catch (_) {
      onError?.call();
    }
  }

  @override
  Future<void> stopListening() async {
    _activeOnDone = null;
    _activeOnError = null;
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {
      // Sessizce yok say.
    }
  }
}

final speechServiceProvider = Provider<SpeechRecognitionService>(
  (ref) => DeviceSpeechRecognitionService(),
);
