import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// Represents an encrypted data packet for cloud synchronization.
class EncryptedPayload {
  final int version;
  final List<int> salt;
  final List<int> nonce;
  final List<int> ciphertext;
  final List<int> mac;

  const EncryptedPayload({
    this.version = 1,
    required this.salt,
    required this.nonce,
    required this.ciphertext,
    required this.mac,
  });

  Map<String, dynamic> toJson() => {
        'version': version,
        'salt': base64Encode(salt),
        'nonce': base64Encode(nonce),
        'ciphertext': base64Encode(ciphertext),
        'mac': base64Encode(mac),
      };

  String toJsonString() => jsonEncode(toJson());

  factory EncryptedPayload.fromJson(Map<String, dynamic> json) {
    return EncryptedPayload(
      version: json['version'] as int? ?? 1,
      salt: base64Decode(json['salt'] as String),
      nonce: base64Decode(json['nonce'] as String),
      ciphertext: base64Decode(json['ciphertext'] as String),
      mac: base64Decode(json['mac'] as String),
    );
  }

  factory EncryptedPayload.fromJsonString(String source) {
    final decoded = jsonDecode(source) as Map<String, dynamic>;
    return EncryptedPayload.fromJson(decoded);
  }
}

/// Thrown when decryption fails due to invalid password or corrupted data.
class DecryptionException implements Exception {
  final String message;
  const DecryptionException(this.message);

  @override
  String toString() => 'DecryptionException: $message';
}

/// Service providing End-to-End Encryption (E2EE) using PBKDF2-HMAC-SHA256 and AES-256-GCM.
class EncryptionService {
  static const int _defaultIterations = 100000;

  final AesGcm _aesGcm;
  final Pbkdf2 _pbkdf2;
  final bool _useIsolate;

  EncryptionService({
    AesGcm? aesGcm,
    Pbkdf2? pbkdf2,
  })  : _aesGcm = aesGcm ?? AesGcm.with256bits(),
        _pbkdf2 = pbkdf2 ??
            Pbkdf2(
              macAlgorithm: Hmac.sha256(),
              iterations: _defaultIterations,
              bits: 256,
            ),
        _useIsolate = aesGcm == null && pbkdf2 == null;

  /// Generates a cryptographically secure random salt.
  List<int> generateSalt([int length = 16]) {
    final random = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }

  /// Derives an AES-256 secret key from [password] and [salt] using PBKDF2.
  Future<SecretKey> deriveKey({
    required String password,
    required List<int> salt,
  }) async {
    final secretKey = SecretKey(utf8.encode(password));
    return _pbkdf2.deriveKey(
      secretKey: secretKey,
      nonce: salt,
    );
  }

  /// Encrypts UTF-8 [plaintext] using [password] and optional [salt].
  Future<EncryptedPayload> encryptString({
    required String plaintext,
    required String password,
    List<int>? salt,
  }) async {
    final effectiveSalt = salt ?? generateSalt();
    if (_useIsolate) {
      return Isolate.run(
        () => _encryptInIsolate(plaintext, password, effectiveSalt),
      );
    }
    return _encryptWith(
      aesGcm: _aesGcm,
      pbkdf2: _pbkdf2,
      plaintext: plaintext,
      password: password,
      salt: effectiveSalt,
    );
  }

  /// Decrypts [payload] using [password]. Throws [DecryptionException] on failure.
  Future<String> decryptString({
    required EncryptedPayload payload,
    required String password,
  }) async {
    try {
      if (_useIsolate) {
        return await Isolate.run(
          () => _decryptInIsolate(payload, password),
        );
      }
      return await _decryptWith(
        aesGcm: _aesGcm,
        pbkdf2: _pbkdf2,
        payload: payload,
        password: password,
      );
    } catch (e) {
      throw DecryptionException('Failed to decrypt data: invalid password or corrupted payload ($e)');
    }
  }

  static Future<EncryptedPayload> _encryptInIsolate(
    String plaintext,
    String password,
    List<int> salt,
  ) {
    return _encryptWith(
      aesGcm: AesGcm.with256bits(),
      pbkdf2: Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: _defaultIterations,
        bits: 256,
      ),
      plaintext: plaintext,
      password: password,
      salt: salt,
    );
  }

  static Future<String> _decryptInIsolate(
    EncryptedPayload payload,
    String password,
  ) {
    return _decryptWith(
      aesGcm: AesGcm.with256bits(),
      pbkdf2: Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: _defaultIterations,
        bits: 256,
      ),
      payload: payload,
      password: password,
    );
  }

  static Future<EncryptedPayload> _encryptWith({
    required AesGcm aesGcm,
    required Pbkdf2 pbkdf2,
    required String plaintext,
    required String password,
    required List<int> salt,
  }) async {
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final clearBytes = utf8.encode(plaintext);
    final secretBox = await aesGcm.encrypt(
      clearBytes,
      secretKey: secretKey,
    );

    return EncryptedPayload(
      version: 1,
      salt: salt,
      nonce: secretBox.nonce,
      ciphertext: secretBox.cipherText,
      mac: secretBox.mac.bytes,
    );
  }

  static Future<String> _decryptWith({
    required AesGcm aesGcm,
    required Pbkdf2 pbkdf2,
    required EncryptedPayload payload,
    required String password,
  }) async {
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: payload.salt,
    );
    final secretBox = SecretBox(
      payload.ciphertext,
      nonce: payload.nonce,
      mac: Mac(payload.mac),
    );

    final clearBytes = await aesGcm.decrypt(
      secretBox,
      secretKey: secretKey,
    );
    return utf8.decode(clearBytes);
  }
}
