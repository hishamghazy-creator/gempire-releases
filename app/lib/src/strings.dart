/// One Arabic string table for the whole shell.
///
/// The web was translated to Arabic in full, and a desktop program whose own
/// chrome speaks English is rejected on sight whatever the engine does. The
/// wording here follows the same vocabulary the system already uses for these
/// concepts; where the web has an exact string for the same thing, this table
/// should take it verbatim rather than invent a second phrasing.
library;

import 'dart:convert';

class Ar {
  // shell
  static const appName = 'جي إمباير';
  static const workStation = 'ورك ستيشن';
  static const signIn = 'تسجيل الدخول';
  static const signOut = 'تسجيل الخروج من هذا الجهاز';
  static const server = 'عنوان السيرفر';
  static const email = 'البريد الإلكتروني';
  static const password = 'كلمة المرور';
  static const pin = 'الرقم السري';
  static const pinRepeat = 'تأكيد الرقم السري';
  static const open = 'فتح';
  static const setPinOpen = 'تعيين الرقم السري وفتح';
  static const pinChooseHint = 'اختر رقماً سرياً لهذا الجهاز. هو الذي يشفّر نسخة عملك المحفوظة هنا.';
  static const pinEnterHint = 'أدخل الرقم السري لفتح نسختك المحلية.';
  static const signInHint = 'سجّل الدخول مرة واحدة على هذا الجهاز. بعدها يفتح بالرقم السري، بالإنترنت أو بدونه.';

  // connection and sync
  static const online = 'متصل';
  static const offline = 'بدون اتصال — تعمل على النسخة المحلية';
  static const queued = 'في الانتظار';
  static const syncNow = 'مزامنة الآن';
  static const lastSync = 'آخر مزامنة';
  static const boardView = 'عرض اللوحة';
  static const listView = 'عرض القائمة';
  static const requestLeave = 'طلب إجازة';

  // states
  static const synced = 'متزامن';
  static const waiting = 'محفوظ هنا · في الانتظار';
  static const conflict = 'لم يُحفظ · تعارض';
  static const refused = 'لم يُحفظ · مرفوض';
  static const gone = 'لم يعد لك';

  // board and list
  static const nothingOnBoard = 'لا يوجد عمل على اللوحة الآن.';
  static const nothingAssigned = 'لا يوجد عمل مسند إليك الآن.';
  static const noStage = 'بدون مرحلة';
  static const stageMissing = 'المرحلة غير متاحة بدون اتصال';
  static const overdue = 'متأخر';
  static const today = 'اليوم';
  static const thisWeek = 'هذا الأسبوع';
  static const later = 'لاحقاً';
  static const noDate = 'بدون موعد';
  static const due = 'تسليم';

  // card
  static const task = 'مهمة';
  static const editCard = 'تعديل البطاقة';
  static const editTitleStatus = 'تعديل العنوان والحالة';
  static const title = 'العنوان';
  static const status = 'الحالة';
  static const cancel = 'إلغاء';
  static const save = 'حفظ';
  static const comments = 'التعليقات';
  static const noComments = 'لا توجد تعليقات بعد.';
  static const writeComment = 'اكتب تعليقاً';
  static const commentHint = 'يُحفظ على هذا الجهاز أولاً، ويُرسل عند رجوع الاتصال.';
  static const saveComment = 'حفظ التعليق';
  static const files = 'الملفات';
  static const attach = 'إرفاق ملفات';
  static const attachOnlineNote = 'الرفع يحتاج الاتصال ويكتمل قبل مغادرة الشاشة.';
  // Two plain sentences, both true: what needs the line, and what does not.
  static const attachOffline =
      'إرفاق الملفات محتاج اتصال. تعليقك والبطاقة محفوظين هنا، وهيتبعتوا لوحدهم لما الخط يرجع.';
  static const lastSynced = 'آخر مزامنة';
  static const signOutWithQueueTitle = 'لسه فيه كتابة ما اتبعتتش';
  static const signOutWithQueue = 'عندك كتابة محفوظة على الجهاز لسه ما وصلتش السيرفر. لو خرجت هتفضل هنا وتبعت لوحدها أول ما تدخل تاني على نفس الجهاز.';
  static const signOutAnyway = 'اخرج برضه';
  static const stay = 'رجوع';
  static const neverSynced = 'لسه ما اتزامنش';
  static const savedHereFirst = 'يُحفظ على هذا الجهاز أولاً. إذا انقطع الإنترنت في المكتب يُرسل عند رجوع الخط.';

  // refused block
  static const notSavedNoLongerYours = 'لم يُحفظ · لم يعد لك';
  static const yourText = 'نصّك';
  static const serverSays = 'السيرفر';
  static const noLongerShared = 'هذا السجل لم يعد مشتركاً معك';
  static const serverHas = 'السيرفر عنده';
  static const reasonHint = 'اكتب السبب هنا';
  static const notifications = 'الإشعارات';
  static const noNotifications = 'مفيش إشعارات';
  static const markAllRead = 'تعليم الكل كمقروء';
  static const unread = 'غير مقروء';
  static const markRead = 'تعليم كمقروء';
  static const queuedWrites = 'كتابتك اللي لسه ما اتبعتتش';
  static const queuedWriteTask = 'تعديل على المهمة';
  static const queuedWriteComment = 'تعليق';
  static const backToList = 'رجوع';

  // Attendance. The sentence about the office network is the whole reason the
  // offline story is honest, so it is written once and shown prominently.
  static const attendance = 'الحضور';
  static const punchNeedsOffice =
      'البصمة لازم تكون من شبكة المكتب، فمش ممكن تتسجل من غير اتصال. لو النت كان قاطع، ابعت طلب تصحيح تحت وحد من المسؤولين يراجعه.';
  static const punchIn = 'تسجيل حضور';
  static const punchOut = 'تسجيل انصراف';
  static const punchDone = 'تم تسجيل البصمة';
  static const correctionTitle = 'طلب تصحيح حضور';
  static const workDate = 'اليوم (سنة-شهر-يوم)';
  static const checkInAt = 'وقت الحضور';
  static const checkOutAt = 'وقت الانصراف';
  static const correctionReason = 'السبب';
  static const sendCorrection = 'ابعت طلب التصحيح';
  static const myCorrections = 'طلبات التصحيح';
  static const noCorrections = 'مفيش طلبات تصحيح';
  static const correctionPending = 'في الانتظار';
  static const correctionApproved = 'تمت الموافقة';
  static const correctionRejected = 'مرفوض';
  static const correctionCancelled = 'ملغي';
  static const leaveRequested = 'في الانتظار';
  static const leaveApproved = 'تمت الموافقة';
  static const leaveDeclined = 'مرفوض';
  static const leaveCancelled = 'ملغي';
  static const spanFrom = 'من';
  static const spanTo = 'إلى';

  // What the server refused, in our words. Each is keyed by the stable code
  // the API sends, so the app and the web can phrase the same refusal.
  static const errorNotFound = 'السجل ده مش موجود على السيرفر';
  static const errorForbidden = 'مالكش صلاحية تعمل التغيير ده';
  static const errorConflict = 'حد تاني عدّل نفس الحقل قبلك';
  static const errorValidation = 'البيانات ناقصة أو مش مظبوطة';
  static const errorRule = 'قاعدة الشغل رفضت التغيير ده';
  static const errorServer = 'حصل خطأ على السيرفر، جرّب تاني بعد شوية';
  static const errorDependency = 'فيه سجل مرتبط بالتغيير ده لسه ما اتعملش على السيرفر';
  static const errorUnsupported = 'نوع التغيير ده مش مدعوم في المزامنة';
  static const errorPayload = 'البيانات المرسلة ناقصة';

  // Field names that reach a person, in Arabic. A key that is not here is
  // shown as the server named it, never blank.
  static const fieldNames = <String, String>{
    'title': 'العنوان',
    'description': 'الوصف',
    'due_date': 'تاريخ التسليم',
    'status': 'الحالة',
    'performer_user_id': 'المسؤول',
    'project_id': 'المشروع',
    'stage_id': 'المرحلة',
    'workflow_stage_instance_id': 'المرحلة',
    'start_date': 'تاريخ البداية',
    'end_date': 'تاريخ النهاية',
    'reason': 'السبب',
  };

  static const entityNames = <String, String>{
    'task': 'المهمة',
    'task_comment': 'التعليق',
    'hr_leave_request': 'طلب الإجازة',
    'notification': 'الإشعار',
    'employee': 'الموظف',
    'project': 'المشروع',
    'client': 'العميل',
    'service': 'الخدمة',
    'stage': 'المرحلة',
    'workflow': 'سير العمل',
  };

  // leave
  static const requestLeaveTitle = 'طلب إجازة';
  static const from = 'من (سنة-شهر-يوم)';
  static const to = 'إلى (سنة-شهر-يوم)';
  static const reason = 'السبب';
  static const send = 'إرسال';
  static const sent = 'أُرسل';

  // errors
  static const wrongCredentials = 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  static const wrongPin = 'هذا الرقم السري لا يفتح هذا الجهاز.';
  static const sessionExpired = 'انتهت الجلسة. سجّل الدخول من جديد؛ لم يُفقد أي شيء في الانتظار.';
}

/// Status values come from the server in English; the screen shows the same
/// Arabic the web uses for them and keeps the raw value for the payload.
const _statusAr = {
  'Task': 'مهمة جديدة',
  'Task Under Review': 'تحت المراجعة',
  'Modification Required': 'مطلوب تعديل',
  'Rejected': 'مرفوضة',
  'In Progress': 'قيد التنفيذ',
  'Delayed': 'متأخرة',
  'On Hold': 'معلّقة',
  'Ready for Publishing Station': 'جاهزة للنشر',
  'At Publishing Station': 'في النشر',
  'Closed & Published': 'منشورة ومغلقة',
  'Pending Approval': 'بانتظار الموافقة',
  'Pending Reopen Approval': 'بانتظار إعادة الفتح',
  'Pending Review': 'بانتظار المراجعة',
  'Approved': 'معتمدة',
  'Published': 'منشورة',
  'Assigned': 'مسندة',
  'Not Started': 'لم تبدأ',
};

/// A conflict note stored by the engine, said in Arabic. Anything the engine
/// did not structure is shown as it came.
/// A refusal, said in Arabic from its stable code. Anything unmapped falls
/// back to the server's own sentence, so nothing ever renders blank.
String arFieldName(String key) => Ar.fieldNames[key] ?? key;

/// What an notification is about, in Arabic, from the server's stable trigger
/// type. An unmapped trigger shows the server's own word, never a blank.
const _triggers = <String, String>{
  'task_assigned': 'كلّفوك بمهمة',
  'stage_assigned': 'مرحلة جديدة عليك',
  'stage_assigned_directly': 'تم تكليفك مباشرة',
  'task_approval_modification_required': 'مطلوب تعديل على المهمة',
  'stage_ready_for_review': 'مرحلة جاهزة للمراجعة',
  'reopen_request_created': 'طلب إعادة فتح مهمة',
  'leave_requested': 'طلب إجازة جديد',
  'leave_decided': 'قرار على طلب إجازة',
  'overtime_requested': 'طلب وقت إضافي',
  'overtime_answered': 'رد على طلب الوقت الإضافي',
  'attendance_overtime_request': 'طلب وقت إضافي من الحضور',
  'payslip_ready': 'كشف المرتب جاهز',
  'payslip_corrected': 'تصحيح كشف المرتب',
  'penalty_recorded': 'جزاء مسجّل',
  'penalty_cap_reached': 'وصلت لحد الجزاءات',
  'late_permission_requested': 'طلب إذن تأخير',
  'late_permission_decided': 'قرار على إذن التأخير',
  'late_permission_granted': 'تم منح إذن التأخير',
  'early_leave_requested': 'طلب انصراف مبكر',
  'early_leave_decided': 'قرار على طلب الانصراف المبكر',
  'escalation_created': 'تصعيد جديد',
  'escalation_action_chosen': 'قرار على تصعيد',
  'escalation_reassigned': 'تصعيد محوَّل إليك',
  'quality_review': 'مراجعة جودة',
  'shoot_booking_confirmed': 'تأكيد حجز تصوير',
  'shoot_booking_cancelled': 'إلغاء حجز تصوير',
  'shoot_booking_conflict': 'تعارض في حجز تصوير',
  'backup_succeeded': 'النسخة الاحتياطية نجحت',
  'owner_trigger': 'تنبيه من المالك',
  'attendance_correction_requested': 'طلب تصحيح حضور',
  'attendance_correction_decided': 'قرار على طلب تصحيح حضور',
};

String arTrigger(String type) => _triggers[type] ?? type;

/// A leave request's state, in Arabic.
String arLeaveStatus(String? status) => switch (status) {
      'approved' => Ar.leaveApproved,
      'declined' => Ar.leaveDeclined,
      'cancelled' => Ar.leaveCancelled,
      _ => Ar.leaveRequested,
    };

/// A correction request's state, in Arabic.
String arCorrectionStatus(String? status) => switch (status) {
      'approved' => Ar.correctionApproved,
      'rejected' => Ar.correctionRejected,
      'cancelled' => Ar.correctionCancelled,
      _ => Ar.correctionPending,
    };

String arServerError({String? code, Map<String, dynamic> values = const {}, String fallback = ''}) {
  final entity = Ar.entityNames[values['entity_type'] as String?];
  switch (code) {
    case 'not_found':
      return entity == null ? Ar.errorNotFound : '${Ar.errorNotFound} (${entity.toLowerCase()})';
    case 'forbidden':
      return Ar.errorForbidden;
    case 'version_conflict':
      return Ar.errorConflict;
    case 'validation_failed':
      return Ar.errorValidation;
    case 'business_rule':
      return Ar.errorRule;
    case 'server_error':
      return Ar.errorServer;
    case 'dependency_unresolved':
      return Ar.errorDependency;
    case 'unsupported_entity_type':
      return Ar.errorUnsupported;
    case 'invalid_payload':
      return Ar.errorPayload;
    default:
      return fallback.isEmpty ? Ar.errorRule : fallback;
  }
}

String arSyncNote(String? note) {
  if (note == null || note.isEmpty) return '';
  if (!note.startsWith('{')) return note;
  try {
    final parsed = jsonDecode(note) as Map<String, dynamic>;
    // The engine writes `kind: refused` for a task row; an outbox row keeps
    // the server's error object as it came, which is identified by its code.
    if (parsed['kind'] == 'refused' || (parsed['code'] is String && parsed['kind'] == null)) {
      return arServerError(
        code: parsed['code'] as String?,
        values: ((parsed['values'] as Map?) ?? const {}).cast<String, dynamic>(),
        fallback: (parsed['message'] as String?) ?? '',
      );
    }
    final fields = (parsed['fields'] as Map?)?.cast<String, dynamic>() ?? const {};
    if (fields.isEmpty) return '${Ar.serverSays}: ${parsed['message'] ?? ''}';
    return '${Ar.serverHas} ${fields.entries.map((e) => '${arFieldName(e.key)} = ${e.value}').join(' · ')}';
  } on FormatException {
    return note;
  }
}

String arStatus(String? value) => value == null ? '' : (_statusAr[value] ?? value);

/// Dates the way the web shows them: day first, Latin digits, Arabic month
/// names. 2026-12-17 becomes 17 ديسمبر 2026.
String arDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  const months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String arTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
