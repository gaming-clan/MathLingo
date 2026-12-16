import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:math_lingo/core/security/secret_hasher.dart';

String _hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

void main() {
  group('PBKDF2-HMAC-SHA256 — vektorët standardë të testit', () {
    final p = utf8.encode('password');
    final s = utf8.encode('salt');

    test('c = 1', () {
      expect(_hex(SecretHasher.pbkdf2(p, s, 1, 32)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
    });
    test('c = 2', () {
      expect(_hex(SecretHasher.pbkdf2(p, s, 2, 32)),
          'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
    });
    test('c = 4096', () {
      expect(_hex(SecretHasher.pbkdf2(p, s, 4096, 32)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
    });
  });

  group('hash / verify', () {
    // Iteracione të ulëta vetëm që testet të jenë të shpejta.
    const n = 1000;

    test('formati është pbkdf2-sha256\$iter\$salt\$hash', () {
      final h = SecretHasher.hashSync('1234', iterations: n);
      final parts = h.split(r'$');
      expect(parts, hasLength(4));
      expect(parts[0], 'pbkdf2-sha256');
      expect(parts[1], '$n');
      expect(h, isNot(contains('1234')));
    });

    test('pranon sekretin e saktë, refuzon të gabuarin', () {
      final h = SecretHasher.hashSync('4321', iterations: n);
      expect(SecretHasher.verifySync('4321', h), isTrue);
      expect(SecretHasher.verifySync('4320', h), isFalse);
      expect(SecretHasher.verifySync('', h), isFalse);
    });

    test('salt unik → hash i ndryshëm për të njëjtin sekret', () {
      expect(SecretHasher.hashSync('1111', iterations: n),
          isNot(SecretHasher.hashSync('1111', iterations: n)));
    });

    test('hash i dëmtuar nuk verifikohet dhe nuk hedh exception', () {
      expect(SecretHasher.verifySync('1', r'pbkdf2-sha256$x$y$z'), isFalse);
      expect(SecretHasher.verifySync('1', r'pbkdf2-sha256$10$!!$!!'), isFalse);
      expect(SecretHasher.verifySync('1', r'pbkdf2-sha256$10'), isFalse);
    });

    test('verify async punon jashtë UI thread-it', () async {
      final h = await SecretHasher.hash('9876', iterations: n);
      expect(await SecretHasher.verify('9876', h), isTrue);
      expect(await SecretHasher.verify('9875', h), isFalse);
    });
  });

  group('formatet e vjetra (migrim)', () {
    test('salt:sha256hex', () {
      const salt = 'abc';
      final legacy = '$salt:${sha256.convert(utf8.encode('$salt:5678'))}';
      expect(SecretHasher.verifySync('5678', legacy), isTrue);
      expect(SecretHasher.verifySync('5679', legacy), isFalse);
      expect(SecretHasher.needsRehash(legacy), isTrue);
    });

    test('tekst i thjeshtë', () {
      expect(SecretHasher.verifySync('5678', '5678'), isTrue);
      expect(SecretHasher.verifySync('5679', '5678'), isFalse);
      expect(SecretHasher.needsRehash('5678'), isTrue);
    });

    test('needsRehash kur iteracionet janë më pak se minimumi', () {
      final weak = SecretHasher.hashSync('1', iterations: 10);
      expect(SecretHasher.needsRehash(weak, iterations: 1000), isTrue);
      expect(SecretHasher.needsRehash(weak, iterations: 10), isFalse);
    });
  });
}
