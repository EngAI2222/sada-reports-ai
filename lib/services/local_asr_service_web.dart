import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'audio_file_picker_web.dart';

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
  JSObject? _recognition;
  final List<String> _finalChunks = [];
  DateTime? _startTime;

  Future<void> startRecording({String lang = 'AR'}) async {
    final ctor = globalContext['webkitSpeechRecognition'] ??
        globalContext['SpeechRecognition'];
    if (ctor == null) {
      throw UnsupportedError('استخدم متصفح Google Chrome للتسجيل المباشر.');
    }

    _finalChunks.clear();
    _startTime = DateTime.now();

    final rec = (ctor as JSFunction).callAsConstructor<JSObject>();
    rec['lang'] = (lang.toUpperCase() == 'EN' ? 'en-US' : 'ar-SA').toJS;
    rec['continuous'] = true.toJS;
    rec['interimResults'] = false.toJS;

    rec['onresult'] = ((JSObject event) {
      final results = event['results'] as JSObject?;
      if (results == null) return;
      final startIdx = (event['resultIndex'] as JSNumber?)?.toDartInt ?? 0;
      final len = (results['length'] as JSNumber?)?.toDartInt ?? 0;

      for (int i = startIdx; i < len; i++) {
        final item = results.callMethod<JSObject?>('item'.toJS, i.toJS);
        final isFinal = (item?['isFinal'] as JSBoolean?)?.toDart ?? false;
        if (isFinal && item != null) {
          final alt = item.callMethod<JSObject?>('item'.toJS, 0.toJS);
          final transcript =
              (alt?['transcript'] as JSString?)?.toDart.trim() ?? '';
          if (transcript.isNotEmpty) {
            if (_finalChunks.isNotEmpty &&
                transcript.startsWith(_finalChunks.last)) {
              _finalChunks[_finalChunks.length - 1] = transcript;
            } else if (_finalChunks.isEmpty ||
                _finalChunks.last != transcript) {
              _finalChunks.add(transcript);
            }
          }
        }
      }
    }).toJS;

    rec['onerror'] = ((JSObject event) {}).toJS;
    _recognition = rec;
    rec.callMethod<JSAny?>('start'.toJS);
  }

  Future<String> stopRecording() async {
    try {
      _recognition?.callMethod<JSAny?>('stop'.toJS);
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return 'web_mic_session';
  }

  Future<AsrTranscriptionResult> transcribeWavFile({
    required String wavPath,
    required String lang,
  }) async {
    final normalizedLang = lang.toUpperCase() == 'EN' ? 'EN' : 'AR';

    if (wavPath.startsWith('web_server://')) {
      final data = await AudioFilePicker.uploadToLocalOnnxServer(
        normalizedLang.toLowerCase(),
      );
      return AsrTranscriptionResult(
        text: (data['text'] ?? '').toString(),
        lang: normalizedLang,
        durationSeconds: (data['duration'] as num?)?.toDouble() ?? 0.0,
        elapsedSeconds: (data['elapsed'] as num?)?.toDouble() ?? 0.0,
      );
    }

    final elapsed = _startTime == null
        ? 0.5
        : DateTime.now().difference(_startTime!).inMilliseconds / 1000.0;
    final text = _finalChunks.join(' ').trim();

    return AsrTranscriptionResult(
      text: text.isEmpty ? '(لم يتم التقاط كلام واضح)' : text,
      lang: normalizedLang,
      durationSeconds: double.parse(elapsed.toStringAsFixed(2)),
      elapsedSeconds: 0.12,
    );
  }
}
