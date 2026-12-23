import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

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
  static Future<PickedAudioFile?> pickAudioFile() async {
    final completer = Completer<PickedAudioFile?>();
    final document = globalContext['document'] as JSObject;
    final input =
        document.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
    input['type'] = 'file'.toJS;
    input['accept'] = 'audio/*,.wav,.mp3,.m4a,.ogg'.toJS;

    input['onchange'] = ((JSObject event) {
      final files = input['files'] as JSObject?;
      final len = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
      if (len == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files!.callMethod<JSObject>('item'.toJS, 0.toJS);
      final fileName = (file['name'] as JSString?)?.toDart ?? 'audio.wav';

      globalContext['_sadaSelectedWebFile'] = file;

      if (!completer.isCompleted) {
        completer.complete(
          PickedAudioFile(name: fileName, path: 'web_server://$fileName'),
        );
      }
    }).toJS;

    input.callMethod<JSAny?>('click'.toJS);
    return completer.future;
  }

  static Future uploadToLocalOnnxServer(
      String lang) async {
    final file = globalContext['_sadaSelectedWebFile'] as JSObject?;
    if (file == null) {
      throw StateError('ظ„ظ… ظٹطھظ… ط§ط®طھظٹط§ط± ط£ظٹ ظ…ظ„ظپ طµظˆطھظٹ.');
    }

    final formDataCtor = globalContext['FormData'] as JSFunction;
    final formData = formDataCtor.callAsConstructor<JSObject>();
    formData.callMethod<JSAny?>('append'.toJS, 'file'.toJS, file);
    formData.callMethod<JSAny?>('append'.toJS, 'lang'.toJS, lang.toJS);

    final init = JSObject();
    init['method'] = 'POST'.toJS;
    init['body'] = formData;

    final fetchPromise = globalContext.callMethod<JSPromise<JSObject>>(
      'fetch'.toJS,
      'http://127.0.0.1:8001/transcribe'.toJS,
      init,
    );
    final response = await fetchPromise.toDart;
    final textPromise = response.callMethod<JSPromise<JSString>>('text'.toJS);
    final rawJson = (await textPromise.toDart).toDart;

    final decoded = jsonDecode(rawJson);
    if (decoded is Map<String, dynamic>) {
      if (decoded.containsKey('error')) {
        throw StateError(decoded['error'].toString());
      }
      return decoded;
    }
    throw StateError('ط§ط³طھط¬ط§ط¨ط© ط؛ظٹط± طµط§ظ„ط­ط© ظ…ظ† ط®ط§ط¯ظ… ط§ظ„طھظپط±ظٹط؛ ط§ظ„ظ…ط­ظ„ظٹ.');
  }
}
