import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/services/encryption_service.dart';

void main() {
  group('EncryptionService Tests', () {
    late EncryptionService encryptionService;

    setUp(() {
      encryptionService = EncryptionService();
    });

    test('Encrypt and decrypt roundtrip restores original string', () async {
      const plaintext = 'Secret Budget Data: {"accounts": [{"name": "Monobank", "balance": 1500.0}]}';
      const password = 'CorrectHorseBatteryStaple123!';

      final payload = await encryptionService.encryptString(
        plaintext: plaintext,
        password: password,
      );

      expect(payload.ciphertext, isNotEmpty);
      expect(payload.salt.length, 16);
      expect(payload.nonce.length, 12);
      expect(payload.mac.length, 16);

      final decrypted = await encryptionService.decryptString(
        payload: payload,
        password: password,
      );

      expect(decrypted, equals(plaintext));
    });

    test('Decrypting with wrong password throws DecryptionException', () async {
      const plaintext = 'Sensitive financial records';
      const correctPassword = 'Password123';
      const wrongPassword = 'WrongPassword456';

      final payload = await encryptionService.encryptString(
        plaintext: plaintext,
        password: correctPassword,
      );

      expect(
        () => encryptionService.decryptString(
          payload: payload,
          password: wrongPassword,
        ),
        throwsA(isA<DecryptionException>()),
      );
    });

    test('Tampered ciphertext fails authentication', () async {
      const plaintext = 'Unmodified message';
      const password = 'SuperSecretPassword';

      final payload = await encryptionService.encryptString(
        plaintext: plaintext,
        password: password,
      );

      // Corrupt one byte of ciphertext
      final tamperedCiphertext = List<int>.from(payload.ciphertext);
      tamperedCiphertext[0] ^= 0xFF;

      final corruptedPayload = EncryptedPayload(
        version: payload.version,
        salt: payload.salt,
        nonce: payload.nonce,
        ciphertext: tamperedCiphertext,
        mac: payload.mac,
      );

      expect(
        () => encryptionService.decryptString(
          payload: corruptedPayload,
          password: password,
        ),
        throwsA(isA<DecryptionException>()),
      );
    });

    test('Serialization to/from JSON string roundtrips correctly', () async {
      const plaintext = 'Json Serialization Test';
      const password = 'TestPassword';

      final payload = await encryptionService.encryptString(
        plaintext: plaintext,
        password: password,
      );

      final jsonStr = payload.toJsonString();
      final restoredPayload = EncryptedPayload.fromJsonString(jsonStr);

      final decrypted = await encryptionService.decryptString(
        payload: restoredPayload,
        password: password,
      );

      expect(decrypted, equals(plaintext));
    });
  });
}

