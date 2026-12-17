/// The leave balance a page shows, and the moment it was read.
///
/// Two reads make one card, and they are deliberately kept apart:
/// `GET /hr/profiles/{id}` carries the annual leave numbers and the trial
/// window, `GET /hr/comp-days/balance` carries the earned days. Nothing here
/// subtracts: `leave_remaining` is the server's own arithmetic, computed by the
/// same function the web reads, and a client that recomputes entitled minus
/// used disagrees with the web the first time a rule changes.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

class LeaveBalance {
  const LeaveBalance({
    required this.remaining,
    required this.allowance,
    required this.used,
    required this.yearStart,
    required this.yearEnd,
    required this.inProbation,
    required this.probationEnd,
    required this.earned,
    required this.fetchedAt,
  });

  /// leave_remaining, as the server computed it.
  final int remaining;

  /// leave_allowance, the denominator on the card.
  final int allowance;

  /// leave_used, kept so the page can answer "how many did I take" without
  /// working it out.
  final int used;

  final String yearStart;
  final String yearEnd;

  /// in_probation decides whether the chip is drawn at all, so a person who is
  /// not on probation never sees an empty chip.
  final bool inProbation;
  final String? probationEnd;

  /// comp-days `remaining`. Null when that second read did not land: unknown is
  /// not zero, and the page says so instead of printing a zero that looks like
  /// an answer.
  final int? earned;

  /// When this PC read it. The payloads carry the person's own record dates,
  /// not the moment the answer was computed, so the client stamps its own.
  final DateTime fetchedAt;

  /// Null when the payload is not the shape this page can draw: better a page
  /// that says it could not read than one that shows zeros with confidence.
  static LeaveBalance? fromPayloads(Object? profile, Object? compDays, {required DateTime fetchedAt}) {
    if (profile is! Map) return null;
    int? i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));
    final remaining = i(profile['leave_remaining']);
    if (remaining == null) return null;
    final comp = compDays is Map ? compDays : const {};
    return LeaveBalance(
      remaining: remaining,
      allowance: i(profile['leave_allowance']) ?? remaining,
      used: i(profile['leave_used']) ?? 0,
      yearStart: '${profile['leave_year_start'] ?? ''}',
      yearEnd: '${profile['leave_year_end'] ?? ''}',
      inProbation: profile['in_probation'] == true,
      probationEnd: profile['probation_end'] == null ? null : '${profile['probation_end']}',
      earned: compDays is Map ? (i(comp['remaining']) ?? 0) : null,
      fetchedAt: fetchedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'remaining': remaining,
        'allowance': allowance,
        'used': used,
        'year_start': yearStart,
        'year_end': yearEnd,
        'in_probation': inProbation,
        'probation_end': probationEnd,
        'earned': earned,
        'fetched_at': fetchedAt.toIso8601String(),
      };

  static LeaveBalance? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int? i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));
    final remaining = i(raw['remaining']);
    final fetched = DateTime.tryParse('${raw['fetched_at'] ?? ''}');
    if (remaining == null || fetched == null) return null;
    return LeaveBalance(
      remaining: remaining,
      allowance: i(raw['allowance']) ?? remaining,
      used: i(raw['used']) ?? 0,
      yearStart: '${raw['year_start'] ?? ''}',
      yearEnd: '${raw['year_end'] ?? ''}',
      inProbation: raw['in_probation'] == true,
      probationEnd: raw['probation_end'] == null ? null : '${raw['probation_end']}',
      earned: i(raw['earned']),
      fetchedAt: fetched,
    );
  }
}

/// Where the last successful read is kept.
///
/// An interface rather than a file directly, so a widget test can hand the page
/// a copy in memory: real file IO inside the test's fake clock is the kind of
/// thing that hangs a suite, and what the page has to get right is the marker,
/// not the filesystem.
abstract class LeaveBalanceStore {
  Future<LeaveBalance?> read(int userId);
  Future<void> write(int userId, LeaveBalance balance);
}

/// A store that keeps nothing on disk, for tests and for a page drawn before
/// this PC has ever read a balance.
class MemoryLeaveBalanceStore implements LeaveBalanceStore {
  MemoryLeaveBalanceStore([this.balance]);
  LeaveBalance? balance;

  @override
  Future<LeaveBalance?> read(int userId) async => balance;

  @override
  Future<void> write(int userId, LeaveBalance value) async => balance = value;
}

/// The last balance this PC managed to read, per account.
///
/// Kept so the page can show the number with the date it came from instead of
/// showing nothing, or showing a stale number dressed as live. Per account
/// because this is a shared office PC: one person's remaining days must never
/// be drawn on another person's screen.
class LeaveBalanceCache implements LeaveBalanceStore {
  LeaveBalanceCache(this.directory);
  final Directory directory;

  File _file(int userId) => File('${directory.path}/leave_balance_$userId.json');

  @override
  Future<LeaveBalance?> read(int userId) async {
    try {
      final file = _file(userId);
      if (!await file.exists()) return null;
      return LeaveBalance.fromJson(jsonDecode(await file.readAsString()));
    } catch (_) {
      // A cache that cannot be read is no cache, not a crash on the way in.
      return null;
    }
  }

  @override
  Future<void> write(int userId, LeaveBalance balance) async {
    try {
      await directory.create(recursive: true);
      await _file(userId).writeAsString(jsonEncode(balance.toJson()));
    } catch (_) {
      // Failing to keep a copy must never fail the read that just succeeded.
    }
  }

  /// The same folder the app already keeps its own files in.
  static Future<LeaveBalanceCache> forThisPc() async =>
      LeaveBalanceCache(await getApplicationSupportDirectory());
}
