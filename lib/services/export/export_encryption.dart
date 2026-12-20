import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class ExportDecryptionException implements Exception {
  const ExportDecryptionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Password container for an encrypted export: one JSON object holding the
/// header, salt, nonce, tag and ciphertext. The header carries the iteration
/// count actually used, so raising [defaultIterations] still opens old files.
class ExportEncryption {
  ExportEncryption._();

  static const int defaultIterations = 120000;

  static const String formatId = 'fox-encrypted';

  static const int _version = 1;

  static const String _magic = '{"format":"$formatId"';

  static const ExportDecryptionException _unreadableHeader =
      ExportDecryptionException(
    'This encrypted backup has an unreadable header.',
  );

  static bool isEncrypted(List<int> bytes) {
    if (bytes.length < _magic.length) return false;
    return utf8.decode(bytes.sublist(0, _magic.length), allowMalformed: true) ==
        _magic;
  }

  static Future<Uint8List> seal(
    List<int> payload,
    String passphrase, {
    int iterations = defaultIterations,
  }) async {
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _deriveKey(passphrase, salt, iterations);
    final box = await AesGcm.with256bits().encrypt(
      payload,
      secretKey: key,
      nonce: nonce,
    );
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': formatId,
          'version': _version,
          'kdf': 'pbkdf2-hmac-sha256',
          'iterations': iterations,
          'salt': base64Encode(salt),
          'nonce': base64Encode(nonce),
          'cipherText': base64Encode(box.cipherText),
          'mac': base64Encode(box.mac.bytes),
        }),
      ),
    );
  }

  static Future<Uint8List> unseal(
    List<int> container,
    String passphrase,
  ) async {
    final header = _readHeader(container);
    try {
      final key = await _deriveKey(passphrase, header.salt, header.iterations);
      return Uint8List.fromList(
        await AesGcm.with256bits().decrypt(header.box, secretKey: key),
      );
    } on SecretBoxAuthenticationError {
      throw const ExportDecryptionException(
        'Wrong passphrase, or the backup is damaged.',
      );
    }
  }

  static ({int iterations, List<int> salt, SecretBox box}) _readHeader(
    List<int> container,
  ) {
    final map = _decode(container);
    final iterations = map['iterations'];
    if (iterations is! int || iterations < 1 || iterations > 10000000) {
      throw _unreadableHeader;
    }
    final nonce = _base64(map['nonce']);
    final mac = _base64(map['mac']);
    if (nonce.length != 12 || mac.length != 16) throw _unreadableHeader;
    return (
      iterations: iterations,
      salt: _base64(map['salt']),
      box: SecretBox(
        _base64(map['cipherText']),
        nonce: nonce,
        mac: Mac(mac),
      ),
    );
  }

  static List<int> _base64(Object? value) {
    if (value is! String) throw _unreadableHeader;
    try {
      return base64Decode(value);
    } on FormatException {
      throw _unreadableHeader;
    }
  }

  static Map<String, dynamic> _decode(List<int> container) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(container));
    } on FormatException {
      throw const ExportDecryptionException(
          'This file is not a Fox List backup.');
    }
    if (decoded is! Map<String, dynamic> || decoded['format'] != formatId) {
      throw const ExportDecryptionException(
          'This file is not a Fox List backup.');
    }
    return decoded;
  }

  static Future<SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) {
    return Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return [for (var i = 0; i < length; i++) random.nextInt(256)];
  }
}
