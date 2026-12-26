import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';

/// Kelime telaffuzunu seslendiren soyutlama (spec bölüm 3, 13, 18, 19).
/// - Geçerli bir yerel veya R2'den çıkarılmış ses dosyası varsa onu çalar.
/// - Dosya yoksa, yalnızca 16 baytlık yer tutucuysa veya çalınamazsa İngilizce
///   TTS motoruna düşer.
/// - Ses hiçbir koşulda uygulamayı çökertmez.
abstract class PronunciationPlayer {
  Future<void> speakEnglish(String text);

  Future<void> stop() async {}

  Future<void> playFileOrSpeak({
    String? localFilePath,
    required String fallbackText,
    bool allowTtsFallback = true,
  }) =>
      allowTtsFallback ? speakEnglish(fallbackText) : Future.value();

  /// Kelimenin kendi yerel ses dosyası ("Kendi sesim" / "Telefon sesi") veya
  /// R2'den indirilip açılmış paket sesi varsa onu çalar, yoksa İngilizce TTS okur.
  Future<void> playWord(ContentWord word) => playFileOrSpeak(
        localFilePath: word.sesKelime.isNotEmpty ? word.sesKelime : null,
        fallbackText: word.en,
      );

  /// Örnek cümlenin yerel/paket ses dosyası varsa onu, cümle yoksa kelimenin
  /// sesini, hiçbiri yoksa TTS üzerinden cümleyi okur.
  Future<void> playSentence(ContentWord word) {
    final hasExample = word.ornekEn != null && word.ornekEn!.trim().isNotEmpty;
    final path = (word.sesOrnek != null && word.sesOrnek!.isNotEmpty)
        ? word.sesOrnek
        : (!hasExample && word.sesKelime.isNotEmpty ? word.sesKelime : null);
    return playFileOrSpeak(
      localFilePath: path,
      fallbackText: hasExample ? word.ornekEn! : word.en,
    );
  }
}

class TtsPronunciationPlayer extends PronunciationPlayer {
  TtsPronunciationPlayer({
    FlutterTts? tts,
    AudioPlayer? audioPlayer,
    this.mediaFileResolver,
  })  : _tts = tts ?? FlutterTts(),
        _injectedPlayer = audioPlayer;

  final FlutterTts _tts;
  final AudioPlayer? _injectedPlayer;
  final File? Function(String? pathOrName)? mediaFileResolver;
  AudioPlayer? _lazyPlayer;
  bool _configured = false;

  /// Deneme paketindeki 16 baytlık boş MP3 çerçevesini tespit eder;
  /// gerçek ses dosyası gelene kadar sessiz kalmak yerine TTS'e düşmesini sağlar.
  static bool isPlaceholderStubAudio(File file) {
    try {
      final len = file.lengthSync();
      if (len <= 0) return true;
      if (len <= 24) {
        final bytes = file.readAsBytesSync();
        if (bytes.length == 16 &&
            bytes[0] == 0xFF &&
            bytes[1] == 0xFB &&
            bytes.sublist(4).every((b) => b == 0)) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return true;
    }
  }

  File? _resolvePlayableFile(String? pathOrName) {
    if (pathOrName == null || pathOrName.isEmpty) return null;
    final resolver = mediaFileResolver;
    final resolved =
        resolver != null ? resolver(pathOrName) : File(pathOrName);
    if (resolved == null || !resolved.existsSync()) return null;
    if (isPlaceholderStubAudio(resolved)) return null;
    return resolved;
  }

  @override
  Future<void> playFileOrSpeak({
    String? localFilePath,
    required String fallbackText,
    bool allowTtsFallback = true,
  }) async {
    final resolved = _resolvePlayableFile(localFilePath);
    if (resolved != null) {
      try {
        final player = _injectedPlayer ?? (_lazyPlayer ??= AudioPlayer());
        await player.stop();
        await player.play(DeviceFileSource(resolved.path));
        return;
      } catch (_) {
        // Dosya bozuksa ve izin verildiyse TTS'e düşer (spec bölüm 19).
      }
    }
    if (allowTtsFallback) {
      await speakEnglish(fallbackText);
    }
  }

  @override
  Future<void> stop() async {
    try {
      await (_injectedPlayer ?? _lazyPlayer)?.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
  }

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

final pronunciationPlayerProvider = Provider<PronunciationPlayer>((ref) {
  final updater = ref.watch(contentUpdaterProvider);
  return TtsPronunciationPlayer(
    mediaFileResolver: updater?.resolveAudioFile,
  );
});
