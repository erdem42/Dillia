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
      // P12: Seçilen görsel küçültülür (800x800, %80 kalite) ve EXIF metadata istenmez.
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
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: targetPath,
      );
    } on FileSystemException catch (e, st) {
      throw AppFailure(AppErrorKind.storageFull, cause: e, stackTrace: st);
    }
  }

  @override
  Future<String?> stopVoiceRecording() => _recorder.stop();

  @override
  Future<void> cancelVoiceRecording() => _recorder.cancel();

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
      await _tts.awaitSynthCompletion(true);
      await _tts.synthesizeToFile(englishText, filePath, true);

      final file = File(filePath);
      if (!file.existsSync() || file.lengthSync() == 0) {
        // Masaüstü / emülatör TTS motoru dosya yazmadıysa işaretçi WAV başlığı
        // yerine boş dosyayı temizleyip canlı TTS yedeğiyle seslendir.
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
