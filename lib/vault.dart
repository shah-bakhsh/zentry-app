import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

typedef Json = Map<String, dynamic>;
final _aes = AesGcm.with256bits();
List<int> _random(int size) {
  final random = Random.secure();
  return List.generate(size, (_) => random.nextInt(256));
}

Future<SecretKey> _wrapping(
    String secret, List<int> salt, bool recovery) async {
  if (recovery) {
    final raw = base64Decode(secret.trim());
    if (raw.length != 32) throw const FormatException('Invalid recovery key');
    return Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(raw),
        nonce: salt,
        info: utf8.encode('zentry:v1:recovery'));
  }
  final bytes = await Isolate.run(() async {
    final key = await Argon2id(
            memory: 65536, iterations: 3, parallelism: 1, hashLength: 32)
        .deriveKey(secretKey: SecretKey(utf8.encode(secret)), nonce: salt);
    return key.extractBytes();
  });
  return SecretKey(bytes);
}

Future<Json> _seal(SecretKey key, List<int> bytes, String context) async {
  final box =
      await _aes.encrypt(bytes, secretKey: key, aad: utf8.encode(context));
  return {
    'nonce': base64Encode(box.nonce),
    'ciphertext': base64Encode([...box.cipherText, ...box.mac.bytes])
  };
}

Future<List<int>> _open(
    SecretKey key, Json record, String context, String field) {
  final bytes = base64Decode(record[field] as String);
  if (bytes.length < 16) throw const FormatException('Truncated ciphertext');
  final box = SecretBox(bytes.sublist(0, bytes.length - 16),
      nonce: base64Decode(record['nonce']),
      mac: Mac(bytes.sublist(bytes.length - 16)));
  return _aes.decrypt(box, secretKey: key, aad: utf8.encode(context));
}

Future<({SecretKey key, String recovery, List<Json> envelopes})> createVault(
    String master) async {
  if (master.length < 14)
    throw const FormatException('Use at least 14 characters');
  final raw = _random(32);
  final recovery = base64Encode(_random(32));
  final envelopes = <Json>[];
  for (final isRecovery in [false, true]) {
    final salt = _random(16);
    final wrapping =
        await _wrapping(isRecovery ? recovery : master, salt, isRecovery);
    final sealed = await _seal(wrapping, raw, 'zentry:vrk:v1');
    envelopes.add({
      'purpose': isRecovery ? 'recovery' : 'master',
      'kdf': isRecovery ? 'hkdf-sha256' : 'argon2id',
      'salt': base64Encode(salt),
      'nonce': sealed['nonce'],
      'wrapped_key': sealed['ciphertext'],
      'kdf_memory_kib': isRecovery ? 0 : 65536,
      'kdf_iterations': isRecovery ? 0 : 3
    });
  }
  return (key: SecretKey(raw), recovery: recovery, envelopes: envelopes);
}

Future<SecretKey> unlock(Json meta, String secret, bool recovery) async {
  if (meta['format_version'] != 1)
    throw const FormatException('Unsupported vault version');
  final e = (meta['envelopes'] as List)
      .cast<Json>()
      .firstWhere((e) => e['purpose'] == (recovery ? 'recovery' : 'master'));
  if (e['kdf'] != (recovery ? 'hkdf-sha256' : 'argon2id') ||
      (!recovery &&
          (e['kdf_iterations'] != 3 || e['kdf_memory_kib'] != 65536))) {
    throw const FormatException('Unsupported key format');
  }
  final key = await _wrapping(secret, base64Decode(e['salt']), recovery);
  return SecretKey(await _open(key, e, 'zentry:vrk:v1', 'wrapped_key'));
}

Future<Json> encryptItem(SecretKey key, Json fields) =>
    _seal(key, utf8.encode(jsonEncode(fields)), 'zentry:item:v1');
Future<Json> decryptItem(SecretKey key, Json item) async => jsonDecode(
        utf8.decode(await _open(key, item, 'zentry:item:v1', 'ciphertext')))
    as Json;
