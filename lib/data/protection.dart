import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract final class Protection {
  static const local = 'EQH1';
  static const portable = 'EQB1';
  static const overhead = 4 + 16 + 12 + 16;
  static final _cipher = AesGcm.with256bits();
  static const _storage = FlutterSecureStorage();
  static const _alias = 'encqder.history.v1';

  static bool matches(List<int> bytes, String magic) =>
      bytes.length >= 4 && String.fromCharCodes(bytes.take(4)) == magic;

  static Future<SecretKey> deviceKey({required bool create}) async {
    final existing = await _storage.read(key: _alias);
    if (existing != null) return SecretKey(base64Decode(existing));
    if (!create) {
      throw StateError('History key unavailable. Restore a manual backup.');
    }
    final key = await _cipher.newSecretKey();
    await _storage.write(
      key: _alias,
      value: base64Encode(await key.extractBytes()),
    );
    return key;
  }

  static Future<Uint8List> seal(
    List<int> data,
    SecretKey key, {
    List<int>? salt,
  }) async {
    final header = [...(salt == null ? local : portable).codeUnits, ...?salt];
    final box = await _cipher.encrypt(data, secretKey: key, aad: header);
    return Uint8List.fromList([...header, ...box.concatenation()]);
  }

  static Future<Uint8List> open(
    List<int> data,
    SecretKey key, {
    int header = 4,
  }) async {
    if (data.length < header + 28) {
      throw const FormatException('Truncated encrypted file.');
    }
    final box = SecretBox.fromConcatenation(
      data.sublist(header),
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await _cipher.decrypt(box, secretKey: key, aad: data.sublist(0, header)),
    );
  }

  static Future<SecretKey> _derive(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKeyFromPassword(password: password, nonce: salt);

  static Future<Uint8List> export(Uint8List bytes, String password) =>
      Isolate.run(() async {
        if (password.length < 12) {
          throw const FormatException('Use at least 12 characters.');
        }
        final random = Random.secure();
        final salt = List.generate(16, (_) => random.nextInt(256));
        return seal(bytes, await _derive(password, salt), salt: salt);
      });

  static Future<Uint8List> restore(List<int> bytes, String password) =>
      Isolate.run(() async {
        if (bytes.length < overhead) {
          throw const FormatException('Incomplete encrypted backup.');
        }
        try {
          return await open(
            bytes,
            await _derive(password, bytes.sublist(4, 20)),
            header: 20,
          );
        } on SecretBoxAuthenticationError {
          throw const FormatException('Incorrect password or damaged backup.');
        }
      });
}
