// Generates the desktop's Arabic table from the web's own localization sources.
//
// The web writes its Arabic in C# dictionaries: `["English"] = "العربي"`, spread
// over sixteen `ArabicStrings*.cs` partials, and `Loc.cs` decides which file
// wins when a key appears in more than one. The desktop used to have those
// strings copied by hand, one audit at a time, which is how forty-four copy
// errors got in. This reads the same files the web builds from and writes one
// Dart map, so a string is right by construction rather than by review.
//
// Usage, from `app/`:
//   dart run tool/gen_web_arabic.dart            # rewrite the table
//   dart run tool/gen_web_arabic.dart --check    # fail if the table is stale
//
// `--check` is what the Windows build runs before `pub get`: if someone edits a
// page without regenerating, the build stops instead of shipping a table that
// does not match the sources.
library;

import 'dart:convert';
import 'dart:io';

/// The order `Loc.cs` consults the partials in. First file to define a key
/// wins, exactly as the web's `TryGet` short-circuits.
///
/// Kept here rather than derived from Loc.cs at run time: Loc.cs is C# and the
/// order is the one thing about it this tool has to read correctly, so it is
/// written down once and `--check` compares it against the file (see
/// [_assertOrderMatchesLoc]).
const lookupOrder = <String>[
  'ArabicStringsFixes',
  'ArabicStringsAudit',
  'ArabicStringsUiOrg',
  'ArabicStrings',
  'ArabicStringsExtra',
  'ArabicStringsAccess',
  'ArabicStringsConsolidation',
  'ArabicStringsMail',
  'ArabicStringsApproval',
  'ArabicStringsLifecycle',
  'ArabicStringsLateWork',
  'ArabicStringsKpi',
  'ArabicStringsHr2',
  'ArabicStringsHr3',
  'ArabicStringsBoard',
  'ArabicStringsRequests',
];

/// Where the sources are vendored, relative to `app/`.
const sourceDir = 'web_arabic_src';

/// The generated file, relative to `app/`.
const outputPath = 'lib/src/i18n/web_arabic.g.dart';

Future<void> main(List<String> args) async {
  final appDir = _appDirectory();
  final check = args.contains('--check');
  final unknown = args.where((a) => a != '--check').toList();
  if (unknown.isNotEmpty) {
    stderr.writeln('unknown argument: ${unknown.first}');
    exitCode = 64;
    return;
  }

  final sources = _readSources(appDir);
  final table = buildTable(sources);
  final generated = render(table, sources);

  final file = File('${appDir.path}/$outputPath');
  if (check) {
    if (!file.existsSync()) {
      stderr.writeln(
        '$outputPath is missing. Run `dart run tool/gen_web_arabic.dart`.',
      );
      exitCode = 1;
      return;
    }
    final onDisk = file.readAsStringSync();
    if (onDisk != generated) {
      stderr.writeln(
        '$outputPath is out of date with $sourceDir/. '
        'Run `dart run tool/gen_web_arabic.dart` and commit the result.',
      );
      exitCode = 1;
      return;
    }
    stdout.writeln(
      'web_arabic.g.dart is up to date: ${table.length} keys from '
      '${sources.length} sources.',
    );
    return;
  }

  file.parent.createSync(recursive: true);
  file.writeAsStringSync(generated);
  stdout.writeln(
    'wrote $outputPath: ${table.length} keys from ${sources.length} sources '
    '(${sources.fold<int>(0, (n, s) => n + s.entries.length)} entries, '
    '${sources.fold<int>(0, (n, s) => n + s.entries.length) - table.length} '
    'shadowed by an earlier file).',
  );
}

/// One `.cs` file and the pairs it declares, in file order.
class Source {
  Source(this.name, this.entries);
  final String name;
  final List<MapEntry<String, String>> entries;
}

/// The exact text `web_arabic.g.dart` should contain for the sources under
/// [appDir]. Public so a test can compare it with the committed file without
/// spawning a second Dart process.
String generateFor(Directory appDir) {
  final sources = _readSources(appDir);
  return render(buildTable(sources), sources);
}

/// Reads every `ArabicStrings*.cs` in [sourceDir] plus `Loc.cs`, and refuses to
/// run if the set is not the sixteen partials the lookup order names.
List<Source> _readSources(Directory appDir) {
  final dir = Directory('${appDir.path}/$sourceDir');
  if (!dir.existsSync()) {
    stderr.writeln('$sourceDir/ is missing under ${appDir.path}.');
    exitCode = 66;
    return const [];
  }
  final files = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.cs'))
      .toList();

  final locFile = files.where((f) => f.uri.pathSegments.last == 'Loc.cs');
  if (locFile.isEmpty) {
    stderr.writeln('$sourceDir/Loc.cs is missing: the lookup order cannot be '
        'checked against the web\'s own code.');
    exitCode = 66;
    return const [];
  }
  _assertOrderMatchesLoc(locFile.first.readAsStringSync());

  final byName = <String, Source>{};
  for (final file in files) {
    final name = file.uri.pathSegments.last.replaceAll('.cs', '');
    if (name == 'Loc') continue;
    byName[name] = Source(name, parseCsharp(file.readAsStringSync()));
  }

  final missing = lookupOrder.where((n) => !byName.containsKey(n)).toList();
  if (missing.isNotEmpty) {
    stderr.writeln('these partials are named by Loc.cs but missing from '
        '$sourceDir/: ${missing.join(', ')}');
    exitCode = 66;
    return const [];
  }
  final extra = byName.keys.where((n) => !lookupOrder.contains(n)).toList()
    ..sort();
  if (extra.isNotEmpty) {
    stderr.writeln('these files are in $sourceDir/ but not in the lookup '
        'order, so their strings would never be read: ${extra.join(', ')}. '
        'Add them to lookupOrder in the same place Loc.cs reads them.');
    exitCode = 66;
    return const [];
  }
  return [for (final name in lookupOrder) byName[name]!];
}

/// The order in `lookupOrder` must be the order Loc.cs actually reads, or the
/// table would resolve duplicates differently from the web.
void _assertOrderMatchesLoc(String locSource) {
  final seen = <String>[];
  for (final match in RegExp(r'ArabicStrings[A-Za-z0-9]*\.Map\.TryGetValue')
      .allMatches(locSource)) {
    final name = match.group(0)!.replaceAll('.Map.TryGetValue', '');
    if (!seen.contains(name)) seen.add(name);
  }
  if (seen.isEmpty) {
    stderr.writeln('could not read a lookup order out of Loc.cs');
    exitCode = 66;
    return;
  }
  if (seen.join(',') != lookupOrder.join(',')) {
    stderr.writeln(
      'Loc.cs reads the partials in a different order than this tool does.\n'
      '  Loc.cs:      ${seen.join(' > ')}\n'
      '  lookupOrder: ${lookupOrder.join(' > ')}\n'
      'Fix lookupOrder to match, or the table will resolve duplicates '
      'differently from the web.',
    );
    exitCode = 66;
  }
}

/// Parses `["key"] = "value",` pairs out of one C# file.
///
/// A real state machine rather than a regex: the sources contain escaped
/// quotes inside both keys and values (\" in "حذف مؤقت (أرشفة)"), and a regex
/// silently drops those entries - which is the failure this tool exists to
/// prevent, so it must not reproduce it.
List<MapEntry<String, String>> parseCsharp(String text) {
  final out = <MapEntry<String, String>>[];
  var i = 0;
  while (i < text.length) {
    // Find the opening of an entry: ["
    final open = text.indexOf('["', i);
    if (open < 0) break;
    final key = _readString(text, open + 1);
    if (key == null) {
      i = open + 2;
      continue;
    }
    // Between key and value: ] = "
    final eq = text.indexOf('=', key.end);
    if (eq < 0) break;
    final valueStart = text.indexOf('"', eq);
    if (valueStart < 0) break;
    final value = _readString(text, valueStart);
    if (value == null) {
      i = valueStart + 1;
      continue;
    }
    out.add(MapEntry(key.value, value.value));
    i = value.end;
  }
  return out;
}

class _Parsed {
  _Parsed(this.value, this.end);
  final String value;

  /// Index just past the closing quote.
  final int end;
}

/// Reads one C# string literal starting at the opening quote at [start].
_Parsed? _readString(String text, int start) {
  if (start >= text.length || text[start] != '"') return null;
  final buffer = StringBuffer();
  var i = start + 1;
  while (i < text.length) {
    final c = text[i];
    if (c == r'\') {
      if (i + 1 >= text.length) return null;
      final next = text[i + 1];
      switch (next) {
        case 'n':
          buffer.write('\n');
        case 'r':
          buffer.write('\r');
        case 't':
          buffer.write('\t');
        case '"':
          buffer.write('"');
        case r'\':
          buffer.write(r'\');
        case '0':
          buffer.write('\u0000');
        default:
          buffer.write(next);
      }
      i += 2;
      continue;
    }
    if (c == '"') return _Parsed(buffer.toString(), i + 1);
    buffer.write(c);
    i += 1;
  }
  return null;
}

/// The table the desktop reads: first file in [lookupOrder] to define a key
/// wins, exactly as the web resolves it.
Map<String, String> buildTable(List<Source> sources) {
  final table = <String, String>{};
  for (final source in sources) {
    for (final entry in source.entries) {
      table.putIfAbsent(entry.key, () => entry.value);
    }
  }
  return Map.fromEntries(
    table.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
}

/// Renders the `.g.dart`. Sorted by key so the file is stable between runs and
/// a diff shows only strings that actually changed.
String render(Map<String, String> table, List<Source> sources) {
  final rawEntries = sources.fold<int>(0, (n, s) => n + s.entries.length);
  final fingerprint = _fingerprint(sources);
  final out = StringBuffer()
    ..writeln('// GENERATED FILE - DO NOT EDIT BY HAND.')
    ..writeln('//')
    ..writeln('// Source: app/$sourceDir/*.cs, the web\'s own Arabic localization')
    ..writeln('// files, vendored verbatim. Regenerate with')
    ..writeln('//   dart run tool/gen_web_arabic.dart')
    ..writeln('// and check it with')
    ..writeln('//   dart run tool/gen_web_arabic.dart --check')
    ..writeln('//')
    ..writeln('// ${sources.length} sources, $rawEntries entries, '
        '${table.length} keys: ${rawEntries - table.length} entries are '
        'shadowed by an earlier file in the web\'s own lookup order.')
    ..writeln('// Fingerprint of the sources this table was built from: '
        '$fingerprint')
    ..writeln('//')
    ..writeln('// Keys are the English strings the web passes to L["..."]. A '
        'key that is not here')
    ..writeln('// stays English on the desktop, which is the same thing the '
        'web does.')
    ..writeln('library;')
    ..writeln()
    ..writeln('/// English UI string -> Arabic, in the order the web\'s Loc.cs '
        'resolves it.')
    ..writeln('const webArabic = <String, String>{');
  for (final entry in table.entries) {
    out.writeln("  '${_dartEscape(entry.key)}': "
        "'${_dartEscape(entry.value)}',");
  }
  out
    ..writeln('};')
    ..writeln()
    ..writeln('/// Keys in the table, for tests and for the `--check` header.')
    ..writeln('const webArabicKeyCount = ${table.length};')
    ..writeln()
    ..writeln('/// The order the web resolves duplicate keys in, first wins.')
    ..writeln('const webArabicLookupOrder = <String>[');
  for (final name in lookupOrder) {
    out.writeln("  '$name',");
  }
  out.writeln('];');
  return out.toString();
}

/// A stable digest of the sources, so the generated file records which bytes it
/// came from. FNV-1a over each file's name and content: no dependency, and
/// enough to tell "same sources" from "different sources".
String _fingerprint(List<Source> sources) {
  var hash = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  void mix(String s) {
    for (final byte in utf8.encode(s)) {
      hash ^= byte;
      hash = (hash * prime) & 0xFFFFFFFFFFFFFFFF;
    }
  }

  for (final source in sources) {
    mix(source.name);
    for (final entry in source.entries) {
      mix(entry.key);
      mix(entry.value);
    }
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

String _dartEscape(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll(r'$', r'\$')
    .replaceAll('\n', r'\n')
    .replaceAll('\r', r'\r')
    .replaceAll('\t', r'\t');

/// The `app/` directory, wherever the script is run from.
Directory _appDirectory() {
  final script = Platform.script.toFilePath();
  final toolDir = Directory(File(script).parent.path);
  return toolDir.parent;
}
