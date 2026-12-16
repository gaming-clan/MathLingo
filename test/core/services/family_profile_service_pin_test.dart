// Teston ruajtjen e sigurt (PBKDF2) të PIN-it prindëror, migrimin nga
// formatet e vjetra dhe bllokimin progresiv pas tentativave të gabuara.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:math_lingo/core/services/family_profile_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Box<dynamic> box;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_family_pin_test_');
    Hive.init(tempDir.path);
    box = await Hive.openBox<dynamic>('family_data');
  });

  setUp(() async {
    await box.clear();
  });

  tearDownAll(() async {
    await box.close();
    await tempDir.delete(recursive: true);
  });

  test('pa PIN të vendosur, verifyParentPin lejon gjithmonë', () async {
    expect(FamilyProfileService.hasParentPin, isFalse);
    expect(await FamilyProfileService.verifyParentPin('0000'), isA<PinAccepted>());
  });

  test('setParentPin ruan hash PBKDF2, jo PIN-in në tekst të thjeshtë', () async {
    await FamilyProfileService.setParentPin('1234');

    final stored = box.get('parent_pin') as String;
    expect(stored, startsWith(r'pbkdf2-sha256$'));
    expect(stored, isNot(contains('1234')));
  });

  test('pranon PIN-in e saktë dhe refuzon të gabuarin', () async {
    await FamilyProfileService.setParentPin('4321');

    expect(await FamilyProfileService.verifyParentPin('4321'), isA<PinAccepted>());
    final wrong = await FamilyProfileService.verifyParentPin('0000');
    expect(wrong, isA<PinRejected>());
    expect((wrong as PinRejected).attemptsLeftBeforeLockout,
        FamilyProfileService.pinFreeAttempts - 1);
  });

  test('dy PIN identikë prodhojnë hash të ndryshëm (salt unik)', () async {
    await FamilyProfileService.setParentPin('1111');
    final first = box.get('parent_pin') as String;
    await FamilyProfileService.setParentPin('1111');
    expect(box.get('parent_pin'), isNot(equals(first)));
  });

  test('migron PIN në tekst të thjeshtë në PBKDF2 pas suksesit', () async {
    await box.put('parent_pin', '5678');

    expect(await FamilyProfileService.verifyParentPin('5678'), isA<PinAccepted>());
    expect(box.get('parent_pin') as String, startsWith(r'pbkdf2-sha256$'));
    expect(await FamilyProfileService.verifyParentPin('5678'), isA<PinAccepted>());
  });

  test('migron hash-in e vjetër salt:sha256 në PBKDF2 pas suksesit', () async {
    const salt = 'oldsalt';
    await box.put('parent_pin', '$salt:${sha256.convert(utf8.encode('$salt:2468'))}');

    expect(await FamilyProfileService.verifyParentPin('2468'), isA<PinAccepted>());
    expect(box.get('parent_pin') as String, startsWith(r'pbkdf2-sha256$'));
  });

  group('bllokimi progresiv', () {
    final t0 = DateTime(2026, 12, 16, 12);

    Future<PinCheckResult> wrongAt(DateTime t) =>
        FamilyProfileService.verifyParentPin('0000', now: t);

    test('bllokohet pas tentativave të lira dhe edhe PIN-i i saktë refuzohet',
        () async {
      await FamilyProfileService.setParentPin('4321');
      for (var i = 0; i < FamilyProfileService.pinFreeAttempts - 1; i++) {
        expect(await wrongAt(t0), isA<PinRejected>());
      }
      final locked = await wrongAt(t0);
      expect(locked, isA<PinLockedOut>());
      expect((locked as PinLockedOut).remaining, const Duration(seconds: 30));

      // Gjatë bllokimit as PIN-i i saktë nuk pranohet.
      final during = await FamilyProfileService.verifyParentPin('4321',
          now: t0.add(const Duration(seconds: 10)));
      expect(during, isA<PinLockedOut>());
    });

    test('bllokimi dyfishohet dhe kufizohet në 15 min', () async {
      await FamilyProfileService.setParentPin('4321');
      var t = t0;
      PinCheckResult r = const PinAccepted();
      for (var i = 0; i < FamilyProfileService.pinFreeAttempts; i++) {
        r = await wrongAt(t);
      }
      expect((r as PinLockedOut).remaining, const Duration(seconds: 30));

      t = t.add(const Duration(seconds: 31));
      r = await wrongAt(t);
      expect((r as PinLockedOut).remaining, const Duration(minutes: 1));

      for (var i = 0; i < 10; i++) {
        t = t.add(const Duration(minutes: 16));
        r = await wrongAt(t);
      }
      expect((r as PinLockedOut).remaining, const Duration(minutes: 15));
    });

    test('PIN-i i saktë pas bllokimit rivendos numëruesin', () async {
      await FamilyProfileService.setParentPin('4321');
      for (var i = 0; i < FamilyProfileService.pinFreeAttempts; i++) {
        await wrongAt(t0);
      }
      final after = t0.add(const Duration(seconds: 31));
      expect(await FamilyProfileService.verifyParentPin('4321', now: after),
          isA<PinAccepted>());
      expect(FamilyProfileService.pinLockedUntil, isNull);

      final next = await wrongAt(after);
      expect((next as PinRejected).attemptsLeftBeforeLockout,
          FamilyProfileService.pinFreeAttempts - 1);
    });
  });
}
