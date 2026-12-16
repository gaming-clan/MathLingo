// Teston ruajtjen e sigurt (hash + salt) të PIN-it prindëror dhe migrimin
// nga formati i vjetër (tekst i thjeshtë) në format hash.

import 'dart:io';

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

  test('pa PIN të vendosur, verifyParentPin lejon gjithmonë', () {
    expect(FamilyProfileService.hasParentPin, isFalse);
    expect(FamilyProfileService.verifyParentPin('0000'), isTrue);
  });

  test('setParentPin ruan një hash, jo PIN-in në tekst të thjeshtë', () async {
    await FamilyProfileService.setParentPin('1234');

    final stored = box.get('parent_pin') as String;
    expect(stored, isNot(equals('1234')));
    expect(stored, contains(':')); // format salt:hash
  });

  test('verifyParentPin pranon PIN-in e saktë dhe refuzon të gabuarin', () async {
    await FamilyProfileService.setParentPin('4321');

    expect(FamilyProfileService.verifyParentPin('4321'), isTrue);
    expect(FamilyProfileService.verifyParentPin('0000'), isFalse);
  });

  test('dy PIN identikë prodhojnë hash të ndryshëm (salt unik)', () async {
    await FamilyProfileService.setParentPin('1111');
    final first = box.get('parent_pin') as String;

    await FamilyProfileService.setParentPin('1111');
    final second = box.get('parent_pin') as String;

    expect(first, isNot(equals(second)));
  });

  test('migron PIN e vjetër (tekst i thjeshtë) në hash pas verifikimit të suksesshëm',
      () async {
    // Simulojmë një instalim të vjetër ku PIN-i ishte ruajtur pa hash.
    await box.put('parent_pin', '5678');

    expect(FamilyProfileService.verifyParentPin('5678'), isTrue);

    // Prisim mikro-task-un async të migrimit (unawaited) të përfundojë.
    await Future<void>.delayed(Duration.zero);

    final migrated = box.get('parent_pin') as String;
    expect(migrated, isNot(equals('5678')));
    expect(migrated, contains(':'));

    // PIN-i i migruar duhet të vazhdojë të verifikohet saktë.
    expect(FamilyProfileService.verifyParentPin('5678'), isTrue);
  });
}
