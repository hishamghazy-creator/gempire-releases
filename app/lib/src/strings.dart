/// One Arabic string table for the whole shell.
///
/// The web was translated to Arabic in full, and a desktop program whose own
/// chrome speaks English is rejected on sight whatever the engine does. The
/// wording here follows the same vocabulary the system already uses for these
/// concepts; where the web has an exact string for the same thing, this table
/// should take it verbatim rather than invent a second phrasing.
library;

import 'dart:convert';

import 'settings/display_prefs.dart';
import 'startup_diagnostics.dart';

class Ar {
  // shell
  static const appName = 'جي إمباير';
  static const workStation = 'ورك ستيشن';
  static const signIn = 'تسجيل الدخول';
  // One action, one string: the gate and the work station menu both use this.
  static const signOut = 'اخرج من الحساب على الجهاز ده';
  static const server = 'عنوان السيرفر';
  static const email = 'البريد الإلكتروني';
  static const password = 'كلمة المرور';
  static const pin = 'الرقم السري';
  static const pinRepeat = 'تأكيد الرقم السري';
  static const open = 'فتح';
  static const setPinOpen = 'تعيين الرقم السري وفتح';
  static const close = 'إغلاق';
  static const edit = 'تعديل';
  /// The shortest PIN this build accepts. One place: the rule, the sentence
  /// and the test all read it, so raising it to six changes nothing else.
  /// The floor, not a rule about what a PIN should be: four characters and
  /// anything he types is accepted, because the choice of PIN is his. The
  /// limiter, not the length, is what makes guessing slow.
  static const minPinDigits = 4;
  static const pinTooShort = 'الرقم السري قصير. لازم يكون $minPinDigits خانات على الأقل.';
  static const pinMismatch = 'الرقمين مش زي بعض. اكتبه تاني.';
  static const signedInChoosePin = 'تم تسجيل الدخول. اختار الرقم السري بتاع الجهاز ده.';

  // A file this build cannot open at all. It is a gate, never a loss: the
  // sentence about the data being untouched comes first and is never softened.
  static const fileBlockedTitle = 'النسخة دي مش قادرة تفتح بياناتك';
  static const startupStorageBody = 'البرنامج مش قادر يقرأ بيانات تسجيل الدخول المحفوظة على الجهاز ده.';
  static const startupStorageAdvice = 'جرّب تاني. لو المشكلة استمرت، كلّم المسؤول وقوله رمز $startupStorageReadCode.';
  static const startupStorageRetry = 'جرّب تاني';
  static const fileNothingChanged = 'بياناتك زي ما هي، ما اتغيّرش فيها حاجة.';
  static const fileNewerBody =
      'الجهاز ده اتفتح عليه نسخة أحدث من البرنامج، وغيّرت شكل البيانات المحفوظة هنا بطريقة النسخة دي ما تعرفهاش.';
  static const fileMismatchBody =
      'البيانات المحفوظة على الجهاز ده اتغيّرت من نسخة تانية من البرنامج، والنسخة دي ما تعرفش تقراها.';
  static const fileVersionsLabel = 'شكل الملف على الجهاز';
  static const fileBuildLabel = 'أقصى شكل تفهمه النسخة دي';
  static const fileTableLabel = 'الجدول';
  static const fileMissingLabel = 'اللي ناقص فيه';
  static const fileAdvice = 'ثبّت النسخة اللي كنت بتشتغل بيها على الجهاز ده، وهتفتح بياناتك زي ما هي.';
  // The third cause: the PIN was accepted, and this file is not the one it
  // opens. It cannot be told apart from another account's file or a damaged
  // one, so the sentence never claims to know which - it says both and moves on.
  static const fileKeyBody =
      'الرقم السري اتقبل، بس الملف اللي على الجهاز ده مش هو اللي بيفتحه. يمكن يكون ملف حساب تاني على نفس الجهاز، '
      'ويمكن يكون الملف نفسه فيه مشكلة.';
  // The way out depends on which of the two it is, and the app cannot tell:
  // if the file belongs to someone else on this PC, signing in as them is the
  // whole fix, and starting fresh throws their queue away for nothing.
  static const fileKeyAdvice =
      'بياناتك اللي على السيرفر زي ما هي. لو الملف ده بتاع حساب تاني على الجهاز، سجّل دخول بالحساب ده. '
      'ولو مش عارف، ابدأ من جديد على الجهاز ده وهينزّل شغلك من السيرفر من الأول.';
  // The fourth cause: this PC still carries the PIN record an earlier build
  // wrote. The data is untouched and this build cannot open it, so the only
  // honest choices are a fresh start or the administrator.
  static const fileLegacyBody =
      'الجهاز ده فيه بيانات محفوظة من نسخة أقدم من البرنامج، والنسخة دي مش قادرة تفتحها. '
      'البيانات نفسها لسه موجودة في مكانها.';
  static const fileLegacyAdvice =
      'لو مش محتاج حاجة من الملف القديم، ابدأ من جديد على الجهاز ده وهتختار رقم سري جديد. أو كلّم المسؤول الأول.';
  static const updateProgram = 'حدّث البرنامج';
  static const tellAdmin = 'كلّم المسؤول';
  static const installAnyway = 'ثبّت النسخة دي برضه';
  static const fileUpdateHint = 'افتح برنامج التحديث وثبّت نفس النسخة اللي كنت بتشتغل بيها على الجهاز ده.';
  static const fileAdminHint = 'ابعت للمسؤول الأرقام اللي فوق، وقوله إن البرنامج رافض يفتح البيانات بسببها.';
  // The last way out of a file this build can never open. The warning is the
  // point: the queue goes with the file, and that cannot be undone.
  static const startFresh = 'ابدأ من جديد على الجهاز ده';
  static const startFreshTitle = 'تبدأ من جديد على الجهاز ده؟';
  static const startFreshBody =
      'هنمسح النسخة المحلية اللي على الجهاز ده، والبرنامج هينزّل شغلك من السيرفر من الأول. '
      'أي كتابة لسه في الانتظار هتضيع مع المسح، ومش هينفع نرجّعها. '
      'وهتختار رقم سري جديد للجهاز ده بعد كده.';
  static const startFreshConfirm = 'امسح وابدأ من جديد';

  // The update the app finds for itself. It never installs without a press,
  // and it never installs a file that does not match the manifest.
  static const updatesTitle = 'تحديثات البرنامج';
  static const updateNoOffer = 'مفيش تحديث متاح دلوقتي.';
  static const updateCheckNow = 'تحقّق من التحديثات';
  static const updateChecking = 'بنتحقّق من التحديثات…';
  static const updateOfferedVersion = 'النسخة المتاحة: {version}';
  static const updateDetails = 'تفاصيل التحديث';
  static const updateRolledBack = 'الجهاز رجع للنسخة السابقة بعد محاولة تثبيت النسخة دي. تقدر تجرّب تثبّتها تاني بنفسك.';
  static const updateCancelDownload = 'إلغاء التنزيل';
  static const updateRetry = 'حاول تاني';
  static const updateClose = 'إغلاق';
  static const installOfferedVersion = 'ثبّت النسخة المتاحة';
  static const fileOfferedUpdateAdvice = 'تقدر تجرّب النسخة المتاحة، أو تكلّم المسؤول لو الملف لسه مش بيفتح.';
  static const updateReadyTitle = 'نسخة جديدة جاهزة';
  static const updateReadyBody = 'النسخة {version} نزلت على قناة التحديث. تقدر تثبتها دلوقتي، أو تكمّل شغلك وتثبتها بعدين.';
  static const updateInstallNow = 'ثبّتها دلوقتي';
  static const updateLater = 'بعدين';
  static const updateDownloading = 'بننزّل النسخة الجديدة…';
  static const updateMustTitle = 'لازم تحدّث البرنامج';
  static const updateMustBody = 'النسخة اللي على الجهاز دي مبقاش مسموح تشتغل. حدّثها عشان شغلك يفضل يوصل للسيرفر.';
  static const updateInstalling = 'البرنامج هيتقفل ويفتح تاني عشان يثبّت النسخة الجديدة.';
  static const updateFailed = 'مش قدرنا ننزّل النسخة الجديدة. جرّب تاني بعد شوية، وشغلك زي ما هو.';
  static const updateHandoffFailed = 'النسخة نزلت، بس ما قدرناش نبدأ التثبيت. جرّب تاني، وشغلك زي ما هو.';
  static const updateHashMismatch = 'الملف اللي نزل مش مطابق للنسخة المعلنة، فاتمسح وماتثبتش حاجة.';
  static const updateVerifying = 'بنتأكد من الملف…';
  /// Start fresh could not delete the file. Ordinary causes: another copy of
  /// the program is open, or a backup or antivirus tool is reading it.
  static const startFreshFileBusy =
      'مش قادرين نمسح الملف، لأنه مفتوح في حاجة تانية. اقفل أي نسخة تانية من البرنامج على الجهاز ده '
      '(وأي برنامج بيفحص الملفات) وجرّب تاني. مفيش حاجة اتغيرت.';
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
  static const requestLeave = 'إجازة';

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
  // The upload itself is not wired in this build, so the control says so
  // instead of offering a button that does nothing when it is pressed.
  static const attachNotReady = 'رفع الملفات لسه مش متاح في النسخة دي.';
  static const commentRefusedFallback = 'السيرفر رفض التعليق ده.';
  // Two plain sentences, both true: what needs the line, and what does not.
  static const attachOffline =
      'إرفاق الملفات محتاج اتصال. تعليقك والبطاقة محفوظين هنا، وهيتبعتوا لوحدهم لما الخط يرجع.';
  static const lastSynced = 'آخر مزامنة';
  static const signOutWithQueueTitle = 'لسه فيه كتابة ما اتبعتتش';
  static const accountMenu = 'الحساب';
  static const signOutTitle = 'تخرج من الحساب على الجهاز ده؟';
  static const signOutNoQueue = 'شغلك اللي على السيرفر زي ما هو، وهتلاقيه تاني لما تدخل. '
      'الكتابة اللي لسه ما اتبعتتش بتفضل على الجهاز وتروح لوحدها أول ما تدخل تاني.';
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
  static const notifications = 'إشعارات التواصل';
  static const noNotifications = 'مفيش إشعارات';
  static const markAllRead = 'تعليم الكل كمقروء';
  static const unread = 'غير مقروء';
  static const markRead = 'تعليم كمقروء';
  // True for every row under it: still waiting, conflicted, or refused. A
  // refused write was sent and turned down, so "not sent yet" would be a lie.
  static const queuedWrites = 'كتابتك اللي لسه ما اتحفظتش على السيرفر';

  // The three things that can have happened to a person's words. Each one is
  // said on its own, and none of them is allowed to look like another.
  // 1. This machine could not keep them.
  static const unsavedTitle = 'الجهاز ده ما قدرش يحفظ كتابتك';
  static const unsavedBody = 'الكتابة دي مش محفوظة على الجهاز، وهتضيع لو قفلت البرنامج.';
  static const unsavedDiskFull = 'الجهاز ما فيهوش مساحة فاضية.';
  static const unsavedStorage = 'الجهاز ما قدرش يكتب ملفه.';
  static const notSavedHere = 'مش محفوظ على الجهاز';
  static const tryAgain = 'جرّب تاني';
  static const copyOut = 'انسخ الكتابة';
  static const copiedOut = 'اتنسخت. الصقها في أي مكان تحبه.';
  // A card that cannot be cleared keeps showing a write that will never go
  // anywhere. Dismissing it is behind a confirm, because it cannot be undone.
  static const dismissUnsaved = 'مسحت النسخة دي';
  static const dismissUnsavedTitle = 'تمسح الكتابة دي؟';
  static const dismissUnsavedBody = 'هتتشال من الشاشة ومش هتتبعت للسيرفر. لو لسه محتاجها، انسخها الأول.';
  static const dismissUnsavedConfirm = 'امسحها';
  static const stillCannotSave = 'لسه مش قادر يحفظ على الجهاز. فضّي مساحة وجرّب تاني.';
  // 2. The server refused them.
  static const refusedTitle = 'السيرفر رفض كتابتك';
  static const takeServerValue = 'خُد اللي عند السيرفر';
  static const tookServerValue = 'اتشالت كتابتك، والبطاقة بقت على نسخة السيرفر.';
  static const retrySent = 'اتبعتت تاني، ومستنية الخط.';
  static const retryNothing = 'مفيش حاجة تتبعت تاني.';
  static const retryNotOffered = 'المهمة دي مش معاك دلوقتي، فمفيش حاجة تتبعت تاني.';
  static const refusedNoReason = 'السيرفر رفض التغيير ده.';
  // 3. Saved here, waiting for a line.
  static const waitingTitle = 'محفوظ هنا · في الانتظار';
  static const waitingBody = 'هيتبعت لوحده أول ما الخط يرجع.';
  static const queuedWriteTask = 'تعديل على المهمة';
  static const queuedWriteComment = 'تعليق';
  static const backToList = 'رجوع';

  // Attendance. The sentence about the office network is the whole reason the
  // offline story is honest, so it is written once and shown prominently.
  static const attendance = 'بصمة الحضور';
  static const punchNeedsOffice =
      'البصمة غير مطابقة لشبكة الشركة. اتصل بواي فاي الشركة وسجّل تاني.';
  static const punchIn = 'تسجيل حضور';
  static const punchOut = 'تسجيل انصراف';
  static const punchDone = 'اتسجل حضورك. / اتسجل انصرافك.';
  static const correctionTitle = 'طلب تصحيح حضور';
  static const workDate = 'اليوم (سنة-شهر-يوم)';
  static const checkInAt = 'الوصول';
  static const checkOutAt = 'الانصراف';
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
  static const leaveCancelled = 'ملغية';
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

  // What the app itself says when something fails before the server answers.
  static const errorGeneric = 'حصل خطأ. جرّب تاني.';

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
  // Not the rail's word for the leave page, deliberately. The rail's row is
  // الإجازات - a page that lists leave - and this is a dialog that asks for one,
  // opened from the board, with no page behind it. A dialog titled with the
  // list's plural would name a page the person never sees.
  static const requestLeaveTitle = 'طلب إجازة';

  // The leave page. His words, read off the live page at full resolution: do
  // not paraphrase a single one of them.
  static const leavePage = 'إجازة';
  static const leaveBalanceLabel = 'المتبقي من الإجازة السنة دي';
  static const leaveEarnedLabel = 'أيام الإجازة المكتسبة';
  static const leaveTrialChip = 'تحت الاختبار لحد';
  static const leaveTrialRule = 'في فترة التجربة: يوم إجازة واحد في الشهر. لو أكتر لازم تكتب سبب قوي.';
  static const leaveEarnedRule = 'أيام إجازة اتدّت مقابل الشغل يوم الجمعة أو في إجازة رسمية.';
  static const leaveAsk = 'اطلب إجازة';
  static const sendLeaveRequest = 'ابعت الطلب';
  static const leaveMyRequests = 'طلباتي';
  static const leaveNone = 'مفيش طلبات إجازة';
  static const refresh = 'تحديث';

  /// When the number on the page came from. Not آخر مزامنة: sync and this read
  /// are two different facts, and a marker that claims the balance is fresher
  /// than it is would be believed.
  static const leaveAsOf = 'آخر تحديث';

  /// The read failed and there is nothing saved from before.
  static const leaveBalanceNeverRead = 'مش قادرين نقرأ رصيد الإجازات دلوقتي.';

  /// The read failed and the card is showing what was saved last time.
  static const leaveBalanceSaved = 'مش قادرين نقرأ رصيد الإجازات دلوقتي. الرقم اللي فوق محفوظ من آخر قراءة.';

  /// One of the two reads landed and the other did not: say so rather than show
  /// a zero that looks like a real answer.
  static const leaveEarnedUnknown = 'مش قادرين نقرأ أيام الإجازة المكتسبة دلوقتي.';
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

/// The board card's own words, taken from the web's table verbatim.
///
/// Every Arabic sentence here was read out of the shipped web build at
/// 1.3.148 (the wide card and the expanded card, captured signed-in on
/// 2026-12-19), not written fresh: the desktop must say what the browser
/// says, and a paraphrase is a second vocabulary for one screen.
abstract final class BoardAr {
  // the card body
  static const content = 'المحتوى (الكابشن)';
  static const noTextYet = 'لسه مفيش نص';
  static const plannedLine = 'ميعاد النشر المخطط';
  static const noPlannedDate = 'بلا تاريخ مخطط';
  static const stagePreview = 'معاينة المرحلة';
  static const attachFile = 'أرفق ملف';
  static const addLinkHint = 'ضيف رابط';
  static const add = 'إضافة';
  static const attachments = 'المرفقات';
  static const writeWide = 'اكتب في الكارت العريض';
  static String charCount(int n) => '$n حرفًا';

  // the card's actions
  static const save = 'حفظ';
  static const postFinished = 'البوست خلص';
  static const stageFinished = 'المرحلة خلصت';
  static const sendToReview = 'ابعت للمراجعة';
  static const returnToWork = 'رجّع للتنفيذ';
  static const delete = 'حذف';
  static const assign = 'إسناد';
  static const move = 'نقل';
  static const deleteConfirm = 'متأكد؟ الكارت هيتشال خالص';
  static const yes = 'نعم';
  static const no = 'لا';

  // the wide card
  static const taskTitle = 'عنوان المهمة';
  static const captionHint = 'اكتب الكابشن كما يجب أن يُنشر';
  static const emoji = '😊 إيموجي';
  static const dateField = 'تاريخ التخطيط/النشر';
  static const brief = 'البريف';
  static const asPublished = 'كما سيُنشر';
  static const previewFoot = 'هذا هو الشكل الذي ترسله محطة النشر.';
  static const links = 'اللينكات';
  static const addLink = '+ إضافة لينك';
  static const references = 'صور مرجعية';
  static const referencesNote = 'للناس اللي بتنفذ مش للنشر';
  static const addReference = '+ إضافة صورة مرجعية';
  static const skip = 'تخطي بدون حفظ';
  static const cancelledAt = 'اتلغى في';
  static const cancelledBy = 'معرّف اللي ألغى';
  static const skipped = 'المراحل اللي اتخطّت';
  static const dateHint = 'سنة-شهر-يوم';
  static const notAvailable = 'النسخة دي مش بتعمل الإجراء ده لسه.';
}

/// The same words in English, for the English shell.
abstract final class BoardEn {
  static const content = 'Content (caption)';
  static const noTextYet = 'Nothing written yet';
  static const plannedLine = 'Planned publish date';
  static const noPlannedDate = 'No planned date';
  static const stagePreview = 'Stage preview';
  static const attachFile = 'Attach a file';
  static const addLinkHint = 'Add a link';
  static const add = 'Add';
  static const attachments = 'Attachments';
  static const writeWide = 'Write in the wide card';
  static String charCount(int n) => n == 1 ? '1 character' : '$n characters';

  static const save = 'Save';
  static const postFinished = 'Post finished';
  static const stageFinished = 'Stage finished';
  static const sendToReview = 'Send to review';
  static const returnToWork = 'Return to work';
  static const delete = 'Delete';
  static const assign = 'Assign';
  static const move = 'Move';
  static const deleteConfirm = 'Sure? The card will be removed for good.';
  static const yes = 'Yes';
  static const no = 'No';

  static const taskTitle = 'Task title';
  static const captionHint = 'Write the caption as it should be published';
  static const emoji = '😊 Emoji';
  static const dateField = 'Planned/publication date';
  static const brief = 'Brief';
  static const asPublished = 'As it will be published';
  static const previewFoot = 'This is the shape the publishing station sends.';
  static const links = 'Links';
  static const addLink = '+ Add link';
  static const references = 'Reference images';
  static const referencesNote = 'For the people doing the work, not for publishing.';
  static const addReference = '+ Add a reference image';
  static const skip = 'Skip without saving';
  static const cancelledAt = 'Cancelled at';
  static const cancelledBy = 'Cancelled by ID';
  static const skipped = 'Skipped stages';
  static const dateHint = 'yyyy-mm-dd';
  static const notAvailable = 'This build does not do that yet.';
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

/// Why this PC could not keep a write, said in Arabic from the receipt's own
/// stable code. The engine's English sentence is only the fallback for a code
/// this build has never seen.
String arUnsavedReason({String? code, String? message}) {
  switch (code) {
    case 'disk_full':
      return Ar.unsavedDiskFull;
    case 'storage_failed':
      return Ar.unsavedStorage;
    default:
      return (message == null || message.isEmpty) ? Ar.unsavedStorage : message;
  }
}

/// A message the app itself produced, said in Arabic.
///
/// `AppState` carries a few fixed sentences of its own (a wrong password, a
/// PIN that does not open the PC, an expired session). They are English
/// inside the state object, so they are translated here at the edge rather
/// than shown as they come. A message with no Arabic in it that is not one of
/// these is a client failure the person cannot act on, so it becomes the one
/// plain sentence instead of English stack noise. Anything the server said is
/// left exactly as it came, which is the fallback the rest of the app uses.
const _appMessages = <String, String>{
  'Wrong email or password.': Ar.wrongCredentials,
  'That PIN does not open this PC.': Ar.wrongPin,
  'Your session expired. Sign in again; nothing queued was lost.': Ar.sessionExpired,
  'Signed in. Now choose a PIN for this PC.': Ar.signedInChoosePin,
};

final _hasArabic = RegExp(r'[\u0600-\u06FF]');

/// The same message in the language the app is drawing.
///
/// The app's own errors are English sentences already, so English shows them as
/// they are; anything that is not English is replaced by one plain sentence
/// rather than shown raw, because a raw exception is not a sentence.
String uiMessage(String? raw) {
  if (uiLanguage()) return arAppMessage(raw);
  final text = (raw ?? '').trim();
  if (text.isEmpty) return '';
  if (_hasArabic.hasMatch(text)) return En.errorGeneric;
  return text.replaceFirst(RegExp(r'^(Bad state|Exception): '), '');
}

String arAppMessage(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  final text = raw.trim();
  final mapped = _appMessages[text] ?? _appMessages[text.replaceFirst(RegExp(r'^(Bad state|Exception): '), '')];
  if (mapped != null) return mapped;
  return _hasArabic.hasMatch(text) ? text : Ar.errorGeneric;
}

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

/// The app's own words in English, for the screens that had Arabic only.
///
/// The PIN, the local encrypted file, the offline queue and the updater are
/// desktop-only ideas: the web has no sentence for almost any of them (three of
/// the gate's thirty-four exist there at all). So these are written here, in
/// the web's register, and the ones the web does have are its own wording -
/// "Sign in", "Back", "Open", "Email", "Password".
class En {
  static const workStation = 'Work Station';
  static const online = 'Online';
  static const offline = 'Offline';
  static const refresh = 'Refresh';
  static const punchIn = 'Punch in';
  static const punchOut = 'Punch out';
  static const updateRetry = 'Try again';
  static const installAnyway = 'Install this version anyway';
  static const neverSynced = 'Not synced yet';
  static const commentRefusedFallback = 'The server refused this comment.';
  static const refusedNoReason = 'The server refused this change.';
  static const retryNothing = 'Nothing to send again.';
  static const retrySent = 'Sent again, and waiting for the line.';
  static const queuedWriteComment = 'Comment';
  static const queuedWriteTask = 'Task edit';

  static const leaveBalanceNeverRead = 'We cannot read your leave balance right now.';
  static const leaveBalanceSaved = 'We cannot read your leave balance right now; this is the last one saved on this device.';
  static const leavePage = 'Leave';
  static const leaveBalanceLabel = 'Leave left this year';
  static const leaveAsOf = 'Last updated';
  static const leaveEarnedLabel = 'Earned days off';
  static const leaveTrialChip = 'Probation until';
  static const leaveTrialRule = 'In probation: 1 leave day per month. More days need a written approval.';
  static const sendLeaveRequest = 'Send request';
  static const leaveNone = 'No leave requests';
  static const leaveApproved = 'Approved';
  static const leaveCancelled = 'Cancelled';
  static const leaveRequested = 'Waiting';
  static const updateVerifying = 'Checking the file…';
  static const updateInstalling = 'The program closes and opens again to install it.';
  static const updateChecking = 'Checking for updates…';
  static const updateNoOffer = 'No update is available right now.';
  static const updateRolledBack = 'This device went back to the previous version after an install did not start.';
  static const updateMustBody = 'The version on this device is no longer the one that can open its data. Install the available version to open it again.';
  static const updateReadyTitle = 'A new version is ready';
  static const updateClose = 'Close';
  static const updateCancelDownload = 'Cancel the download';
  static const updateCheckNow = 'Check for updates';
  static const updateInstallNow = 'Install it now';
  static const send = 'Send';
  static const requestLeaveTitle = 'Request leave';
  static const from = 'From (year-month-day)';
  static const to = 'To (year-month-day)';
  static const reason = 'Reason';
  static const reasonHint = 'Write the reason here';
  static const spanFrom = 'From';
  static const spanTo = 'To';
  static const savedHereFirst = 'Saved on this device first. If the line drops, it goes on its own when the line is back.';
  static const save = 'Save';

  static const leaveDeclined = 'Declined';
  static const workDate = 'Date (year-month-day)';
  static const checkInAt = 'Arrival';
  static const checkOutAt = 'Departure';
  static const correctionReason = 'Reason';
  static const sendCorrection = 'Send the correction request';
  static const noCorrections = 'No correction requests';
  static const punchDone = 'Your arrival is recorded. / Your departure is recorded.';
  static const sent = 'Sent';
  static const unread = 'Unread';
  static const markAllRead = 'Mark all read';
  static const backToList = 'Back';
  static const markRead = 'Mark as read';
  static const updatesTitle = 'Program updates';
  static const updateDownloading = 'Downloading the new version…';
  static const updateDetails = 'Update details';
  static const updateLater = 'Later';

  static const attendance = 'Attendance punch';
  static const accountMenu = 'Account';
  static const today = 'Today';
  static const edit = 'Edit';
  static const task = 'Task';
  static const close = 'Close';
  static const comments = 'Comments';
  static const title = 'Title';
  static const status = 'Status';
  static const cancel = 'Cancel';
  static const attach = 'Attach files';
  static const overdue = 'Late';
  static const boardView = 'Board view';
  static const nothingAssigned = 'Nothing is assigned to you right now.';
  static const notSavedNoLongerYours = 'Not saved · no longer yours';
  static const noDate = 'No date';
  static const thisWeek = 'This week';
  static const later = 'Later';
  static const due = 'Due';
  static const notSavedHere = 'Not saved on this device';
  static const yourText = 'Your text';
  static const noLongerShared = 'This record is no longer shared with you';
  static const lastSynced = 'Last synced';
  static const editTitleStatus = 'Edit title and status';
  static const noComments = 'No comments yet.';
  static const writeComment = 'Write a comment';
  static const commentHint = 'Saved on this device first, and sent when the connection comes back.';
  static const saveComment = 'Save comment';
  static const files = 'Files';
  static const editCard = 'Edit card';
  static const attachNotReady = 'Attaching files is not in this build yet.';
  static const attachOffline = 'Attaching files needs a connection.';
  static const conflict = 'Not saved · conflict';
  static const refused = 'Not saved · refused';
  static const waiting = 'Saved here · waiting';
  static const unsavedTitle = 'This device could not save what you wrote';
  static const unsavedBody = 'This text is not saved on this device, and it is lost if you close the program.';
  static const tryAgain = 'Try again';
  static const copyOut = 'Copy the text';
  static const dismissUnsaved = 'Discard this copy';
  static const dismissUnsavedTitle = 'Discard this text?';
  static const dismissUnsavedBody = 'It leaves the screen and is never sent to the server. If you still need it, copy it first.';
  static const dismissUnsavedConfirm = 'Discard';
  static const copiedOut = 'Copied. Paste it wherever you like.';
  static const refusedTitle = 'The server refused your write';
  static const takeServerValue = 'Take the server\'s';
  static const retryNotOffered = 'This task is not with you right now, so there is nothing to send again.';
  static const tookServerValue = 'Your text was removed and the card now shows the server\'s copy.';
  static const waitingTitle = 'Saved here · waiting';
  static const waitingBody = 'It goes on its own as soon as the line is back.';


  static const errorGeneric = 'Something went wrong.';
  static const startupStorageBody = 'This device would not let the program read its own secure storage, so it cannot open your data.';
  static const startupStorageAdvice = 'Close the program and open it again. If it says this again, restart the PC; the program has changed nothing on disk.';
  static const startupStorageRetry = 'Try again';
  static const notifications = 'Communication notifications';

  static const appName = 'G-Empire';
  static const signIn = 'Sign in';
  static const signOut = 'Sign out of this account on this device';
  static const server = 'Server address';
  static const email = 'Email';
  static const password = 'Password';
  static const pin = 'PIN';
  static const pinRepeat = 'Confirm PIN';
  static const open = 'Open';
  static const setPinOpen = 'Set the PIN and open';
  static const pinMismatch = 'The two entries do not match. Type it again.';
  static const fileBlockedTitle = 'This build cannot open your data';
  static const fileNothingChanged = 'Your data is exactly as it was. Nothing was changed.';
  static const fileNewerBody = 'A newer version of the program was opened on this device, and it changed the shape of the data saved here in a way this version does not know.';
  static const fileMismatchBody = 'The data saved on this device was changed by another version of the program, and this version cannot read it.';
  static const fileVersionsLabel = 'File shape on this device';
  static const fileBuildLabel = 'Newest shape this build understands';
  static const fileTableLabel = 'Table';
  static const fileMissingLabel = 'What it is missing';
  static const fileAdvice = 'Install the version you were working with on this device, and your data opens as it is.';
  static const fileKeyBody = 'The PIN was accepted, but this is not the file it opens. It may be another account\'s file on this device, or the file itself may have a problem.';
  static const fileKeyAdvice = 'Your work on the server is untouched. If this file belongs to another account on this device, sign in as that account. If you are not sure, start fresh on this device and your work is downloaded from the server again.';
  static const fileLegacyBody = 'This device holds data saved by an earlier version of the program, and this version cannot open it. The data itself is still there.';
  static const fileLegacyAdvice = 'If you need nothing from the old file, start fresh on this device and choose a new PIN. Otherwise talk to your administrator first.';
  static const updateProgram = 'Update the program';
  static const tellAdmin = 'Tell your administrator';
  static const fileUpdateHint = 'Open the updater and install the same version you were working with on this device.';
  static const fileAdminHint = 'Send your administrator the numbers above, and say the program refuses to open the data because of them.';
  static const startFresh = 'Start fresh on this device';
  static const startFreshTitle = 'Start fresh on this device?';
  static const startFreshBody = 'This deletes the local copy on this device, and the program downloads your work from the server again. Anything still waiting to sync is lost with it and cannot be recovered. You choose a new PIN for this device afterwards.';
  static const startFreshConfirm = 'Delete and start fresh';
  static const updateOfferedVersion = 'Available version: {version}';
  static const installOfferedVersion = 'Install the available version';
  static const fileOfferedUpdateAdvice = 'You can try the available version, or tell your administrator if the file still will not open.';
  static const pinChooseHint = 'Choose a PIN for this device. It is what encrypts your saved copy of the work here.';
  static const pinEnterHint = 'Enter the PIN to open your local copy.';
  static const signInHint = 'Sign in once on this device. After that it opens with the PIN, online or offline.';
  static const stay = 'Back';
  static const lastSync = 'Last sync';
  static const queued = 'waiting to sync';
  static const sessionExpired = 'Your session expired. Sign in again; nothing queued was lost.';
  static const signOutAnyway = 'Sign out anyway';
  static const signOutNoQueue = 'Your work on the server stays as it is, and it is here again when you sign in on this device.';
  static const signOutTitle = 'Sign out of this account on this device?';
  static const signOutWithQueue = 'You have work saved on this device that has not reached the server. If you sign out it stays here and goes on its own the next time you sign in on this device.';
  static const syncNow = 'Sync now';

  static String pinTooShort(int min) => 'That PIN is short. It needs at least $min digits.';

  /// The language the app's own words are drawn in.
  static String tr(String ar, String en) => uiLanguage() ? ar : en;
}
