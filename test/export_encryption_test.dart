import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fox/services/export/export_encryption.dart';

void main() {
  const passphrase = 'correct horse battery';
  final payload = Uint8List.fromList(utf8.encode('{"format":"fox-backup"}'));

  test('round trips with the same passphrase', () async {
    final container = await ExportEncryption.seal(
      payload,
      passphrase,
      iterations: 1000,
    );

    expect(ExportEncryption.isEncrypted(container), isTrue);
    expect(await ExportEncryption.unseal(container, passphrase), payload);
  });

  test('a wrong passphrase fails cleanly', () async {
    final container = await ExportEncryption.seal(
      payload,
      passphrase,
      iterations: 1000,
    );

    await expectLater(
      ExportEncryption.unseal(container, 'not the passphrase'),
      throwsA(isA<ExportDecryptionException>()),
    );
  });

  test('derives the key from the header iteration count', () async {
    // 1200 is not the default, so an instance default would fail to open it.
    final container = await ExportEncryption.seal(
      payload,
      passphrase,
      iterations: 1200,
    );

    expect(await ExportEncryption.unseal(container, passphrase), payload);
  });

  test('changing the header work factor breaks the key', () async {
    final container = await ExportEncryption.seal(
      payload,
      passphrase,
      iterations: 1000,
    );
    final header = jsonDecode(utf8.decode(container)) as Map<String, dynamic>;
    header['iterations'] = 1200;

    await expectLater(
      ExportEncryption.unseal(
        Uint8List.fromList(utf8.encode(jsonEncode(header))),
        passphrase,
      ),
      throwsA(isA<ExportDecryptionException>()),
    );
  });

  test('a tampered ciphertext fails', () async {
    final container = await ExportEncryption.seal(
      payload,
      passphrase,
      iterations: 1000,
    );
    final header = jsonDecode(utf8.decode(container)) as Map<String, dynamic>;
    final cipherText = base64Decode(header['cipherText'] as String);
    cipherText[0] ^= 0xff;
    header['cipherText'] = base64Encode(cipherText);

    await expectLater(
      ExportEncryption.unseal(
        Uint8List.fromList(utf8.encode(jsonEncode(header))),
        passphrase,
      ),
      throwsA(isA<ExportDecryptionException>()),
    );
  });

  test('only a container is recognised as encrypted', () async {
    expect(ExportEncryption.isEncrypted(const []), isFalse);
    expect(ExportEncryption.isEncrypted([0x50, 0x4b, 0x03, 0x04]), isFalse);
    expect(ExportEncryption.isEncrypted(utf8.encode('{"format":"fox-backup"}')),
        isFalse);
  });

  test('refuses a file that is not a container', () async {
    await expectLater(
      ExportEncryption.unseal(utf8.encode('{"format":"fox-backup"}'), 'x'),
      throwsA(isA<ExportDecryptionException>()),
    );
  });
}
