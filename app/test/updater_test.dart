/// The desktop update path, proved without a Windows PC and without a network.
///
/// What is proved here is the part that can be wrong in a way that costs a
/// person their program: which version wins, what happens to a package whose
/// hash does not match, and whether the app ever installs anything the person
/// did not press a button for.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/strings.dart';
import 'package:gempire_desktop/src/updater.dart';

UpdateManifest manifest({
  String version = '1.3.138',
  int build = 1,
  String minSupported = '1.0.0',
  List<String> revoked = const [],
  String sha256 = 'deadbeef',
  int size = 0,
  String url = 'https://example.invalid/package.zip',
  String file = 'gempire-desktop.zip',
}) =>
    UpdateManifest(
      channel: 'windows-desktop',
      version: version,
      build: build,
      display: '$version ($build)',
      file: file,
      url: url,
      sha256: sha256,
      size: size,
      minSupported: minSupported,
      revoked: revoked,
    );

void main() {
  group('which version wins', () {
    test('a newer build is offered', () {
      final decision = Updater.decide(manifest(version: '1.3.138', build: 1), '1.3.137+1');
      expect(decision.verdict, UpdateVerdict.available);
      expect(decision.manifest?.version, '1.3.138');
    });

    test('the same build is not offered again', () {
      expect(Updater.decide(manifest(version: '1.3.137', build: 1), '1.3.137+1').verdict,
          UpdateVerdict.upToDate);
    });

    test('a higher build counter of the same release is newer', () {
      expect(Updater.decide(manifest(version: '1.3.137', build: 2), '1.3.137+1').verdict,
          UpdateVerdict.available);
    });

    test('a withdrawn version is required, not offered', () {
      final decision = Updater.decide(
          manifest(version: '1.3.140', revoked: ['1.3.137+1']), '1.3.137+1');
      expect(decision.verdict, UpdateVerdict.mustUpdate);
      expect(decision.reason, contains('withdrawn'));
    });

    test('a build older than the floor is required, not offered', () {
      final decision = Updater.decide(manifest(version: '1.3.140', minSupported: '1.3.138'), '1.3.137+1');
      expect(decision.verdict, UpdateVerdict.mustUpdate);
    });

    test('overflowing version components stay silent even in optional fields', () {
      final huge = '9'.padRight(100, '9');
      expect(AppVersion.tryParse('$huge.1.1'), isNull);
      expect(AppVersion.tryParse('1.1.1+$huge'), isNull);
      expect(Updater.decide(manifest(minSupported: '$huge.1.1',
        revoked: ['1.1.1+$huge']), '1.3.137+1').verdict, UpdateVerdict.available);
    });

    test('a manifest with nonsense in it is refused, not acted on', () {
      expect(UpdateManifest.tryParse('not json'), isNull);
      expect(UpdateManifest.tryParse('{"version":"x","url":"y","sha256":"z"}'), isNull);
      expect(Updater.decide(manifest(version: 'x.y.z'), '1.3.137+1').verdict,
          UpdateVerdict.unreadable);
    });

    test('the manifest the workflow writes is read field by field', () {
      final text = jsonEncode({
        'channel': 'windows-desktop',
        'version': '1.3.138',
        'build': 3,
        'display': '1.3.138 (3)',
        'file': 'gempire-desktop-1.3.138-3-windows-x64.zip',
        'url': 'https://github.com/o/r/releases/download/desktop-v1.3.138/x.zip',
        'sha256': 'ABCDEF'.padRight(64, 'A'),
        'size': 12345,
        'min_supported': '1.0.0',
        'revoked': <String>[],
        'published_at': '2026-12-17T12:00:00Z',
        'commit': 'abc',
      });
      final parsed = UpdateManifest.tryParse('\ufeff$text')!;
      expect(parsed.version, '1.3.138');
      expect(parsed.sha256, 'abcdef'.padRight(64, 'a'), reason: 'normalised, so the comparison is honest');
      expect(parsed.size, 12345);
      expect(parsed.file, endsWith('.zip'));
    });
  });

  group('a package that does not match its manifest is never installed', () {
    late Directory tmp;
    late List<int> package;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('gempire-update');
      package = List<int>.generate(4096, (i) => (i * 31) % 256);

    });

    tearDown(() async {
      tmp.deleteSync(recursive: true);
    });

    Updater updaterFor() => Updater(
          currentVersion: '1.3.137+1',
          manifestUrl: 'https://example.invalid/latest.json',
          transport: FakeTransport(package: package),
          updatesDirectory: () async => tmp,
        );

    test('a good package downloads and matches', () async {
      final up = updaterFor();
      final decision = await up.check();
      expect(decision.verdict, UpdateVerdict.available);
      final file = await up.download(decision.manifest!);
      expect(file.existsSync(), isTrue);
      expect(sha256.convert(await file.readAsBytes()).toString(), decision.manifest!.sha256);
    });

    test('a package whose hash does not match is deleted and refused', () async {
      final up = updaterFor();
      final good = (await up.check()).manifest!;
      final tampered = UpdateManifest(
        channel: good.channel,
        version: good.version,
        build: good.build,
        display: good.display,
        file: 'gempire-desktop.zip',
        url: good.url,
        sha256: 'f'.padRight(64, 'f'),
        size: good.size,
        minSupported: good.minSupported,
        revoked: good.revoked,
      );
      await expectLater(() => up.download(tampered), throwsA(isA<UpdateVerificationException>()));
      expect(File('${tmp.path}/gempire-desktop.zip').existsSync(), isFalse);
      expect(File('${tmp.path}/gempire-desktop.zip.part').existsSync(), isFalse,
          reason: 'the half-written file does not stay for the next attempt');
    });

    test('a package of the wrong size is refused before the hash is even compared', () async {
      final up = updaterFor();
      final good = (await up.check()).manifest!;
      final short = UpdateManifest(
        channel: good.channel,
        version: good.version,
        build: good.build,
        display: good.display,
        file: 'gempire-desktop.zip',
        url: good.url,
        sha256: good.sha256,
        size: good.size + 1,
        minSupported: good.minSupported,
        revoked: good.revoked,
      );
      await expectLater(() => up.download(short), throwsA(isA<UpdateVerificationException>()));
      expect(File('${tmp.path}/gempire-desktop.zip').existsSync(), isFalse);
    });

    test('a manifest that cannot be reached is silent, not an error on screen', () async {
      final up = Updater(
        currentVersion: '1.3.137+1',
        manifestUrl: 'http://127.0.0.1:1/latest.json',
        updatesDirectory: () async => tmp,
      );
      final decision = await up.check();
      expect(decision.verdict, UpdateVerdict.unreadable);
      expect(decision.offersAnUpdate, isFalse);
    });
  });

  group('a build this PC rolled back is not offered again', () {
    late Directory tmp;

    setUp(() => tmp = Directory.systemTemp.createTempSync('gempire-rolledback'));
    tearDown(() => tmp.deleteSync(recursive: true));

    Updater updaterWith({required String list}) {
      final file = File('${tmp.path}/rolled-back-versions.txt');
      if (list.isNotEmpty) file.writeAsStringSync(list);
      return Updater(
        currentVersion: '1.3.137+1',
        manifestUrl: 'https://example.invalid/latest.json',
        transport: FakeTransport(package: List<int>.filled(8, 1)),
        updatesDirectory: () async => tmp,
        rolledBackFile: () async => file,
      );
    }

    test('the exact build that failed here is not offered', () async {
      final decision = await updaterWith(list: '1.3.138+1\n').check();
      expect(decision.verdict, UpdateVerdict.rolledBack);
      expect(decision.offersAnUpdate, isFalse);
      expect(decision.canOverrideRollback, isTrue);
      expect(decision.reason, contains('rolled back'));
    });

    test('an older entry that named only the release still suppresses it', () async {
      // The updater used to record `1.3.138` with no build counter.
      final decision = await updaterWith(list: '1.3.138\n').check();
      expect(decision.verdict, UpdateVerdict.rolledBack);
    });

    test('a different build of the same release is still offered', () async {
      final decision = await updaterWith(list: '1.3.138+2\n').check();
      expect(decision.verdict, UpdateVerdict.available, reason: 'a fixed build must get through');
    });

    test('a list the app cannot read is treated as no list, and the check still works', () async {
      // The updater and the app are separate programs on one PC: the list can
      // be held open, half-written or replaced by something that is not a file.
      // None of that may stop the app starting or break the check.
      Directory('${tmp.path}/rolled-back-versions.txt').createSync();
      final decision = await updaterWith(list: '').check();
      expect(decision.verdict, UpdateVerdict.available,
          reason: 'no list means nothing known to be bad');
    });

    test('an empty list offers the update', () async {
      expect((await updaterWith(list: '').check()).verdict, UpdateVerdict.available);
    });
  });

  group('the app only installs when the person presses the button', () {
    late Directory tmp;
    late List<List<String>> launches;
    late List<int> exits;
    late FakeTransport transport;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('gempire-update-app');
      launches = [];
      exits = [];
      transport = FakeTransport(package: List<int>.filled(2048, 7));
      // The scripts ship beside the exe; a test stands in for that folder.
      File('${tmp.path}/updater.vbs').writeAsStringSync('placeholder');
    });

    tearDown(() => tmp.deleteSync(recursive: true));

    AppState buildApp() {
      // No key store is touched on this path, so the real one is never asked
      // anything and no platform channel is involved.
      final app = AppState();
      addTearDown(app.dispose);
      app.updatesEnabled = true;
      app.updater = Updater(
        currentVersion: '1.3.137+1',
        manifestUrl: 'https://example.invalid/latest.json',
        transport: transport,
        updatesDirectory: () async => tmp,
        rolledBackFile: () async => File('${tmp.path}/rolled-back-versions.txt'),
        launch: (program, args) async => launches.add([program, ...args]),
        exePath: '${tmp.path}/gempire_desktop.exe',
      );
      app.exitApp = (code) => exits.add(code);
      return app;
    }

    test('a check on its own installs nothing', () async {
      final app = buildApp();
      await app.checkForUpdates();
      expect(app.update, isNotNull);
      expect(app.update!.verdict, UpdateVerdict.available);
      expect(launches, isEmpty);
      expect(transport.downloads, 0);
    });

    test('pressing the button downloads, verifies and hands over to the updater', () async {
      final app = buildApp();
      await app.checkForUpdates();
      await app.takeUpdate();

      expect(transport.downloads, 1);
      expect(launches, hasLength(1));
      final command = launches.single;
      expect(command.first, 'wscript.exe');
      expect(command[1], endsWith('updater.vbs'));
      expect(command[2], endsWith('gempire-desktop.zip'), reason: 'the verified package');
      expect(command[3], endsWith('gempire_desktop.exe'));
      expect(command[4], 'update');
      expect(command[5], '1.3.138+1',
          reason: 'release and build, so the rollback list can name exactly what failed');
      expect(exits, [0], reason: 'the updater waits for this process to end');
      expect(app.updateError, isNull);
    });

    test('a package that fails its hash leaves the app running and says why', () async {
      transport.corrupt = true;
      final app = buildApp();
      await app.checkForUpdates();
      await app.takeUpdate();

      expect(launches, isEmpty, reason: 'nothing was handed to the updater');
      expect(exits, isEmpty);
      expect(app.updateError, Ar.updateHashMismatch);
      expect(app.updateInstalling, isFalse);
      expect(File('${tmp.path}/gempire-desktop.zip').existsSync(), isFalse);
    });

    test('a rollback offer needs a deliberate override to launch', () async {
      File('${tmp.path}/rolled-back-versions.txt').writeAsStringSync('1.3.138+1\n');
      final app = buildApp();
      await app.checkForUpdates();
      expect(app.update, isNull);
      expect(app.rolledBackUpdate?.manifest?.build, 1);
      await app.takeUpdate();
      expect(transport.downloads, 0);
      await app.takeUpdate(overrideRollback: true);
      expect(transport.downloads, 1);
      expect(launches, hasLength(1));
    });

    test('"later" clears the offer without downloading anything', () async {
      final app = buildApp();
      await app.checkForUpdates();
      app.dismissUpdate();
      expect(app.update, isNull);
      expect(transport.downloads, 0);
    });
  });
}

/// Serves one manifest and one package, and can corrupt the bytes after the
/// manifest has promised their hash.
class FakeTransport implements UpdateTransport {
  FakeTransport({required this.package});

  final List<int> package;
  bool corrupt = false;
  int downloads = 0;

  @override
  Future<String> readText(Uri uri) async => jsonEncode({
        'channel': 'windows-desktop',
        'version': '1.3.138',
        'build': 1,
        'display': '1.3.138 (1)',
        'file': 'gempire-desktop.zip',
        'url': 'https://example.invalid/package.zip',
        'sha256': sha256.convert(package).toString(),
        'size': package.length,
        'min_supported': '1.0.0',
        'revoked': <String>[],
      });

  @override
  Future<int> download(Uri uri, File target, {void Function(int received, int total)? onProgress, UpdateCancellation? cancellation}) async {
    downloads++;
    final bytes = corrupt ? List<int>.filled(package.length, 0) : package;
    await target.writeAsBytes(bytes);
    onProgress?.call(bytes.length, bytes.length);
    return bytes.length;
  }
}

