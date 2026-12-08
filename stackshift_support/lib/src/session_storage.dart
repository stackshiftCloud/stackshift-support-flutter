import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';

abstract class SupportSessionStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SupportMemorySessionStorage implements SupportSessionStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class SupportSecureSessionStorage implements SupportSessionStorage {
  SupportSecureSessionStorage([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );
  final FlutterSecureStorage _storage;
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

String supportSessionKey(Uri apiOrigin, String publishableKey) =>
    'stackshift.support.session:${apiOrigin.origin}:$publishableKey';

String? supportAssertionSubject(String assertion) {
  final parts = assertion.split('.');
  if (parts.length < 2) return null;
  try {
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    final subject = claims is Map ? claims['sub'] : null;
    return subject is String && subject.isNotEmpty ? subject : null;
  } catch (_) {
    return null;
  }
}

class SupportSessionVault {
  SupportSessionVault(this.storage, this.key);
  final SupportSessionStorage storage;
  final String key;
  Future<void> _tail = Future.value();

  Future<T?> _serial<T>(Future<T> Function() operation) {
    final result = _tail
        .then((_) => operation())
        .then<T?>((value) => value, onError: (Object _) => null);
    _tail = result.then((_) {});
    return result;
  }

  Future<SupportSession?> load() => _serial<SupportSession?>(() async {
    final raw = await storage.read(key);
    if (raw == null) return null;
    final session = _decode(raw);
    if (session == null) await storage.delete(key);
    return session;
  });

  Future<void> save(SupportSession session, {bool Function()? when}) =>
      _serial(() async {
        if (when?.call() ?? true) {
          await storage.write(key, jsonEncode(session.toJson()));
        }
      });

  void forget() => unawaited(_serial(() => storage.delete(key)));

  SupportSession? _decode(String raw) {
    try {
      final value = jsonDecode(raw) as Map<String, dynamic>;
      final session = SupportSession.fromJson(
        value,
        identified: value['identified'] == true,
        subject: value['subject'] as String?,
      );
      final expires = DateTime.tryParse(session.absoluteExpiresAt ?? '');
      return expires != null && expires.isAfter(DateTime.now())
          ? session
          : null;
    } catch (_) {
      return null;
    }
  }
}
