import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../database/database_providers.dart';
import '../error/app_failure.dart';

/// Kendi kelimeleri için yerel görsel küçültme/kaydetme, mikrofonla kısa ses
/// kaydı ve TTS'ten dosyaya çevirme soyutlaması (spec bölüm 13, 19, 20, P12).
///
/// Tüm dosyalar yalnızca uygulamanın kendi yerel klasöründe (`user_media/`)
/// saklanır ve buluta kesinlikle yüklenmez.
abstract interface class LocalMediaService {
  Future<String?> pickAndSaveImage({
    required String wordId,
    required bool fromCamera,
  });

  Future<bool> hasMicrophonePermission();

  Future<void> startVoiceRecording(String targetPath);

  Future<String?> stopVoiceRecording();

  Future<void> cancelVoiceRecording();

  Future<String> createRecordingTargetPath(String wordId);

  Future<String> synthesizeTtsToFile({
    required String wordId,
    required String englishText,
  });
}

class DeviceLocalMediaService implements LocalMediaService {
  DeviceLocalMediaService({
    Directory? baseDirectory,
    ImagePicker? imagePicker,
    AudioRecorder? recorder,
    FlutterTts? tts,
  })  : _baseDir = baseDirectory,
        _picker = imagePicker ?? ImagePicker(),
        _recorder = recorder ?? AudioRecorder(),
        _tts = tts ?? FlutterTts();

  final Directory? _baseDir;
  final ImagePicker _picker;
  final AudioRecorder _recorder;
  final FlutterTts _tts;
  String? _activeRecordingPath;

  Future<Directory> _mediaDir() async {
    final root = _baseDir ?? await getApplicationSupportDirectory();
    final dir = Directory(p.join(root.path, 'user_media'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  @override
  Future<String?> pickAndSaveImage({
    required String wordId,
    required bool fromCamera,
  }) async {
    try {
      final picked = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      final dir = await _mediaDir();
      final ext = p.extension(picked.path).isNotEmpty
          ? p.extension(picked.path)
          : '.jpg';
      final file = File(
        p.join(
          dir.path,
          'img_${wordId}_${DateTime.now().millisecondsSinceEpoch}$ext',
        ),
      );
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on FileSystemException catch (e, st) {
      throw AppFailure(AppErrorKind.storageFull, cause: e, stackTrace: st);
    } on PlatformException catch (e, st) {
      final code = e.code.toLowerCase();
      if (code.contains('space') || code.contains('storage')) {
        throw AppFailure(AppErrorKind.storageFull, cause: e, stackTrace: st);
      }
      return null;
    }
  }

  @override
  Future<bool> hasMicrophonePermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String> createRecordingTargetPath(String wordId) async {
    final dir = await _mediaDir();
    return p.join(
      dir.path,
      'rec_${wordId}_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
  }

  @override
  Future<void> startVoiceRecording(String targetPath) async {
    try {
      try {
        await _tts.stop();
      } catch (_) {}

      if (await _recorder.isRecording()) {
        await _recorder.cancel();
      }

      // Android telefon mikrofonları çoğunlukla mono (numChannels: 1) kabul eder;
      // varsayılan stereo (2 kanal) PCM okuyucu birçok telefonda hata verir.
      // Ayrıca Android MediaRecorder (`useLegacy: true`) + `manageBluetooth: false`
      // tüm Android cihazlarda kararlı .m4a çıktısı üretir.
      try {
        _activeRecordingPath = targetPath;
        await _recorder.start(
          RecordConfig(
            encoder: AudioEncoder.aacLc,
            numChannels: 1,
            sampleRate: 44100,
            bitRate: 96000,
            androidConfig: AndroidRecordConfig(
              useLegacy: Platform.isAndroid,
              manageBluetooth: false,
              audioSource: AndroidAudioSource.mic,
            ),
          ),
          path: targetPath,
        );
      } on Object {
        // AAC donanım kodlayıcısı sorun çıkarırsa evrensel mono WAV yedeğine geç.
        final wavPath = p.setExtension(targetPath, '.wav');
        _activeRecordingPath = wavPath;
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            numChannels: 1,
            sampleRate: 16000,
            androidConfig: AndroidRecordConfig(
              useLegacy: false,
              manageBluetooth: false,
              audioSource: AndroidAudioSource.mic,
            ),
          ),
          path: wavPath,
        );
      }
    } on FileSystemException catch (e, st) {
      _activeRecordingPath = null;
      throw AppFailure(AppErrorKind.storageFull, cause: e, stackTrace: st);
    } on Object catch (e, st) {
      _activeRecordingPath = null;
      throw AppFailure(AppErrorKind.saveFailed, cause: e, stackTrace: st);
    }
  }

  @override
  Future<String?> stopVoiceRecording() async {
    try {
      final outPath = await _recorder.stop() ?? _activeRecordingPath;
      _activeRecordingPath = null;
      if (outPath == null || outPath.isEmpty) {
        throw const AppFailure(AppErrorKind.saveFailed);
      }
      final file = File(outPath);
      if (!file.existsSync() || file.lengthSync() == 0) {
        throw const AppFailure(AppErrorKind.saveFailed);
      }
      return outPath;
    } on AppFailure {
      rethrow;
    } on Object catch (e, st) {
      _activeRecordingPath = null;
      throw AppFailure(AppErrorKind.saveFailed, cause: e, stackTrace: st);
    }
  }

  @override
  Future<void> cancelVoiceRecording() async {
    _activeRecordingPath = null;
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  @override
  Future<String> synthesizeTtsToFile({
    required String wordId,
    required String englishText,
  }) async {
    try {
      final dir = await _mediaDir();
      final filePath = p.join(
        dir.path,
        'tts_${wordId}_${DateTime.now().millisecondsSinceEpoch}.wav',
      );
      for (final lang in const ['en-US', 'en-GB', 'en']) {
        final ok = await _tts.isLanguageAvailable(lang);
        if (ok == true || ok == 1) {
          await _tts.setLanguage(lang);
          break;
        }
      }
      await _tts.setSpeechRate(0.48);

      // flutter_tts Android eklentisinde awaitSynthCompletion(true) hata durumunda
      // veya çok kısa kelimelerde kilitlenebildiği için güvenli Completer + zaman aşımı kullanıyoruz.
      await _tts.awaitSynthCompletion(false);
      final done = Completer<void>();
      _tts.setCompletionHandler(() {
        if (!done.isCompleted) done.complete();
      });
      _tts.setErrorHandler((_) {
        if (!done.isCompleted) done.complete();
      });

      await _tts.synthesizeToFile(englishText, filePath, true);

      final file = File(filePath);
      final deadline = DateTime.now().add(const Duration(milliseconds: 2800));
      while (!done.isCompleted && DateTime.now().isBefore(deadline)) {
        if (file.existsSync() && file.lengthSync() > 64) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }

      if (!file.existsSync() || file.lengthSync() == 0) {
        await _tts.speak(englishText);
      }
      return filePath;
    } on FileSystemException catch (e, st) {
      throw AppFailure(AppErrorKind.storageFull, cause: e, stackTrace: st);
    }
  }
}

final localMediaServiceProvider = Provider<LocalMediaService>(
  (ref) => DeviceLocalMediaService(
    baseDirectory: ref.watch(appSupportDirectoryProvider),
  ),
);
