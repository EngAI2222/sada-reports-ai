import 'dart:io';
import 'package:flutter/services.dart';

class AsrTranscriptionResult {
  final String text;
  final String lang;
  final double durationSeconds;
  final double elapsedSeconds;

  const AsrTranscriptionResult({
    required this.text,
    required this.lang,
    required this.durationSeconds,
    required this.elapsedSeconds,
  });
}

class LocalAsrService {
  static const MethodChannel _channel =
      MethodChannel('com.voiceflow.voice_report/asr');

  Future<void> startRecording({String lang = 'AR'}) async {
    if (Platform.isAndroid) {
      await _channel.invokeMethod<void>('startRecording');
      return;
    }
    throw UnsupportedError(
      'التسجيل المباشر متاح على Android فقط في هذه النسخة.\n'
      'استخدم نسخة Chrome (الويب) للتسجيل على الكمبيوتر.',
    );
  }

  Future<String> stopRecording() async {
    if (Platform.isAndroid) {
      final path = await _channel.invokeMethod<String>('stopRecording');
      if (path == null || path.isEmpty) {
        throw StateError('لم يتم حفظ ملف التسجيل الصوتي.');
      }
      return path;
    }
    throw UnsupportedError(
      'التسجيل المباشر متاح على Android فقط في هذه النسخة.',
    );
  }

  Future<AsrTranscriptionResult> transcribeWavFile({
    required String wavPath,
    required String lang,
  }) async {
    final normalizedLang = lang.toLowerCase() == 'en' ? 'en' : 'ar';

    if (Platform.isAndroid) {
      final modelsDir = await _prepareAndroidModels();
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'transcribeWav',
        {
          'wavPath': wavPath,
          'lang': normalizedLang,
          'modelsDir': modelsDir,
        },
      );
      if (res == null) {
        throw StateError('لم يُرجع محرك ONNX أي نتيجة.');
      }
      return AsrTranscriptionResult(
        text: (res['text'] ?? '').toString(),
        lang: normalizedLang.toUpperCase(),
        durationSeconds: (res['duration'] as num?)?.toDouble() ?? 0.0,
        elapsedSeconds: (res['elapsed'] as num?)?.toDouble() ?? 0.0,
      );
    }

    // Windows / Mac / Linux — غير مدعوم بعد
    throw UnsupportedError(
      'تفريغ الملفات الصوتية على سطح المكتب غير مفعّل بعد.\n'
      'استخدم نسخة Chrome (الويب) أو نسخة Android.',
    );
  }

  Future<String> _prepareAndroidModels() async {
    final baseDir =
        Directory('${Directory.systemTemp.parent.path}/onnx_models');
    for (final lang in ['ar', 'en']) {
      final langDir = Directory('${baseDir.path}/$lang');
      if (!await langDir.exists()) {
        await langDir.create(recursive: true);
      }
      for (final fileName in ['model_int8.onnx', 'vocab.json']) {
        final targetFile = File('${langDir.path}/$fileName');
        if (!await targetFile.exists()) {
          final byteData =
              await rootBundle.load('assets/models/$lang/$fileName');
          await targetFile.writeAsBytes(
            byteData.buffer.asUint8List(
              byteData.offsetInBytes,
              byteData.lengthInBytes,
            ),
            flush: true,
          );
        }
      }
    }
    return baseDir.path;
  }
}
