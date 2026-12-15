import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Kelime telaffuzunu seslendiren soyutlama.
/// MP3 paketleri P16'da R2 ile geldiğinde dosya oynatıcı buraya bağlanır;
/// şimdilik cihazın İngilizce TTS motorunu güvenli biçimde kullanır.
abstract interface class PronunciationPlayer {
  Future<void> speakEnglish(String text);
}

class TtsPronunciationPlayer implements PronunciationPlayer {
  TtsPronunciationPlayer({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _configured = false;

  @override
  Future<void> speakEnglish(String text) async {
    try {
      if (!_configured) {
        for (final lang in const ['en-US', 'en-GB', 'en']) {
          final ok = await _tts.isLanguageAvailable(lang);
          if (ok == true || ok == 1) {
            await _tts.setLanguage(lang);
            break;
          }
        }
        await _tts.setSpeechRate(0.48);
        _configured = true;
      }
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // Spec bölüm 19: ses çalınamazsa uygulama çökmez, sessiz kalır.
    }
  }
}

final pronunciationPlayerProvider = Provider<PronunciationPlayer>(
  (ref) => TtsPronunciationPlayer(),
);
