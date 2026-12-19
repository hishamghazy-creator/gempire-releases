// The shapes the human-resources pages read, parsed once.
//
// Every field here comes from an endpoint the web itself calls, so a value on
// this PC and the same value on the web are the same number from the same
// place. Nothing is recomputed: the month's lateness is the server's
// `late_month_minutes`, the leave balance is the server's `leave_remaining`.
// A client that subtracts is a second opinion that will disagree with the web
// the first time a rule changes.
library;

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? 0;
}

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value == null) return null;
  return int.tryParse('$value');
}

String _str(Object? value) => value == null ? '' : '$value';

bool _bool(Object? value) => value == true;

Map<String, dynamic> _map(Object? value) =>
    value is Map ? value.cast<String, dynamic>() : const <String, dynamic>{};

List<Map<String, dynamic>> _rows(Object? value) => value is List
    ? [
        for (final row in value)
          if (row is Map) row.cast<String, dynamic>(),
      ]
    : const <Map<String, dynamic>>[];

/// `GET /attendance/today`: the person's own day, the month's lateness, and
/// what this account is allowed to see on the register.
class AttendanceToday {
  const AttendanceToday({
    required this.workDate,
    required this.workStart,
    required this.workEnd,
    required this.lateMonthMinutes,
    required this.record,
    required this.isManagement,
    required this.canViewRegister,
    required this.canManualEntry,
    required this.canEditPunches,
    required this.officeCodeRequired,
    required this.officeCodeSeconds,
  });

  final String workDate;
  final String workStart;
  final String workEnd;
  final int lateMonthMinutes;
  final AttendanceRecord? record;
  final bool isManagement;
  final bool canViewRegister;
  final bool canManualEntry;
  final bool canEditPunches;
  final bool officeCodeRequired;
  final int officeCodeSeconds;

  static AttendanceToday? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, dynamic>();
    final record = map['record'];
    return AttendanceToday(
      workDate: _str(map['work_date']),
      workStart: _str(map['work_start']),
      workEnd: _str(map['work_end']),
      lateMonthMinutes: _int(map['late_month_minutes']),
      record: record is Map ? AttendanceRecord.fromJson(record) : null,
      isManagement: _bool(map['is_management']),
      canViewRegister: _bool(map['can_view_register']),
      canManualEntry: _bool(map['can_manual_entry']),
      canEditPunches: _bool(map['can_edit_punches']),
      officeCodeRequired: _bool(map['office_code_required']),
      officeCodeSeconds: _int(map['office_code_seconds']),
    );
  }
}

/// One punched day.
class AttendanceRecord {
  const AttendanceRecord({
    required this.workDate,
    required this.checkInLocal,
    required this.checkOutLocal,
    required this.lateMinutes,
    required this.overtimeMinutes,
    required this.source,
    required this.manualReason,
  });

  final String workDate;
  final String? checkInLocal;
  final String? checkOutLocal;
  final int lateMinutes;
  final int overtimeMinutes;
  final String source;
  final String? manualReason;

  bool get isManual => source == 'manual';

  static AttendanceRecord fromJson(Object? json) {
    final map = _map(json);
    final checkIn = _str(map['check_in_local']);
    final checkOut = _str(map['check_out_local']);
    final reason = _str(map['manual_reason']);
    return AttendanceRecord(
      workDate: _str(map['work_date']),
      checkInLocal: checkIn.isEmpty ? null : checkIn,
      checkOutLocal: checkOut.isEmpty ? null : checkOut,
      lateMinutes: _int(map['late_minutes']),
      overtimeMinutes: _int(map['overtime_minutes']),
      source: _str(map['source']),
      manualReason: reason.isEmpty ? null : reason,
    );
  }
}

/// `GET /attendance/my?days=30`: the person's own days and their overtime.
class AttendanceMine {
  const AttendanceMine({required this.records, required this.overtime});

  final List<AttendanceRecord> records;
  final List<Map<String, dynamic>> overtime;

  static AttendanceMine fromJson(Object? json) {
    final map = _map(json);
    return AttendanceMine(
      records: [
        for (final row in _rows(map['records']))
          AttendanceRecord.fromJson(row),
      ],
      overtime: _rows(map['overtime']),
    );
  }
}

/// One line of `GET /attendance/day?work_date=`: a person and their day.
class AttendanceDayRow {
  const AttendanceDayRow({
    required this.userId,
    required this.name,
    required this.record,
    required this.lateMonthMinutes,
  });

  final int userId;
  final String name;
  final AttendanceRecord? record;
  final int lateMonthMinutes;

  static AttendanceDayRow fromJson(Object? json) {
    final map = _map(json);
    final record = map['record'];
    return AttendanceDayRow(
      userId: _int(map['user_id']),
      name: _str(map['name']),
      record: record is Map ? AttendanceRecord.fromJson(record) : null,
      lateMonthMinutes: _int(map['late_month_minutes']),
    );
  }
}

/// `GET /attendance/settings`: the office network, the office code, and who
/// may change them. Read only here; the web owns the two save actions.
class AttendanceSettings {
  const AttendanceSettings({
    required this.networkConfigured,
    required this.networkCount,
    required this.clientIp,
    required this.onOfficeNetworkNow,
    required this.canEditSettings,
    required this.workStart,
    required this.workEnd,
    required this.officeCodeEnabled,
    required this.officeCodeSeconds,
    required this.officeScreenKey,
  });

  final bool networkConfigured;
  final int networkCount;
  final String clientIp;
  final bool onOfficeNetworkNow;
  final bool canEditSettings;
  final String workStart;
  final String workEnd;
  final bool officeCodeEnabled;
  final int officeCodeSeconds;
  final String officeScreenKey;

  static AttendanceSettings? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, dynamic>();
    return AttendanceSettings(
      networkConfigured: _bool(map['office_network_configured']),
      networkCount: _int(map['office_network_count']),
      clientIp: _str(map['client_ip']),
      onOfficeNetworkNow: _bool(map['on_office_network_now']),
      canEditSettings: _bool(map['can_edit_settings']),
      workStart: _str(map['work_start']),
      workEnd: _str(map['work_end']),
      officeCodeEnabled: _bool(map['office_code_enabled']),
      officeCodeSeconds: _int(map['office_code_seconds']),
      officeScreenKey: _str(map['office_screen_key']),
    );
  }
}

/// One leave request, as `GET /hr/leave` returns it.
class LeaveEntry {
  const LeaveEntry({
    required this.leaveId,
    required this.userId,
    required this.startDate,
    required this.endDate,
    required this.days,
    required this.status,
    required this.kind,
    required this.isPaid,
    required this.requestedAt,
    required this.decisionNote,
  });

  final int leaveId;
  final int userId;
  final String startDate;
  final String endDate;
  final int days;
  final String status;
  final String kind;
  final bool isPaid;
  final String requestedAt;
  final String? decisionNote;

  static LeaveEntry fromJson(Object? json) {
    final map = _map(json);
    final note = _str(map['decision_note']);
    return LeaveEntry(
      leaveId: _int(map['leave_id']),
      userId: _int(map['user_id']),
      startDate: _str(map['start_date']),
      endDate: _str(map['end_date']),
      days: _int(map['days']),
      status: _str(map['status']),
      kind: _str(map['kind']),
      isPaid: _bool(map['is_paid']),
      requestedAt: _str(map['requested_at']),
      decisionNote: note.isEmpty ? null : note,
    );
  }
}

/// One line of `GET /internal/employees`.
class EmployeeRow {
  const EmployeeRow({
    required this.userId,
    required this.name,
    required this.roleId,
    required this.departmentId,
    required this.jobTitle,
    required this.isActive,
    required this.isAdmin,
    required this.createdAt,
  });

  final int userId;
  final String name;
  final int? roleId;
  final int? departmentId;
  final String? jobTitle;
  final bool isActive;
  final bool isAdmin;
  final String createdAt;

  static EmployeeRow fromJson(Object? json) {
    final map = _map(json);
    final title = _str(map['job_title']);
    return EmployeeRow(
      userId: _int(map['user_id']),
      name: _str(map['name']),
      roleId: _intOrNull(map['organizational_role_id']),
      departmentId: _intOrNull(map['department_id']),
      jobTitle: title.isEmpty ? null : title,
      isActive: _bool(map['is_active']),
      isAdmin: _bool(map['is_technical_administrator']),
      createdAt: _str(map['created_at']),
    );
  }
}

/// One line of `GET /departments`, with the roles that hang off it.
class DepartmentRow {
  const DepartmentRow({
    required this.id,
    required this.name,
    required this.status,
    required this.roles,
    required this.parentId,
    required this.headUserId,
  });

  final int id;
  final String name;
  final String status;
  final List<({int id, String name})> roles;
  final int? parentId;
  final int? headUserId;

  bool get isActive => status == 'active';

  static DepartmentRow fromJson(Object? json) {
    final map = _map(json);
    return DepartmentRow(
      id: _int(map['department_id']),
      name: _str(map['department_name']),
      status: _str(map['status']),
      roles: [
        for (final role in _rows(map['roles']))
          (id: _int(role['role_id']), name: _str(role['role_name'])),
      ],
      parentId: _intOrNull(map['parent_department_id']),
      headUserId: _intOrNull(map['head_user_id']),
    );
  }
}

/// `GET /internal/employee-card/me`: the person's own card.
class EmployeeCard {
  const EmployeeCard({
    required this.userId,
    required this.name,
    required this.jobTitle,
    required this.departmentName,
    required this.roleName,
    required this.isActive,
    required this.joinedAt,
    required this.salary,
    required this.payrollCount,
    required this.bonusCount,
    required this.deductionCount,
    required this.advanceCount,
  });

  final int userId;
  final String name;
  final String jobTitle;
  final String departmentName;
  final String roleName;
  final bool isActive;
  final String joinedAt;
  final String? salary;
  final int payrollCount;
  final int bonusCount;
  final int deductionCount;
  final int advanceCount;

  static EmployeeCard? fromJson(Object? json) {
    if (json is! Map) return null;
    final map = json.cast<String, dynamic>();
    final salary = map['salary'];
    final amount = salary is Map ? _str(salary['amount']) : _str(salary);
    return EmployeeCard(
      userId: _int(map['user_id']),
      name: _str(map['name']),
      jobTitle: _str(map['job_title']),
      departmentName: _str(map['department_name']),
      roleName: _str(map['role_name']),
      isActive: _bool(map['is_active']),
      joinedAt: _str(map['joined_at']),
      salary: amount.isEmpty ? null : amount,
      payrollCount: (map['payroll'] as List?)?.length ?? 0,
      bonusCount: (map['bonuses'] as List?)?.length ?? 0,
      deductionCount: (map['deductions'] as List?)?.length ?? 0,
      advanceCount: (map['advances'] as List?)?.length ?? 0,
    );
  }
}

/// One row of `GET /job-titles`: the company's own list of job titles, which is
/// what the web's employee form offers in its «المسمى الوظيفي» picker.
class JobTitleRow {
  const JobTitleRow({required this.id, required this.name});

  final int id;
  final String name;

  static List<JobTitleRow> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          JobTitleRow(
            id: _int(row['job_title_id']),
            name: _str(row['title_name']),
          ),
    ];
  }
}

/// One row of `GET /hr/late-permissions?user_id=`: a lateness permission the
/// person asked for (or was granted on their behalf).
class LatePermissionRow {
  const LatePermissionRow({
    required this.id,
    required this.day,
    required this.minutes,
    required this.note,
    required this.status,
  });

  final int id;
  final String day;
  final int minutes;
  final String? note;
  final String status;

  static List<LatePermissionRow> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          LatePermissionRow(
            id: _int(row['permission_id'] ?? row['late_permission_id']),
            day: _str(row['day']),
            minutes: _int(row['minutes_allowed'] ?? row['minutes']),
            note: _str(row['note'] ?? row['reason']).isEmpty
                ? null
                : _str(row['note'] ?? row['reason']),
            status: _str(row['status']),
          ),
    ];
  }
}

/// One row of `GET /hr/payslips/mine`: a payslip the payroll run produced for
/// this person. The month and the net are the two facts the card shows; every
/// other field stays where the finance screens read it.
class PayslipRow {
  const PayslipRow({
    required this.id,
    required this.period,
    required this.net,
    required this.status,
  });

  final int id;
  final String period;
  final String net;
  final String status;

  static List<PayslipRow> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          PayslipRow(
            id: _int(row['payslip_id'] ?? row['id']),
            period: _period(row),
            net: _str(row['net'] ?? row['net_total'] ?? row['net_amount']),
            status: _str(row['status']),
          ),
    ];
  }

  /// 2026-12, or the month's own name when the server sends one. A row without
  /// either says so instead of showing an empty cell.
  static String _period(Map<String, dynamic> row) {
    final year = _intOrNull(row['period_year'] ?? row['year']);
    final month = _intOrNull(row['period_month'] ?? row['month']);
    if (year != null && month != null) {
      return '$year-${month.toString().padLeft(2, '0')}';
    }
    final label = _str(row['period'] ?? row['period_label']);
    return label.isEmpty ? '—' : label;
  }
}

/// One row of `GET /hr/penalties?user_id=`: a penalty recorded against the
/// person, with the memo the law requires next to it.
class PenaltyRow {
  const PenaltyRow({
    required this.id,
    required this.day,
    required this.kind,
    required this.days,
    required this.memo,
  });

  final int id;
  final String day;
  final String kind;
  final String days;
  final String? memo;

  static List<PenaltyRow> listFromJson(Object? json) {
    final raw = json is Map ? json['items'] : json;
    if (raw is! List) return const [];
    return [
      for (final row in raw)
        if (row is Map<String, dynamic>)
          PenaltyRow(
            id: _int(row['penalty_id']),
            day: _str(row['day'] ?? row['worked_day']),
            kind: _str(row['kind']),
            days: _str(row['days_deducted']),
            memo: _str(row['memo'] ?? row['reason']).isEmpty
                ? null
                : _str(row['memo'] ?? row['reason']),
          ),
    ];
  }
}
