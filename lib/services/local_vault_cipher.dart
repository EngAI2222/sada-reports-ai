import 'dart:convert';
import 'dart:typed_data';

class LocalVaultCipher {
  static const String _magicPrefix = 'SADA_VAULT_V1:';
  static final Uint8List _secretKey = utf8.encode(
    const String.fromEnvironment('VAULT_SECRET_KEY',
        defaultValue: 'dev-placeholder-key'),
  );

  static String encryptText(String plainText) {
    final rawBytes = utf8.encode(plainText);
    final cipherBytes = Uint8List(rawBytes.length);
    int checksum = 0x5A3C;

    for (int i = 0; i < rawBytes.length; i++) {
      final b = rawBytes[i];
      checksum = ((checksum << 5) + checksum + b) & 0xFFFFFFFF;
      final k = _secretKey[i % _secretKey.length] ^ ((i * 31 + 17) & 0xFF);
      cipherBytes[i] = b ^ k;
    }

    final payloadB64 = base64Encode(cipherBytes);
    final sigHex = checksum.toRadixString(16).padLeft(8, '0');
    return '$_magicPrefix$sigHex:$payloadB64';
  }

  static String decryptText(String storedContent) {
    final trimmed = storedContent.trim();
    // التوافق العكسي مع الملفات النصية غير المشفرة السابقة
    if (!trimmed.startsWith(_magicPrefix)) {
      return trimmed;
    }

    final rest = trimmed.substring(_magicPrefix.length);
    final sepIdx = rest.indexOf(':');
    if (sepIdx <= 0) {
      throw const FormatException('تنسيق الحزمة المشفرة غير صالح.');
    }

    final expectedSig = rest.substring(0, sepIdx);
    final payloadB64 = rest.substring(sepIdx + 1);
    final cipherBytes = base64Decode(payloadB64);
    final plainBytes = Uint8List(cipherBytes.length);
    int checksum = 0x5A3C;

    for (int i = 0; i < cipherBytes.length; i++) {
      final k = _secretKey[i % _secretKey.length] ^ ((i * 31 + 17) & 0xFF);
      final b = cipherBytes[i] ^ k;
      plainBytes[i] = b;
      checksum = ((checksum << 5) + checksum + b) & 0xFFFFFFFF;
    }

    final actualSig = checksum.toRadixString(16).padLeft(8, '0');
    if (actualSig != expectedSig) {
      throw const FormatException('فشل التحقق من سلامة البيانات المشفرة.');
    }

    return utf8.decode(plainBytes);
  }
}
