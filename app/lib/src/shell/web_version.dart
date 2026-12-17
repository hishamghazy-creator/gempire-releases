import 'dart:convert';
import 'dart:io';

/// Public deployment version shown by the web's own rail. This is deliberately
/// separate from the installer/update version and from the authenticated API.
const webVersionUrl = 'https://gempire-web.pages.dev/version.json';
final _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');

String? parseWebVersion(Object? json) {
  final value = json is Map ? json['version'] : null;
  return value is String &&
          value.length <= 36 &&
          _versionPattern.hasMatch(value)
      ? value
      : null;
}

Future<String?> fetchWebVersion() async {
  const deadline = Duration(seconds: 5);
  final client = HttpClient()..connectionTimeout = deadline;
  try {
    final request = await client
        .getUrl(Uri.parse(webVersionUrl))
        .timeout(deadline);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
    final response = await request.close().timeout(deadline);
    if (response.statusCode != 200) return null;
    final bytes = await response
        .timeout(deadline)
        .expand((chunk) => chunk)
        .take(1025)
        .toList()
        .timeout(deadline);
    if (bytes.length > 1024) return null;
    return parseWebVersion(jsonDecode(utf8.decode(bytes)));
  } on Exception {
    return null;
  } finally {
    client.close(force: true);
  }
}
