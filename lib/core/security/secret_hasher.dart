import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Hash-im i sekreteve lokale (PIN prindëror etj.) me PBKDF2-HMAC-SHA256.
///
/// Formati i ruajtur (vetë-përshkrues, si PHC):
///
/// ```
/// pbkdf2-sha256$<iterations>$<salt base64url>$<hash base64url>
/// ```
///
/// Numri i iteracioneve ruhet në hash, prandaj mund të rritet në të ardhmen:
/// [needsRehash] tregon kur një hash i vjetër duhet rillogaritur pas një
/// verifikimi të suksesshëm.
///
/// Pranon edhe dy formate të vjetra vetëm për verifikim (migrim):
///  - `salt:sha256hex` (para këtij ndryshimi)
///  - tekst i thjeshtë (instalimet më të vjetra)
///
/// KUJDES: Kjo NUK përdoret për fjalëkalimet e llogarive prindërore — ato
/// i menaxhon Supabase Auth në server (bcrypt). Klienti nuk duhet t'i hash-ojë.
abstract final class SecretHasher {
  /// ~0.3 s në desktop, ~1 s në telefon të thjeshtë (Dart i pastër).
  static const int defaultIterations = 60000;

  static const String _scheme = 'pbkdf2-sha256';
  static const int _saltBytes = 16;
  static const int _keyBytes = 32;

  // ─── API async (jashtë UI thread-it) ─────────────────────────────────────

  /// Krijon një hash të ri me salt të rastësishëm.
  static Future<String> hash(String secret, {int iterations = defaultIterations}) =>
      compute(_hashEntry, (secret, iterations));

  /// Verifikon [secret] kundrejt [stored] (çdo format i mbështetur).
  static Future<bool> verify(String secret, String stored) =>
      compute(_verifyEntry, (secret, stored));

  static String _hashEntry((String, int) a) => hashSync(a.$1, iterations: a.$2);
  static bool _verifyEntry((String, String) a) => verifySync(a.$1, a.$2);

  // ─── Implementimi sinkron ────────────────────────────────────────────────

  static String hashSync(String secret, {int iterations = defaultIterations}) {
    final rnd = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltBytes, (_) => rnd.nextInt(256)),
    );
    final key = pbkdf2(utf8.encode(secret), salt, iterations, _keyBytes);
    return '$_scheme\$$iterations\$${_b64(salt)}\$${_b64(key)}';
  }

  static bool verifySync(String secret, String stored) {
    if (stored.startsWith('$_scheme\$')) {
      final parts = stored.split('\$');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1) return false;
      try {
        final salt = base64Url.decode(base64Url.normalize(parts[2]));
        final expected = base64Url.decode(base64Url.normalize(parts[3]));
        final actual = pbkdf2(utf8.encode(secret), salt, iterations, expected.length);
        return _constantTimeEquals(actual, expected);
      } on FormatException {
        return false;
      }
    }

    // Format i vjetër: salt:sha256hex
    final sep = stored.indexOf(':');
    if (sep > 0) {
      final salt = stored.substring(0, sep);
      final expected = utf8.encode(stored.substring(sep + 1));
      final actual = utf8.encode(sha256.convert(utf8.encode('$salt:$secret')).toString());
      return _constantTimeEquals(actual, expected);
    }

    // Format shumë i vjetër: tekst i thjeshtë
    return _constantTimeEquals(utf8.encode(secret), utf8.encode(stored));
  }

  /// `true` nëse [stored] nuk është në formatin aktual me ≥ [iterations].
  static bool needsRehash(String stored, {int iterations = defaultIterations}) {
    if (!stored.startsWith('$_scheme\$')) return true;
    final parts = stored.split('\$');
    final n = parts.length == 4 ? int.tryParse(parts[1]) : null;
    return n == null || n < iterations;
  }

  /// PBKDF2 (RFC 8018) me HMAC-SHA256.
  @visibleForTesting
  static Uint8List pbkdf2(List<int> password, List<int> salt, int iterations, int length) {
    final mac = Hmac(sha256, password);
    final out = Uint8List(length);
    var offset = 0;
    for (var block = 1; offset < length; block++) {
      final blockIndex = [
        (block >> 24) & 0xff, (block >> 16) & 0xff, (block >> 8) & 0xff, block & 0xff,
      ];
      var u = mac.convert([...salt, ...blockIndex]).bytes;
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = mac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      final take = min(t.length, length - offset);
      out.setRange(offset, offset + take, t);
      offset += take;
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    var diff = a.length ^ b.length;
    for (var i = 0; i < max(a.length, b.length); i++) {
      diff |= (i < a.length ? a[i] : 0) ^ (i < b.length ? b[i] : 0);
    }
    return diff == 0;
  }

  static String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
}
