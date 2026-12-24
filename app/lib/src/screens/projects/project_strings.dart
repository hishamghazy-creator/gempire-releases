/// The words the two project screens use.
///
/// Every Arabic string here is copied from the web's own rendered pages
/// (`/projects` and `/projects/{id}` on gempire-web.pages.dev, read 19 Dec
/// 2026), with the web's English wording quoted above it, so the same record
/// says the same thing on both sides. Where the web has no sentence of its own
/// (an empty state the desktop has to draw, a write that failed) the string is
/// marked as an addition: it is written in the same register as its neighbours
/// and reported as new.
library;

import '../../i18n/loc.dart';
typedef Word = ({String ar, String en});

abstract final class Pj {
  // ── The list: heading ──────────────────────────────────────────────────────
  // "مركز القيادة" / "COMMAND CENTER" (the web uppercases it in CSS).
  static const commandCenter = (ar: 'مركز القيادة', en: 'Command center');
  // "مشاريعي" / "My Projects"
  static const myProjects = (ar: 'مشاريعي', en: 'My projects');
  // "حالة مباشرة عبر كل مشروع تديره — سير العمل، والمهام، واتفاقية مستوى
  // الخدمة، وما يحتاج إليك تاليًا."
  // "Live status across every project you manage -- workflow, tasks, SLA, and
  // what needs you next."
  static const projectsSubtitle = (
    ar:
        'حالة مباشرة عبر كل مشروع تديره — سير العمل، والمهام، واتفاقية مستوى '
        'الخدمة، وما يحتاج إليك تاليًا.',
    en:
        'Live status across every project you manage -- workflow, tasks, SLA, '
        'and what needs you next.',
  );
  // "تحديث" / "Refresh"
  static const refresh = (ar: 'تحديث', en: 'Refresh');
  // "جارٍ التحديث..." - the desktop's own in-flight word, as on the other pages.
  static const refreshing = (ar: 'جارٍ التحديث...', en: 'Refreshing...');
  // "+ إضافة مشروع" / "+ Add Project"
  static const addProject = (ar: '+ إضافة مشروع', en: '+ Add project');
  // "العميل" / "Client"
  static const client = (ar: 'العميل', en: 'Client');
  // "كل العملاء" / "All clients"
  static const allClients = (ar: 'كل العملاء', en: 'All clients');
  // "البحث بالمشروع أو العميل..." / "Search by project or client..."
  static const searchHint = (
    ar: 'البحث بالمشروع أو العميل...',
    en: 'Search by project or client...',
  );
  // "عرض 12 من 12 مشروعًا ضمن نطاقك." / "Showing 12 of 12 projects in your scope."
  static String showingCount(int shown, int total, bool arabic) => arabic
      ? 'عرض $shown من $total مشروعًا ضمن نطاقك.'
      : 'Showing $shown of $total projects in your scope.';

  // ── The list: the create panel ────────────────────────────────────────────
  // The web's inline form behind "+ إضافة مشروع", field for field: the words
  // and the placeholders are read off the live page.
  // "مشروع جديد" / "New project"
  static const newProjectEyebrow = (ar: 'مشروع جديد', en: 'New project');
  // "إضافة مشروع" / "Add project"
  static const addProjectTitle = (ar: 'إضافة مشروع', en: 'Add project');
  // "إغلاق" / "Close" - the heading's button while the form is open.
  static const closeForm = (ar: 'إغلاق', en: 'Close');
  // "اسم المشروع" / "Project name"
  static const projectName = (ar: 'اسم المشروع', en: 'Project name');
  // "مثال: تجديد الهوية للربع الثالث"
  static const projectNameHint = (
    ar: 'مثال: تجديد الهوية للربع الثالث',
    en: 'For example: identity refresh for the third quarter',
  );
  // "اختر عميلًا" / "Choose a client"
  static const chooseClient = (ar: 'اختر عميلًا', en: 'Choose a client');
  // "الخدمة" / "Service"
  static const service = (ar: 'الخدمة', en: 'Service');
  // "اختر عميلًا أولًا" / "Choose a client first"
  static const chooseClientFirst = (
    ar: 'اختر عميلًا أولًا',
    en: 'Choose a client first',
  );
  // "المعلومات الأساسية" / "Basic information"
  static const basicInfo = (ar: 'المعلومات الأساسية', en: 'Basic information');
  // "ما يغطيه هذا المشروع" / "What this project covers"
  static const basicInfoHint = (
    ar: 'ما يغطيه هذا المشروع',
    en: 'What this project covers',
  );
  // "النشاط التجاري" / "Business activity"
  static const businessActivity = (
    ar: 'النشاط التجاري',
    en: 'Business activity',
  );
  // "مثال: تجزئة، مطاعم وأغذية، عقارات"
  static const businessActivityHint = (
    ar: 'مثال: تجزئة، مطاعم وأغذية، عقارات',
    en: 'For example: retail, restaurants and food, real estate',
  );
  // "الفرع الرئيسي / عنوان الإدارة" / "Main branch / management address"
  static const mainBranch = (
    ar: 'الفرع الرئيسي / عنوان الإدارة',
    en: 'Main branch / management address',
  );
  // "الشارع، المدينة، الدولة" / "Street, city, country"
  static const addressHint = (
    ar: 'الشارع، المدينة، الدولة',
    en: 'Street, city, country',
  );
  // "فروع / مواقع إضافية (اختياري)"
  static const extraBranches = (
    ar: 'فروع / مواقع إضافية (اختياري)',
    en: 'Extra branches / locations (optional)',
  );
  // "+ إضافة فرع آخر" / "+ Add another branch"
  static const addAnotherBranch = (
    ar: '+ إضافة فرع آخر',
    en: '+ Add another branch',
  );
  // ADDITION: the desktop says what happened after a create.
  static const created = (ar: 'المشروع اتعمل.', en: 'The project was created.');

  // ── The list: table ───────────────────────────────────────────────────────
  // "المشروع" / "PROJECT"
  static const colProject = (ar: 'المشروع', en: 'Project');
  // "العميل" / "CLIENT"
  static const colClient = (ar: 'العميل', en: 'Client');
  // "فتح المهام" / "OPEN TASKS"
  static const colOpenTasks = (ar: 'فتح المهام', en: 'Open tasks');
  // "الاستحقاق التالي" / "NEXT DUE"
  static const colNextDue = (ar: 'الاستحقاق التالي', en: 'Next due');
  // "المسؤول" / "RESPONSIBLE"
  static const colResponsible = (ar: 'المسؤول', en: 'Responsible');
  // "الإجراءات" / "ACTIONS"
  static const colActions = (ar: 'الإجراءات', en: 'Actions');
  // "تعديل" / "Edit"
  static const edit = (ar: 'تعديل', en: 'Edit');
  // "أرشفة" / "Archive"
  static const archive = (ar: 'أرشفة', en: 'Archive');
  // "حذف هذا المشروع نهائيًا" / "Permanently delete this project"
  static const deleteProject = (
    ar: 'حذف هذا المشروع نهائيًا',
    en: 'Permanently delete this project',
  );
  // "غير مُسند" / "Unassigned"
  static const unassigned = (ar: 'غير مُسند', en: 'Unassigned');

  // ── The action centre card (both pages) ───────────────────────────────────
  // "مركز الإجراءات" / "ACTION CENTER"
  static const actionCenter = (ar: 'مركز الإجراءات', en: 'Action center');
  // "ما يحتاج إليك تاليًا" / "What needs you next"
  static const whatNeedsYou = (ar: 'ما يحتاج إليك تاليًا', en: 'What needs you next');
  // The web's own sentence, English inside the Arabic page too:
  // Continue: "كونتنت -- TEST"
  static String continueTask(String title, bool arabic) => arabic
      ? 'Continue: "$title"'
      : 'Continue: "$title"';

  // ── The project page: header ──────────────────────────────────────────────
  // "العودة إلى مشاريعي" / "Back to My Projects"
  static const backToProjects = (
    ar: 'العودة إلى مشاريعي',
    en: 'Back to My Projects',
  );
  // "SLA" / "SLA" and "Not tracked" / "Not tracked"
  static const sla = (ar: 'SLA', en: 'SLA');
  static const notTracked = (ar: 'Not tracked', en: 'Not tracked');
  // "الاستحقاق التالي" / "NEXT DUE"
  static const nextDue = (ar: 'الاستحقاق التالي', en: 'Next due');
  // "جارٍ تحميل المشروع..." - the desktop's own in-flight word (addition).
  static const loadingProject = (
    ar: 'جارٍ تحميل المشروع...',
    en: 'Loading project...',
  );

  // ── Months ────────────────────────────────────────────────────────────────
  // "الشهور" / "MONTHS"
  static const months = (ar: 'الشهور', en: 'Months');
  // "شهور المشروع" / "Months of this project"
  static const projectMonths = (ar: 'شهور المشروع', en: 'Months of this project');
  // "+ إضافة شهر" / "+ Add month"
  static const addMonth = (ar: '+ إضافة شهر', en: '+ Add month');
  // "2 بوست · مسودة" / "2 posts · Draft"
  static String monthMeta(int posts, String status, bool arabic) => arabic
      ? '$posts بوست · $status'
      : '$posts ${posts == 1 ? 'post' : 'posts'} · $status';
  // Plan status words. The web prints the plan's own status through its
  // Arabic table; draft is the one this data carries.
  static String planStatus(String status, bool arabic) =>
      switch (status.toLowerCase()) {
        'draft' => webAr('Draft', arabic: arabic),
        'approved' => webAr('Approved', arabic: arabic),
        'archived' => webAr('Archived', arabic: arabic),
        _ => status,
      };
  // The month's own name. The web writes the month in English even inside the
  // Arabic page ("December 2026"), so this is the same list in both.
  static const monthNames = <String>[
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static String monthLabel(int year, int month) =>
      '${month >= 1 && month <= 12 ? monthNames[month - 1] : month} $year';

  // ── Attachments ───────────────────────────────────────────────────────────
  // "الملفات والمحتوى" / "FILES & CONTENT"
  static const filesAndContent = (
    ar: 'الملفات والمحتوى',
    en: 'Files & content',
  );
  // "المرفقات" / "Attachments"
  static const attachments = (ar: 'المرفقات', en: 'Attachments');
  // "1 files" / "1 FILES" - the web's own badge wording, plural and all.
  static String filesBadge(int count, bool arabic) => arabic
      ? '$count files'
      : '$count ${count == 1 ? 'file' : 'files'}';
  // "ملف" / "FILE" - the kind word on a file card.
  static const fileKind = (ar: 'ملف', en: 'File');
  // "لم يتم رفع أي ملفات إلى مهام هذا المشروع بعد." - the web's own sentence
  // for the empty attachments card, from ProjectDetails.razor. The English is
  // the same sentence's own wording, which the razor hardcodes in English.
  static const noAttachments = (
    ar: 'لم يتم رفع أي ملفات إلى مهام هذا المشروع بعد.',
    en: 'No files have been uploaded to this project\'s tasks yet.',
  );

  // ── Timeline ──────────────────────────────────────────────────────────────
  // "المساءلة" / "ACCOUNTABILITY"
  static const accountability = (ar: 'المساءلة', en: 'Accountability');
  // "الجدول الزمني" / "Timeline"
  static const timeline = (ar: 'الجدول الزمني', en: 'Timeline');
  // "40 events" / "40 EVENTS"
  static String eventsBadge(int count, bool arabic) => arabic
      ? '$count events'
      : '$count ${count == 1 ? 'event' : 'events'}';
  // "لا يوجد نشاط مسجل بعد." - the web's own sentence for an empty timeline,
  // read off /projects/27 on the live site. The English is that sentence's own
  // wording.
  static const noEvents = (
    ar: 'لا يوجد نشاط مسجل بعد.',
    en: 'No activity recorded yet.',
  );

  // ── Next action ───────────────────────────────────────────────────────────
  // "الإجراء التالي" / "Next action"
  static const nextAction = (ar: 'الإجراء التالي', en: 'Next action');
  // "لا شيء يحتاج إلى اهتمام حاليًا." - the web's own sentence for an empty
  // next-action card, read off /projects/27 on the live site.
  static const noNextAction = (
    ar: 'لا شيء يحتاج إلى اهتمام حاليًا.',
    en: 'Nothing needs attention right now.',
  );

  // ── Linked conversations ──────────────────────────────────────────────────
  // "التواصل" / "COMMUNICATION"
  static const communication = (ar: 'التواصل', en: 'Communication');
  // "المحادثات المرتبطة" / "Linked conversations"
  static const linkedConversations = (
    ar: 'المحادثات المرتبطة',
    en: 'Linked conversations',
  );
  // "لا توجد محادثة مرتبطة بهذا المشروع بعد."
  static const noConversation = (
    ar: 'لا توجد محادثة مرتبطة بهذا المشروع بعد.',
    en: 'No conversation is linked to this project yet.',
  );
  // "فتح مركز التواصل" / "Open Communication Center"
  static const openCommCenter = (
    ar: 'فتح مركز التواصل',
    en: 'Open Communication Center',
  );

  // ── Project information ───────────────────────────────────────────────────
  // "الملف الشخصي" / "PROFILE"
  static const profile = (ar: 'الملف الشخصي', en: 'Profile');
  // "معلومات المشروع" / "Project information"
  static const projectInformation = (
    ar: 'معلومات المشروع',
    en: 'Project information',
  );
  // "لم يتم تسجيل معلومات أساسية." / "No basic information recorded."
  static const noBasicInfo = (
    ar: 'لم يتم تسجيل معلومات أساسية.',
    en: 'No basic information recorded.',
  );
  // "النشاط:" / "Activity:" and "العنوان:" / "Address:"
  static const activityColon = (ar: 'النشاط:', en: 'Activity:');
  static const addressColon = (ar: 'العنوان:', en: 'Address:');

  // ── Branches ──────────────────────────────────────────────────────────────
  // "المواقع" / "LOCATIONS"
  static const locations = (ar: 'المواقع', en: 'Locations');
  // "الفروع" / "Branches"
  static const branches = (ar: 'الفروع', en: 'Branches');
  // "لا توجد فروع أو مواقع مسجلة لهذا المشروع."
  static const noBranches = (
    ar: 'لا توجد فروع أو مواقع مسجلة لهذا المشروع.',
    en: 'No branches or locations recorded for this project.',
  );
  // "العنوان" / "Address"
  static const address = (ar: 'العنوان', en: 'Address');
  // "اسم جهة الاتصال" / "Contact name"
  static const contactName = (ar: 'اسم جهة الاتصال', en: 'Contact name');
  // "الهاتف" / "Phone"
  static const phone = (ar: 'الهاتف', en: 'Phone');
  // "إضافة فرع" / "Add branch"
  static const addBranch = (ar: 'إضافة فرع', en: 'Add branch');

  // ── Status card ───────────────────────────────────────────────────────────
  // "الحالة" / "STATUS"
  static const status = (ar: 'الحالة', en: 'Status');
  // "نشط أو معلّق أو غير نشط. المنسق أو المالك فقط يغيّرون الحالة."
  // "Active, On Hold or Inactive. Only the Coordinator or an Owner can change
  // the status."
  static const statusHelp = (
    ar: 'نشط أو معلّق أو غير نشط. المنسق أو المالك فقط يغيّرون الحالة.',
    en:
        'Active, On Hold or Inactive. Only the Coordinator or an Owner can '
        'change the status.',
  );
  // "تحديد الحالة" / "Set status"
  static const setStatus = (ar: 'تحديد الحالة', en: 'Set status');
  // "تطبيق الحالة" / "Apply status"
  static const applyStatus = (ar: 'تطبيق الحالة', en: 'Apply status');
  // "أرشفة (حذف مؤقت)" / "Archive (soft delete)"
  static const archiveSoft = (ar: 'أرشفة (حذف مؤقت)', en: 'Archive (soft delete)');
  // "حذف نهائي" / "Permanently delete"
  static const deleteForever = (ar: 'حذف نهائي', en: 'Permanently delete');
  // The three status values are the server's own English words on both sides.
  static const statusValues = <String>['Active', 'On Hold', 'Inactive'];

  // ── Billing ───────────────────────────────────────────────────────────────
  // "الفوترة" / "Billing"
  static const billing = (ar: 'الفوترة', en: 'Billing');
  // "إعدادات الفوترة السارية لهذا المشروع — التكرار والرسوم والشروط والعملة."
  // "Effective-dated billing configuration for this Project -- frequency, fee,
  // terms, and currency."
  static const billingHelp = (
    ar:
        'إعدادات الفوترة السارية لهذا المشروع — التكرار والرسوم والشروط '
        'والعملة.',
    en:
        'Effective-dated billing configuration for this Project -- frequency, '
        'fee, terms, and currency.',
  );
  // "فتح إعدادات الفوترة" / "Open Billing Configuration"
  static const openBilling = (
    ar: 'فتح إعدادات الفوترة',
    en: 'Open Billing Configuration',
  );

  // ── Approvals ─────────────────────────────────────────────────────────────
  // "الاعتمادات" / "APPROVALS"
  static const approvals = (ar: 'الاعتمادات', en: 'Approvals');
  // "0 pending" / "0 pending" - the web's own heading, English on both sides.
  static String pendingCount(int count, bool arabic) => '$count pending';
  // "قرارات روابط اعتماد العميل التي لم تُسجَّل بعد، عبر مهام هذا المشروع."
  // "Client approval-link decisions not yet recorded, across this project's
  // tasks."
  static const approvalsHelp = (
    ar: 'قرارات روابط اعتماد العميل التي لم تُسجَّل بعد، عبر مهام هذا المشروع.',
    en:
        'Client approval-link decisions not yet recorded, across this '
        'project\'s tasks.',
  );

  // ── Empty, offline and error states (additions) ───────────────────────────
  static const noProjectsTitle = (ar: 'لا يوجد مشاريع بعد', en: 'No projects yet');
  static const noProjectsBody = (
    ar: 'السيرفر ما رجّعش أي مشروع في نطاقك.',
    en: 'The server returned no projects in your scope.',
  );
  static const loadFailedTitle = (
    ar: 'تعذّر تحميل المشاريع',
    en: "Couldn't load projects",
  );
  static const loadFailedBody = (
    ar: 'جرّب التحديث. لو المشكلة استمرت، السيرفر مش راد.',
    en: 'Something went wrong while loading. Try Refresh.',
  );
  static const projectFailedTitle = (
    ar: 'تعذّر تحميل المشروع',
    en: "Couldn't load this project",
  );
  static const offlineTitle = (ar: 'مفيش اتصال', en: 'Offline');
  static const offlineBody = (
    ar: 'مفيش اتصال بالسيرفر. جرّب لما الخط يرجع.',
    en: "There is no connection to the server. Try again on a line.",
  );
  static const notFoundTitle = (
    ar: 'المشروع مش موجود',
    en: 'Project not found',
  );
  static const notFoundBody = (
    ar: 'المشروع ده مش موجود في نطاقك، أو اتحذف.',
    en: 'This project is not in your scope, or it has been deleted.',
  );
  // A write that the server refused or the line could not carry.
  static const writeFailed = (
    ar: 'ما اتنفّذش. جرّب تاني.',
    en: 'That did not go through. Try again.',
  );
  static const notAllowed = (
    ar: 'مش مسموح لك بالإجراء ده.',
    en: 'Your account is not allowed to do that.',
  );
  static const offlineWrite = (
    ar: 'مفيش اتصال. ما اتبعتش حاجة.',
    en: 'No connection. Nothing was sent.',
  );
  static const saved = (ar: 'اتحفظ.', en: 'Saved.');
  static const archived = (ar: 'اتأرشف.', en: 'Archived.');
  static const deleted = (ar: 'اتحذف نهائيًا.', en: 'Permanently deleted.');
  static const statusApplied = (ar: 'اتطبّقت الحالة.', en: 'Status applied.');
  static const branchAdded = (ar: 'اتضاف الفرع.', en: 'Branch added.');
  static const monthAdded = (ar: 'اتضاف الشهر.', en: 'Month added.');
  static const needMonth = (
    ar: 'اختار السنة والشهر الأول.',
    en: 'Pick the year and month first.',
  );
  static const needAddress = (
    ar: 'اكتب عنوان الفرع الأول.',
    en: 'Enter the branch address first.',
  );
  // The confirmation in front of a permanent delete, which the web asks with
  // the browser's own dialog; the desktop says the same thing in its own.
  static const deleteConfirmTitle = (
    ar: 'حذف المشروع نهائيًا؟',
    en: 'Permanently delete this project?',
  );
  static const deleteConfirmBody = (
    ar: 'ده بيمسح المشروع نهائيًا ومش بيرجع.',
    en: 'This deletes the project for good and cannot be undone.',
  );
  static const deleteYes = (ar: 'نعم، حذف', en: 'Yes, delete');
  static const cancel = (ar: 'إلغاء', en: 'Cancel');
  static const close = (ar: 'إغلاق', en: 'Close');
  static const save = (ar: 'حفظ', en: 'Save');
  static const saving = (ar: 'جارٍ الحفظ...', en: 'Saving...');
}
