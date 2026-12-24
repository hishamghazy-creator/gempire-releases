/// The attendance register sheet, read the way the web's page reads it.
///
/// The web builds `/attendance/register` from two reads: `/attendance/day`
/// (one row per employee, with the punch if there is one) and
/// `/attendance/day-records` (the day's records per person, and the punches
/// that were refused). This file parses those two bodies and holds the four
/// rules the page and its counters share, so the desktop cannot compute a
/// state the web would compute differently:
///
/// * a person on approved leave shows إجازة, never غايب;
/// * on today's date before 18:00 a person with no punch reads "not
///   registered yet", and only after 18:00 does that become غايب;
/// * the five counters are the same five filters, so a count and the list it
///   opens always agree;
/// * the month's late figure is the server's `late_month_minutes`, never a
///   total this client adds up.
library;

/// What one row of the day is, in one word.
import '../../i18n/loc.dart';
enum AttendanceRowState { present, late, absent, notYet, leave }

/// The day's filters, in the order the web draws its five counters.
enum AttendanceFilter { present, late, absent, manual, notYet }

/// One punch, as `/attendance/day` returns it under `record`.
class AttendancePunch {
  const AttendancePunch({
    required this.attendanceId,
    this.checkInLocal,
    this.checkOutLocal,
    this.checkInIpMatched,
    this.checkOutIpMatched,
    this.source = '',
    this.manualReason,
    this.lateMinutes = 0,
    this.overtimeMinutes = 0,
  });

  final int attendanceId;
  final String? checkInLocal;
  final String? checkOutLocal;
  final bool? checkInIpMatched;
  final bool? checkOutIpMatched;
  final String source;
  final String? manualReason;
  final int lateMinutes;
  final int overtimeMinutes;

  /// Manual entry is a source, not a guess from a missing address.
  bool get isManual => source.toLowerCase() == 'manual';

  /// A punch whose address was not the office's: the row says so.
  bool get offNetwork =>
      checkInIpMatched == false || checkOutIpMatched == false;

  static AttendancePunch? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final id = json['attendance_id'];
    return AttendancePunch(
      attendanceId: id is int ? id : int.tryParse('$id') ?? 0,
      checkInLocal: _text(json['check_in_local']),
      checkOutLocal: _text(json['check_out_local']),
      checkInIpMatched: _flag(json['check_in_ip_matched']),
      checkOutIpMatched: _flag(json['check_out_ip_matched']),
      source: _text(json['source']) ?? '',
      manualReason: _text(json['manual_reason']),
      lateMinutes: _int(json['late_minutes']),
      overtimeMinutes: _int(json['overtime_minutes']),
    );
  }
}

/// One employee's line in the day sheet.
class AttendanceEmployee {
  const AttendanceEmployee({
    required this.userId,
    required this.name,
    this.punch,
    this.lateMonthMinutes = 0,
  });

  final int userId;
  final String name;
  final AttendancePunch? punch;
  final int lateMonthMinutes;

  static AttendanceEmployee? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final id = json['user_id'];
    final name = _text(json['name']);
    if (id == null || name == null) return null;
    return AttendanceEmployee(
      userId: id is int ? id : int.tryParse('$id') ?? 0,
      name: name,
      punch: AttendancePunch.fromJson(json['record']),
      lateMonthMinutes: _int(json['late_month_minutes']),
    );
  }
}

/// `/attendance/day` for one date.
class AttendanceDaySheet {
  const AttendanceDaySheet({
    required this.workDate,
    required this.employees,
    this.canExport = false,
  });

  final String workDate;
  final List<AttendanceEmployee> employees;

  /// The server decides who may export the month; the page only hides a
  /// button it was told not to show.
  final bool canExport;

  static AttendanceDaySheet? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final employees = <AttendanceEmployee>[];
    final list = json['employees'];
    if (list is List) {
      for (final row in list) {
        final employee = AttendanceEmployee.fromJson(row);
        if (employee != null) employees.add(employee);
      }
    }
    return AttendanceDaySheet(
      workDate: _text(json['work_date']) ?? '',
      employees: employees,
      canExport: json['can_export_register'] == true,
    );
  }
}

/// One of the day's records: a leave, a permission, a manual entry, a note.
class AttendanceDayRecord {
  const AttendanceDayRecord({
    required this.kind,
    this.text,
    this.minutes,
    this.hours,
    this.days,
    this.fromDate,
    this.toDate,
  });

  final String kind;
  final String? text;
  final int? minutes;
  final double? hours;
  final int? days;
  final String? fromDate;
  final String? toDate;

  static AttendanceDayRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final kind = _text(json['kind']);
    if (kind == null) return null;
    final hours = json['hours'];
    return AttendanceDayRecord(
      kind: kind,
      text: _text(json['text']),
      minutes: json['minutes'] is int ? json['minutes'] as int : null,
      hours: hours is num ? hours.toDouble() : null,
      days: json['days'] is int ? json['days'] as int : null,
      fromDate: _text(json['from_date']),
      toDate: _text(json['to_date']),
    );
  }
}

/// A punch the server refused. Never attendance: an attempt explains a day,
/// it is not a record of one.
class AttendanceAttempt {
  const AttendanceAttempt({
    required this.userId,
    required this.at,
    this.recordedAt,
    this.ip = '',
    this.allowed = false,
    this.ownEntry = false,
    this.text,
  });

  final int userId;
  final String at;
  final String? recordedAt;
  final String ip;
  final bool allowed;
  final bool ownEntry;
  final String? text;

  static AttendanceAttempt? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final id = json['user_id'];
    if (id == null) return null;
    return AttendanceAttempt(
      userId: id is int ? id : int.tryParse('$id') ?? 0,
      at: _text(json['at']) ?? '',
      recordedAt: _text(json['recorded_at']),
      ip: _text(json['ip']) ?? '',
      allowed: json['allowed'] == true,
      ownEntry: json['own_entry'] == true,
      text: _text(json['text']),
    );
  }
}

/// `/attendance/day-records` for one date.
class AttendanceDayRecords {
  const AttendanceDayRecords({required this.byEmployee, required this.attempts});

  const AttendanceDayRecords.empty()
    : byEmployee = const {},
      attempts = const [];

  final Map<int, List<AttendanceDayRecord>> byEmployee;
  final List<AttendanceAttempt> attempts;

  List<AttendanceDayRecord> forEmployee(int userId) =>
      byEmployee[userId] ?? const [];

  static AttendanceDayRecords? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final byEmployee = <int, List<AttendanceDayRecord>>{};
    final employees = json['employees'];
    if (employees is List) {
      for (final row in employees) {
        if (row is! Map) continue;
        final json = row.cast<String, dynamic>();
        final id = json['user_id'];
        if (id == null) continue;
        final userId = id is int ? id : int.tryParse('$id') ?? 0;
        final records = <AttendanceDayRecord>[];
        final list = json['records'];
        if (list is List) {
          for (final record in list) {
            final parsed = AttendanceDayRecord.fromJson(record);
            if (parsed != null) records.add(parsed);
          }
        }
        byEmployee[userId] = records;
      }
    }
    final attempts = <AttendanceAttempt>[];
    final attemptList = json['attempts'];
    if (attemptList is List) {
      for (final row in attemptList) {
        final parsed = AttendanceAttempt.fromJson(row);
        if (parsed != null) attempts.add(parsed);
      }
    }
    return AttendanceDayRecords(byEmployee: byEmployee, attempts: attempts);
  }
}

/// The rules the table and the counters both use. Written once, as the web
/// writes them once, so the count and the list cannot disagree.
abstract final class AttendanceRegisterRules {
  /// The working day ends at 18:00, the same hour the web and the app use.
  static const workdayEndHour = 18;

  static bool onLeave(
    AttendanceEmployee employee,
    List<AttendanceDayRecord> records,
  ) => records.any((record) => record.kind == 'leave');

  static bool notYet(
    AttendanceEmployee employee,
    List<AttendanceDayRecord> records, {
    required bool isToday,
    required DateTime now,
  }) =>
      isToday &&
      now.hour < workdayEndHour &&
      employee.punch == null &&
      !onLeave(employee, records);

  static bool absent(
    AttendanceEmployee employee,
    List<AttendanceDayRecord> records, {
    required bool isToday,
    required DateTime now,
  }) =>
      employee.punch == null &&
      !onLeave(employee, records) &&
      !notYet(employee, records, isToday: isToday, now: now);

  static AttendanceRowState state(
    AttendanceEmployee employee,
    List<AttendanceDayRecord> records, {
    required bool isToday,
    required DateTime now,
  }) {
    final punch = employee.punch;
    if (punch == null) {
      if (onLeave(employee, records)) return AttendanceRowState.leave;
      if (notYet(employee, records, isToday: isToday, now: now)) {
        return AttendanceRowState.notYet;
      }
      return AttendanceRowState.absent;
    }
    return punch.lateMinutes > 0
        ? AttendanceRowState.late
        : AttendanceRowState.present;
  }

  static bool matches(
    AttendanceEmployee employee,
    List<AttendanceDayRecord> records,
    AttendanceFilter filter, {
    required bool isToday,
    required DateTime now,
  }) => switch (filter) {
    AttendanceFilter.present =>
      employee.punch != null && employee.punch!.lateMinutes <= 0,
    AttendanceFilter.late => (employee.punch?.lateMinutes ?? 0) > 0,
    AttendanceFilter.absent => absent(
      employee,
      records,
      isToday: isToday,
      now: now,
    ),
    AttendanceFilter.manual => employee.punch?.isManual == true,
    AttendanceFilter.notYet => notYet(
      employee,
      records,
      isToday: isToday,
      now: now,
    ),
  };

  /// Hours and minutes once it passes an hour, minutes below that — the web's
  /// own format, with its own two letters.
  static String late(int minutes, {required bool arabic}) {
    final h = webAr('h', arabic: arabic);
    final m = webAr('m', arabic: arabic);
    if (minutes <= 0) return '—';
    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final rest = minutes % 60;
      return rest == 0
          ? '$hours$h'
          : '$hours$h ${rest.toString().padLeft(2, '0')}$m';
    }
    return '$minutes$m';
  }

  /// How long the person was actually in, from the two punch stamps: the web
  /// prints this above the state chip and it is not a second lateness figure.
  static String worked(AttendancePunch? punch) {
    final inAt = _minutes(punch?.checkInLocal);
    final outAt = _minutes(punch?.checkOutLocal);
    if (inAt == null || outAt == null || outAt <= inAt) return '';
    final span = outAt - inAt;
    return '${span ~/ 60}:${(span % 60).toString().padLeft(2, '0')}';
  }

  static int? _minutes(String? clock) {
    if (clock == null) return null;
    final parts = clock.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return hour * 60 + minute;
  }
}

String? _text(Object? value) {
  if (value is String) return value.trim().isEmpty ? null : value;
  if (value == null) return null;
  return '$value';
}

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('$value') ?? 0;
}

bool? _flag(Object? value) => value is bool ? value : null;
