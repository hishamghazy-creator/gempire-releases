import 'dart:io';

const startupStorageReadCode = 'GE-START-01';

enum StartupIssue {
  storageReadFailed(startupStorageReadCode);

  const StartupIssue(this.code);
  final String code;
}

/// Local, best-effort support log. Only a fixed event code and UTC time are
/// accepted. No exception strings, account details, paths or network upload.
class StartupDiagnostics {
  StartupDiagnostics({this.file});

  factory StartupDiagnostics.forWindows() {
    final appData = Platform.environment['LOCALAPPDATA'];
    return StartupDiagnostics(
      file: Platform.isWindows && appData != null && appData.isNotEmpty
          ? File('$appData\\G-Empire\\ERP\\startup.log')
          : null,
    );
  }

  final File? file;
  static const maxBytes = 16 * 1024;
  Future<void> _tail = Future<void>.value();

  Future<void> record(StartupIssue issue) {
    final target = file;
    if (target == null) return Future<void>.value();
    return _tail = _tail.then((_) async {
      try {
        final line =
            '${DateTime.now().toUtc().toIso8601String()} ${issue.code}\n';
        await target.parent.create(recursive: true);
        final recycle =
            await target.exists() &&
            (await target.length()) + line.length > maxBytes;
        await target.writeAsString(
          line,
          mode: recycle ? FileMode.write : FileMode.append,
        );
      } on FileSystemException {
        // Failure to log must not interfere with recovery or prevent a retry.
      }
    });
  }
}
