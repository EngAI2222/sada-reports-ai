import 'dart:async';
import 'package:flutter/services.dart';

class PickedAudioFile {
  final String name;
  final String path;
  final Uint8List? bytes;

  const PickedAudioFile({
    required this.name,
    required this.path,
    this.bytes,
  });
}

class AudioFilePicker {
  static const MethodChannel _channel =
      MethodChannel('com.voiceflow.voice_report/asr');

  static Future<PickedAudioFile?> pickAudioFile() async {
    final path = await _channel.invokeMethod<String>('pickAudioFile');
    if (path == null || path.isEmpty) return null;
    final name = path.split(RegExp(r'[/\\]')).last;
    return PickedAudioFile(name: name, path: path);
  }

  static Future uploadToLocalOnnxServer(
      String lang) async {
    throw UnsupportedError('غير مستخدم على Android');
  }
}
