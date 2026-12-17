/// Offline-first sync engine for the G-EMPIRE ERP.
///
/// Shared by the Android app and the Windows desktop build, so the phone and
/// the PC run the same outbox, the same visibility rules and the same
/// conflict handling.
library;

export 'src/api.dart';
export 'src/engine.dart';
export 'src/models.dart';
export 'src/nav_rail.dart';
export 'src/posts.dart';
export 'src/policy.dart';
export 'src/store.dart';
export 'src/transport.dart';
