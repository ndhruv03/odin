import 'dart:io';

import 'secure_store.dart';

class EncryptedFileStore {
  EncryptedFileStore._();

  static Future<String> read(File file) async {
    if (!await file.exists()) return '';
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return '';
    return SecureStore.decryptText(raw);
  }

  static Future<void> write(File file, String plaintext) async {
    final encrypted = await SecureStore.encryptText(plaintext);
    await file.writeAsString(encrypted, flush: true);
  }
}
