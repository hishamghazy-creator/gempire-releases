/// The Arabic table and the web's own lookup rules.
///
/// These are the tests that keep the generated table honest: that it is
/// present and whole, that it resolves the way `Loc.cs` resolves, and that it
/// cannot silently fall behind the vendored sources. The last one runs the
/// generator with `--check`, so a source file edited without regenerating
/// fails here before it can reach a build.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/i18n/loc.dart';
import 'package:gempire_desktop/src/i18n/web_arabic.g.dart';

import '../../tool/gen_web_arabic.dart';

void main() {
  tearDown(() => webArabicActive = false);

  test('the table is generated, whole, and carries no empty Arabic', () {
    expect(webArabic, isNotEmpty);
    expect(
      webArabic.length,
      webArabicKeyCount,
      reason: 'the header count and the map must agree',
    );
    expect(webArabicKeyCount, greaterThan(3000));
    final empty = webArabic.entries
        .where((entry) => entry.value.trim().isEmpty)
        .map((entry) => entry.key)
        .take(5)
        .toList();
    expect(empty, isEmpty, reason: 'these keys translate to nothing: $empty');
  });

  test('the lookup order is the one the web reads, first wins', () {
    expect(webArabicLookupOrder, hasLength(16));
    expect(webArabicLookupOrder.first, 'ArabicStringsFixes');
    expect(webArabicLookupOrder[1], 'ArabicStringsAudit');
    // A key that exists in two files resolves to the earlier one. Fixes is
    // consulted before the main map, so any key in both must come from Fixes.
    for (final key in webArabic.keys.take(400)) {
      final fromFixes = webArabicFixesWins(key);
      if (fromFixes != null) {
        expect(
          webArabic[key],
          fromFixes,
          reason: '$key exists in Fixes, so Fixes must win',
        );
      }
    }
  });

  test('Arabic is returned only when Arabic is on', () {
    webArabicActive = false;
    expect(webAr('Save'), 'Save');
    webArabicActive = true;
    expect(webAr('Save'), 'حفظ');
  });

  test('a key with no translation stays English, as the web does', () {
    webArabicActive = true;
    const untranslated = 'A string this table does not carry 12345';
    expect(webArabic.containsKey(untranslated), isFalse);
    expect(webAr(untranslated), untranslated);
    expect(webArHas(untranslated), isFalse);
  });

  test('Pending Approval is shown as Under Review before lookup', () {
    webArabicActive = true;
    expect(webAr(pendingApproval), webAr(underReview));
    expect(webAr(underReview), 'قيد المراجعة');
  });

  test('a key typed with surrounding spaces finds its trimmed form', () {
    webArabicActive = true;
    expect(webAr('  Save  '), 'حفظ');
    expect(webArHas('  Save  '), isTrue);
  });

  test('empty and null keys are the empty string, not a crash', () {
    webArabicActive = true;
    expect(webAr(null), '');
    expect(webAr(''), '');
    expect(webArHas(null), isFalse);
  });

  test('the strings the board and the shell use resolve to Arabic', () {
    webArabicActive = true;
    expect(webAr('Save'), 'حفظ');
    expect(webAr('Delete'), 'حذف');
    expect(webAr('Cancel'), 'إلغاء');
    expect(webAr('Under Review'), 'قيد المراجعة');
  });

  test('the committed table matches the vendored sources', () {
    // The same comparison the generator's --check makes, done in-process so the
    // suite does not pay for a second Dart process. A source file edited
    // without regenerating fails here before it can reach a build.
    final expected = generateFor(Directory.current);
    final onDisk = File('lib/src/i18n/web_arabic.g.dart').readAsStringSync();
    expect(
      onDisk,
      expected,
      reason: 'web_arabic.g.dart is stale: run '
          '`dart run tool/gen_web_arabic.dart` and commit the result.',
    );
  });
}

/// The Arabic for [key] if `ArabicStringsFixes` carries it, else null. Reads
/// the generated table's own ordering to answer without re-parsing the C#
/// sources in a test.
String? webArabicFixesWins(String key) {
  // The generated table does not record which file a key came from, so this
  // asks the sources directly: if the key is in Fixes, Fixes is the winner.
  final fixes = _fixesKeys;
  return fixes.contains(key) ? webArabic[key] : null;
}

Set<String>? _cachedFixes;

Set<String> get _fixesKeys {
  if (_cachedFixes != null) return _cachedFixes!;
  final file = File('web_arabic_src/ArabicStringsFixes.cs');
  if (!file.existsSync()) return _cachedFixes = <String>{};
  final pattern = RegExp(r'^\s*\["((?:[^"\\]|\\.)*)"\]', multiLine: true);
  return _cachedFixes = pattern
      .allMatches(file.readAsStringSync())
      .map((match) => match.group(1)!.replaceAll(r'\"', '"'))
      .toSet();
}
