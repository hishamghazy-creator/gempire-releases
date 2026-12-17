/// The app's half of the desktop update path.
///
/// The other half already exists and is not changed here: the workflow writes a
/// release and a `latest.json` pointing at it, and `updater.ps1` replaces the
/// installed program with a downloaded package and puts the previous version
/// back if the new one never shows a screen. What was missing was the thing
/// that reads the manifest, tells the person a new version is ready, and hands
/// the verified package to those scripts. That is this file.
///
/// Three rules it keeps, and they are the reason it is not a one-liner:
///
///  * Nothing is installed without the person saying so. A check that finds a
///    new version changes a word on screen and nothing else.
///  * Nothing is installed that does not match the manifest. The size and the
///    SHA-256 of the downloaded file are both checked, and a package that fails
///    either is deleted and reported, never handed to the updater.
///  * A version that must not run is not offered as a choice. If this build's
///    version is in `revoked`, or is older than `min_supported`, the person is
///    told they have to update rather than asked whether they want to.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Where the channel pointer lives.
///
/// A release asset, so it is a plain file that can be edited from Cairo without
/// touching a PC, and it downloads without authentication because the release
/// repository is public. Overridable at build time for a test channel.
const String kDefaultManifestUrl = String.fromEnvironment(
  'GEMPIRE_UPDATE_URL',
  defaultValue:
      'https://github.com/hishamghazy-creator/gempire-releases/releases/download/desktop-latest/latest.json',
);

/// A version as the ERP counts it: three numbers plus this app's own build
/// counter. Comparison is integers, left to right; a build is only ever
/// replaced by a strictly greater one.
@immutable
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, this.build);

  final int major;
  final int minor;
  final int patch;
  final int build;

  /// `1.3.137+12`, or `1.3.137` (build 0) when the counter is not given.
  static AppVersion? tryParse(String text) {
    final match = RegExp(r'^\s*(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?\s*$').firstMatch(text);
    if (match == null) return null;
    return AppVersion(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.tryParse(match.group(4) ?? '') ?? 0,
    );
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    return build.compareTo(other.build);
  }

  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator <(AppVersion other) => compareTo(other) < 0;

  @override
  String toString() => '$major.$minor.$patch+$build';

  /// The three-number form, for comparing against `min_supported`, which has no
  /// build counter.
  String get short => '$major.$minor.$patch';

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.major == major &&
      other.minor == minor &&
      other.patch == patch &&
      other.build == build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);
}

/// What `latest.json` says. Field names match the workflow that writes it.
@immutable
class UpdateManifest {
  const UpdateManifest({
    required this.channel,
    required this.version,
    required this.build,
    required this.display,
    required this.file,
    required this.url,
    required this.sha256,
    required this.size,
    required this.minSupported,
    required this.revoked,
    this.publishedAt = '',
  });

  final String channel;
  final String version;

  /// This app's own counter for the release. The workflow writes it beside
  /// `version`, so the comparison uses both: `1.3.137+2` replaces `1.3.137+1`.
  final int build;
  final String display;
  final String file;
  final String url;
  final String sha256;
  final int size;
  final String minSupported;

  /// Versions that must not keep running. If this build's version is here, the
  /// person is told to update rather than offered the choice.
  final List<String> revoked;

  final String publishedAt;

  static UpdateManifest? tryParse(String text) {
    try {
      final json = jsonDecode(text);
      if (json is! Map) return null;
      final version = json['version'];
      final url = json['url'];
      final sha = json['sha256'];
      if (version is! String || url is! String || sha is! String) return null;
      final size = json['size'];
      final revoked = json['revoked'];
      final build = json['build'];
      return UpdateManifest(
        channel: '${json['channel'] ?? ''}',
        version: version,
        build: build is int ? build : int.tryParse('$build') ?? 0,
        display: '${json['display'] ?? version}',
        file: '${json['file'] ?? ''}',
        url: url,
        sha256: sha.toLowerCase(),
        size: size is int ? size : int.tryParse('$size') ?? -1,
        minSupported: '${json['min_supported'] ?? '0.0.0'}',
        revoked: revoked is List ? revoked.map((e) => '$e').toList() : const [],
        publishedAt: '${json['published_at'] ?? ''}',
      );
    } catch (_) {
      return null;
    }
  }
}

/// What the check decided. The screen shows one sentence per verdict, and the
/// app never guesses which one it is.
enum UpdateVerdict {
  /// This build is the newest one on the channel.
  upToDate,

  /// A newer build exists and the person may take it or leave it.
  available,

  /// This build must not keep running (revoked, or below `min_supported`), so
  /// the update is not offered as a choice.
  mustUpdate,

  /// The manifest could not be read or made no sense. Nothing is offered, and
  /// nothing is downloaded.
  unreadable,
}

@immutable
class UpdateDecision {
  const UpdateDecision(this.verdict, {this.manifest, this.reason = ''});

  final UpdateVerdict verdict;
  final UpdateManifest? manifest;
  final String reason;

  bool get offersAnUpdate =>
      verdict == UpdateVerdict.available || verdict == UpdateVerdict.mustUpdate;
}

/// A package that did not match its manifest. Never handed to the updater.
class UpdateVerificationException implements Exception {
  UpdateVerificationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// How the updater reaches the network. Injected so a test can serve a
/// manifest and a package without a network or a Windows machine.
abstract class UpdateTransport {
  Future<String> readText(Uri uri);

  /// Writes the body to [target]. Returns the number of bytes written.
  Future<int> download(Uri uri, File target, {void Function(int received, int total)? onProgress});
}

/// The real one: `dart:io`, so the app gains no dependency and the lockfile the
/// build checks does not move.
class HttpUpdateTransport implements UpdateTransport {
  HttpUpdateTransport({this.timeout = const Duration(seconds: 30)});

  final Duration timeout;

  Future<HttpClient> _client() async {
    final client = HttpClient()..connectionTimeout = timeout;
    return client;
  }

  @override
  Future<String> readText(Uri uri) async {
    final client = await _client();
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode} for $uri', uri: uri);
      }
      return await response.transform(utf8.decoder).join().timeout(timeout);
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<int> download(Uri uri, File target, {void Function(int received, int total)? onProgress}) async {
    final client = await _client();
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode} for $uri', uri: uri);
      }
      final total = response.contentLength;
      var received = 0;
      final sink = target.openWrite();
      try {
        await for (final chunk in response.timeout(timeout)) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      return received;
    } finally {
      client.close(force: true);
    }
  }
}

/// Reads the channel, decides, downloads and hands over.
class Updater {
  Updater({
    required this.currentVersion,
    this.manifestUrl = kDefaultManifestUrl,
    UpdateTransport? transport,
    Future<Directory> Function()? updatesDirectory,
    Future<File> Function()? rolledBackFile,
    Future<void> Function(String program, List<String> arguments)? launch,
    String? exePath,
  })  : _transport = transport ?? HttpUpdateTransport(),
        _updatesDirectory = updatesDirectory ?? defaultUpdatesDirectory,
        _rolledBackFile = rolledBackFile ?? defaultRolledBackFile,
        _launch = launch ?? _startDetached,
        _exePath = exePath;

  /// This build's version, from `GEMPIRE_VERSION` (set at build time from
  /// `pubspec.yaml`) or, when that is absent, the counter Dart reports.
  final String currentVersion;
  final String manifestUrl;
  final UpdateTransport _transport;
  final Future<Directory> Function() _updatesDirectory;
  final Future<File> Function() _rolledBackFile;
  final Future<void> Function(String program, List<String> arguments) _launch;
  final String? _exePath;

  /// `%LOCALAPPDATA%\G-EMPIRE\updates`, beside the app folder the updater
  /// replaces, so a package is never inside the folder being swapped.
  static Future<Directory> defaultUpdatesDirectory() async {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    final root = (localAppData != null && localAppData.isNotEmpty)
        ? Directory('$localAppData\\G-EMPIRE')
        : Directory('${Directory.systemTemp.path}/G-EMPIRE');
    final updates = Directory('${root.path}${Platform.pathSeparator}updates');
    if (!await updates.exists()) await updates.create(recursive: true);
    return updates;
  }

  /// The versions `updater.ps1` rolled back on this PC, one per line. A build
  /// that failed here once must not be offered again every six hours: a nag
  /// like that teaches the person to ignore the strip, which is worse than
  /// having none.
  static Future<File> defaultRolledBackFile() async {
    final localAppData = Platform.environment['LOCALAPPDATA'];
    final root = (localAppData != null && localAppData.isNotEmpty)
        ? '$localAppData\\G-EMPIRE'
        : '${Directory.systemTemp.path}/G-EMPIRE';
    return File('$root${Platform.pathSeparator}rolled-back-versions.txt');
  }

  /// The entries as written. Older builds recorded only the release
  /// (`1.3.138`); this one records the build too (`1.3.138+1`), so a fixed
  /// build of the same release is not suppressed by an older failure.
  Future<Set<String>> rolledBackVersions() async {
    try {
      final file = await _rolledBackFile();
      if (!await file.exists()) return const {};
      final lines = await file.readAsLines();
      return lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toSet();
    } catch (_) {
      // An unreadable list means "nothing known to be bad", which offers an
      // update the person may decline. Never a reason to fail the check.
      return const {};
    }
  }

  static Future<void> _startDetached(String program, List<String> arguments) async {
    await Process.start(program, arguments, mode: ProcessStartMode.detached);
  }

  /// Reads the manifest and decides. Never throws: a network fault or a
  /// nonsense manifest is [UpdateVerdict.unreadable] with a reason, because a
  /// failed check must not interrupt the person's work.
  Future<UpdateDecision> check() async {
    final UpdateManifest? manifest;
    try {
      manifest = UpdateManifest.tryParse(await _transport.readText(Uri.parse(manifestUrl)));
    } on Object catch (e) {
      return UpdateDecision(UpdateVerdict.unreadable, reason: '$e');
    }
    if (manifest == null) {
      return const UpdateDecision(UpdateVerdict.unreadable, reason: 'the manifest made no sense');
    }
    final decision = decide(manifest, currentVersion);
    if (decision.verdict != UpdateVerdict.available) return decision;

    // A version this PC already rolled back is not offered again. "Must
    // update" is not filtered: a withdrawn or too-old build has to be
    // replaced whatever happened last time.
    final bad = await rolledBackVersions();
    final identity = '${manifest.version}+${manifest.build}';
    if (bad.contains(identity) || bad.contains(manifest.version)) {
      return UpdateDecision(UpdateVerdict.upToDate,
          manifest: manifest, reason: 'this build was rolled back on this PC');
    }
    return decision;
  }

  /// The comparison on its own, so it can be proved without a network.
  static UpdateDecision decide(UpdateManifest manifest, String current) {
    final ours = AppVersion.tryParse(current);
    final published = AppVersion.tryParse(manifest.version);
    final theirs = published == null
        ? null
        : AppVersion(published.major, published.minor, published.patch, manifest.build);
    final floor = AppVersion.tryParse(manifest.minSupported) ??
        const AppVersion(0, 0, 0, 0);
    if (ours == null || theirs == null) {
      return const UpdateDecision(UpdateVerdict.unreadable, reason: 'a version number made no sense');
    }
    final revoked = manifest.revoked.map(AppVersion.tryParse).whereType<AppVersion>().toList();
    if (revoked.contains(ours)) {
      return UpdateDecision(UpdateVerdict.mustUpdate, manifest: manifest,
          reason: 'this version was withdrawn');
    }
    // The floor is compared without the build counter: `min_supported` names an
    // ERP release, not one of this app's builds.
    if (ours.short == floor.short ? false : ours.compareTo(floor) < 0) {
      return UpdateDecision(UpdateVerdict.mustUpdate, manifest: manifest,
          reason: 'this version is older than the oldest one the server supports');
    }
    if (theirs > ours) {
      return UpdateDecision(UpdateVerdict.available, manifest: manifest,
          reason: 'a newer version is published');
    }
    return const UpdateDecision(UpdateVerdict.upToDate);
  }

  /// Downloads [manifest]'s package, checks its size and its SHA-256, and
  /// returns the file only when both match.
  ///
  /// A package that fails either check is deleted, so a half-written or wrong
  /// file cannot be left where the next attempt would pick it up.
  Future<File> download(UpdateManifest manifest, {void Function(int received, int total)? onProgress}) async {
    final dir = await _updatesDirectory();
    final name = manifest.file.isNotEmpty ? manifest.file : 'gempire-desktop-${manifest.version}.zip';
    final target = File('${dir.path}${Platform.pathSeparator}$name');
    final partial = File('${target.path}.part');
    if (await partial.exists()) await partial.delete();

    final written = await _transport.download(Uri.parse(manifest.url), partial, onProgress: onProgress);

    if (manifest.size > 0 && written != manifest.size) {
      await _delete(partial);
      throw UpdateVerificationException(
          'The downloaded package is $written bytes and the manifest says ${manifest.size}. '
          'Nothing was installed.');
    }
    final digest = await _sha256Of(partial);
    if (digest != manifest.sha256) {
      await _delete(partial);
      throw UpdateVerificationException(
          'The downloaded package does not match the manifest: expected ${manifest.sha256}, got $digest. '
          'Nothing was installed.');
    }
    if (await target.exists()) await target.delete();
    return partial.rename(target.path);
  }

  /// Hands a verified package to `updater.vbs`, which runs the PowerShell
  /// updater without a console window and then restarts the app.
  ///
  /// The scripts ship beside the exe (the build copies `windows/dist` into the
  /// release folder), so the path is worked out from the running executable
  /// rather than assumed.
  Future<void> install(File package, UpdateManifest manifest) async {
    // Whether this is a Windows PC is decided by the caller (AppState only
    // checks on Windows); what is checked here is that the scripts the update
    // depends on are actually beside the exe.
    final exe = _exePath ?? Platform.resolvedExecutable;
    final folder = File(exe).parent.path;
    final vbs = '$folder${Platform.pathSeparator}updater.vbs';
    if (!File(vbs).existsSync()) {
      throw StateError('The updater is missing from this install: $vbs');
    }
    await _launch('wscript.exe',
        [vbs, package.path, exe, 'update', '${manifest.version}+${manifest.build}']);
  }

  static Future<String> _sha256Of(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  static Future<void> _delete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Leaving a .part behind is harmless: the next attempt deletes it first.
    }
  }
}
