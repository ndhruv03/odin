import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStore {
  SecureStore._();

  static const _storage = FlutterSecureStorage();
  static const _apiKeyName = 'odin_api_key';
  static const _dataKeyName = 'odin_data_key';
  static const cipherPrefix = 'ODIN1:';

  static Future<String?> readApiKey() => _storage.read(key: _apiKeyName);

  static Future<void> writeApiKey(String apiKey) async {
    if (apiKey.isEmpty) {
      await _storage.delete(key: _apiKeyName);
      return;
    }
    await _storage.write(key: _apiKeyName, value: apiKey);
  }

  static Future<encrypt.Key> _dataKey() async {
    final existing = await _storage.read(key: _dataKeyName);
    if (existing != null && existing.isNotEmpty) {
      return encrypt.Key(base64Decode(existing));
    }

    final random = Random.secure();
    final bytes = Uint8List.fromList(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await _storage.write(key: _dataKeyName, value: base64Encode(bytes));
    return encrypt.Key(bytes);
  }

  static Future<String> encryptText(String plaintext) async {
    final key = await _dataKey();
    final iv = encrypt.IV.fromSecureRandom(16);
    final encrypter = encrypt.Encrypter(encrypt.AES(key));
    final encrypted = encrypter.encrypt(plaintext, iv: iv);
    return '$cipherPrefix${iv.base64}:${encrypted.base64}';
  }

  static Future<String> decryptText(String payload) async {
    if (!payload.startsWith(cipherPrefix)) {
      return payload;
    }

    final body = payload.substring(cipherPrefix.length);
    final separator = body.indexOf(':');
    if (separator <= 0) {
      throw const FormatException('Invalid encrypted payload');
    }

    final iv = encrypt.IV.fromBase64(body.substring(0, separator));
    final cipherText = body.substring(separator + 1);
    final key = await _dataKey();
    final encrypter = encrypt.Encrypter(encrypt.AES(key));
    return encrypter.decrypt64(cipherText, iv: iv);
  }
}
