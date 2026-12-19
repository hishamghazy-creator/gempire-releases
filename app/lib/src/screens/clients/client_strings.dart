/// The words the two client screens use.
///
/// Every Arabic string here is copied from the web's own table
/// (`web-erp/Localization/ArabicStrings*.cs`), with the web's English key
/// quoted above it, so the same record says the same thing on both sides. A
/// second phrasing invented on this side is how the two drift apart.
///
/// Two strings the web leaves in English are translated here and marked: the
/// web's clients empty state prints its own English literals
/// (`EmptyTitle`/`EmptyMessage` in ClientsList.razor), so there is no Arabic
/// to copy and this side has to supply one.
library;

typedef Word = ({String ar, String en});

abstract final class Cl {
  // Shell and page frame.
  // "Clients"
  static const clients = (ar: 'العملاء', en: 'Clients');
  // "Client"
  static const client = (ar: 'العميل', en: 'Client');
  // "Client relationships"
  static const relationships = (ar: 'علاقات العملاء', en: 'Client relationships');
  // "Accounts, classification, and account ownership."
  static const subtitle = (ar: 'الحسابات، والتصنيف، وملكية الحساب.', en: 'Accounts, classification, and account ownership.');
  // "Refresh"
  static const refresh = (ar: 'تحديث', en: 'Refresh');
  // "Refreshing..."
  static const refreshing = (ar: 'جارٍ التحديث...', en: 'Refreshing...');
  // "Loading clients..."
  static const loadingClients = (ar: 'جارٍ تحميل العملاء...', en: 'Loading clients...');
  // "Loading client..."
  static const loadingClient = (ar: 'جارٍ تحميل العميل...', en: 'Loading client...');
  // "Back to Clients"
  static const backToClients = (ar: 'العودة إلى العملاء', en: 'Back to Clients');

  // Add client.
  // "Add Client" / "+ Add Client"
  static const addClient = (ar: 'إضافة عميل', en: 'Add Client');
  static const addClientPlus = (ar: '+ إضافة عميل', en: '+ Add Client');
  // "New relationship"
  static const newRelationship = (ar: 'علاقة جديدة', en: 'New relationship');
  // "Client name"
  static const clientName = (ar: 'اسم العميل', en: 'Client name');
  // "Company or account name"
  static const clientNameHint = (ar: 'اسم الشركة أو الحساب', en: 'Company or account name');
  // "Classification"
  static const classification = (ar: 'التصنيف', en: 'Classification');
  // "Not classified yet"
  static const notClassifiedYet = (ar: 'لم يتم التصنيف بعد', en: 'Not classified yet');
  // "Not classified"
  static const notClassified = (ar: 'غير مصنّف', en: 'Not classified');
  // "Stage"
  static const stage = (ar: 'المرحلة', en: 'Stage');
  // "Prospect" / "Onboarding" / "Active"
  static const stageProspect = (ar: 'عميل محتمل', en: 'Prospect');
  static const stageOnboarding = (ar: 'التهيئة', en: 'Onboarding');
  static const stageActive = (ar: 'نشط', en: 'Active');
  // "Services provided"
  static const servicesProvided = (ar: 'الخدمات المقدمة', en: 'Services provided');
  // "No service lines yet."
  static const noServiceLines = (ar: 'لا توجد خطوط خدمة بعد.', en: 'No service lines yet.');
  // "Client type"
  static const clientType = (ar: 'نوع العميل', en: 'Client type');
  // "e.g. Corporate, Government, Individual"
  static const clientTypeHint = (ar: 'مثال: شركات، حكومي، أفراد', en: 'e.g. Corporate, Government, Individual');
  // "Phone" / "Phone number"
  static const phone = (ar: 'الهاتف', en: 'Phone');
  static const phoneHint = (ar: 'رقم الهاتف', en: 'Phone number');
  // "Email" / "Email address"
  static const email = (ar: 'البريد الإلكتروني', en: 'Email');
  static const emailHint = (ar: 'عنوان البريد الإلكتروني', en: 'Email address');
  // "Address" / "Street, city, country"
  static const address = (ar: 'العنوان', en: 'Address');
  static const addressHint = (ar: 'الشارع، المدينة، الدولة', en: 'Street, city, country');
  // "Project specs" / "What this client needs delivered"
  static const projectSpecs = (ar: 'مواصفات المشروع', en: 'Project specs');
  static const projectSpecsHint = (ar: 'ما يحتاج هذا العميل إلى تسليمه', en: 'What this client needs delivered');
  // "Short brief" / "A brief description of the client and opportunity"
  static const shortBrief = (ar: 'ملخص موجز', en: 'Short brief');
  static const shortBriefHint = (ar: 'وصف موجز عن العميل والفرصة', en: 'A brief description of the client and opportunity');
  // "Notes" / "Internal notes about this account"
  static const notes = (ar: 'ملاحظات', en: 'Notes');
  static const notesHint = (ar: 'ملاحظات داخلية حول هذا الحساب', en: 'Internal notes about this account');
  // "Save" / "Saving..."
  static const save = (ar: 'حفظ', en: 'Save');
  static const saving = (ar: 'جارٍ الحفظ...', en: 'Saving...');
  // "Cancel"
  static const cancel = (ar: 'إلغاء', en: 'Cancel');
  // "Close"
  static const close = (ar: 'إغلاق', en: 'Close');
  // "Edit"
  static const edit = (ar: 'تعديل', en: 'Edit');
  // "Client added."
  static const clientAdded = (ar: 'تمت إضافة العميل.', en: 'Client added.');
  // "Client information saved."
  static const clientSaved = (ar: 'تم حفظ معلومات العميل.', en: 'Client information saved.');

  // List toolbar and cards.
  // "Search"
  static const search = (ar: 'البحث', en: 'Search');
  // "Search by name..."
  static const searchHint = (ar: 'البحث بالاسم...', en: 'Search by name...');
  // "All statuses"
  static const allStatuses = (ar: 'كل الحالات', en: 'All statuses');
  // "Client since" / "Client since {0}"
  static const clientSince = (ar: 'عميل منذ', en: 'Client since');
  // "Open workspace"
  static const openWorkspace = (ar: 'فتح مساحة العمل', en: 'Open workspace');
  // "Archive" / "Yes, archive"
  static const archive = (ar: 'أرشفة', en: 'Archive');
  static const archiveYes = (ar: 'نعم، أرشفة', en: 'Yes, archive');
  // "Permanently delete this client" / "Yes, delete"
  static const deleteForever = (ar: 'حذف هذا العميل نهائيًا', en: 'Permanently delete this client');
  static const deleteYes = (ar: 'نعم، حذف', en: 'Yes, delete');
  // "Archived" / "Suspended"
  static const archived = (ar: ' مؤرشف', en: 'Archived');
  static const suspended = (ar: 'معلّق', en: 'Suspended');
  // "No clients yet" (the web prints this in English only)
  static const emptyTitle = (ar: 'لا يوجد عملاء بعد', en: 'No clients yet');
  static const emptyBody = (ar: 'لم يرجع السيرفر أي عميل. أضف أول عميل من الزر فوق.', en: 'No client records were returned.');
  // "Couldn't load clients" (the web prints this in English only)
  static const errorTitle = (ar: 'تعذّر تحميل العملاء', en: "Couldn't load clients");
  static const errorBody = (ar: 'جرّب التحديث. لو المشكلة استمرت، السيرفر مش راد.', en: 'Something went wrong while loading clients.');
  static const offlineBody = (
    ar: 'مفيش اتصال. القائمة اللي على الجهاز هي آخر حاجة معروفة.',
    en: "You're offline and no client data has been cached on this device yet.",
  );

  // Client page.
  // "Profile" / "Client information"
  static const profile = (ar: 'الملف الشخصي', en: 'Profile');
  static const clientInformation = (ar: 'معلومات العميل', en: 'Client information');
  // "Client type:" "Project specs:" "Short brief:" "Address:" "Notes:"
  static const clientTypeColon = (ar: 'نوع العميل:', en: 'Client type:');
  static const projectSpecsColon = (ar: 'مواصفات المشروع:', en: 'Project specs:');
  static const shortBriefColon = (ar: 'ملخص موجز:', en: 'Short brief:');
  static const addressColon = (ar: 'العنوان:', en: 'Address:');
  static const notesColon = (ar: 'ملاحظات:', en: 'Notes:');
  // "Contacts" / "Relationship"
  static const contacts = (ar: 'جهات الاتصال', en: 'Contacts');
  static const relationship = (ar: 'العلاقة', en: 'Relationship');
  // "No contacts recorded for this client yet."
  static const noContacts = (ar: 'لا توجد جهات اتصال مسجلة لهذا العميل بعد.', en: 'No contacts recorded for this client yet.');
  // "Contact name" / "e.g. Marketing Director" / "Add contact"
  static const contactName = (ar: 'اسم جهة الاتصال', en: 'Contact name');
  static const contactNameHint = (ar: 'مثال: مدير التسويق', en: 'e.g. Marketing Director');
  static const addContact = (ar: 'إضافة جهة اتصال', en: 'Add contact');
  // "Primary" / "Active" / "Inactive"
  static const primary = (ar: 'أساسي', en: 'Primary');
  static const active = (ar: 'نشط', en: 'Active');
  static const inactive = (ar: 'غير نشط', en: 'Inactive');
  // "Mark primary" / "Unmark primary" / "Deactivate" / "Reactivate"
  static const markPrimary = (ar: 'تعليم كأساسي', en: 'Mark primary');
  static const unmarkPrimary = (ar: 'إلغاء تحديد كأساسي', en: 'Unmark primary');
  static const deactivate = (ar: 'تعطيل', en: 'Deactivate');
  static const reactivate = (ar: 'إعادة تفعيل', en: 'Reactivate');
  // "Lifecycle" / "Client status"
  static const lifecycle = (ar: 'دورة الحياة', en: 'Lifecycle');
  static const clientStatus = (ar: 'حالة العميل', en: 'Client status');
  // "Suspend" / "Restore" / "Soft delete (archive)"
  static const suspend = (ar: 'تعليق', en: 'Suspend');
  static const restore = (ar: 'استعادة', en: 'Restore');
  static const softDelete = (ar: 'حذف مؤقت (أرشفة)', en: 'Soft delete (archive)');
  // "Archived (soft deleted)"
  static const archivedSoft = (ar: ' مؤرشف (حذف مؤقت)', en: 'Archived (soft deleted)');
  // "Loading..." / "Unassigned" / "Active projects"
  static const loading = (ar: 'جارٍ التحميل...', en: 'Loading...');
  static const unassigned = (ar: 'غير مُسند', en: 'Unassigned');
  static const activeProjects = (ar: 'المشاريع النشطة', en: 'Active projects');


  // Service lines, attention and activity - the three cards the web draws
  // under the profile. Every Arabic word here was read off the live page on
  // 2026-12-19; the English column is the web's own English, which is what the
  // desktop shows when the interface is switched.
  // "Service lines" / "Services and active work"
  static const serviceLines = (ar: 'خطوط الخدمة', en: 'Service lines');
  static const servicesTitle = (
    ar: 'الخدمات والأعمال النشطة',
    en: 'Services and active work',
  );
  // "Add service" / "Service line" / "Choose a service line"
  static const addService = (ar: 'إضافة خدمة', en: 'Add service');
  static const serviceLine = (ar: 'خط الخدمة', en: 'Service line');
  static const chooseServiceLine = (
    ar: 'اختر خط خدمة',
    en: 'Choose a service line',
  );
  // "Service" - the label over the service's own name in its sub-card.
  static const service = (ar: 'الخدمة', en: 'Service');
  // "Delete"
  static const delete = (ar: 'حذف', en: 'Delete');
  // "Add project" - the web leaves this one in English in both languages.
  static const addProject = (ar: 'Add project', en: 'Add project');
  // "No services yet" / "This client has no service lines yet" /
  // "Add one above to start creating projects under it."
  static const noServicesTitle = (ar: 'لا توجد خدمات بعد', en: 'No services yet');
  static const noServicesBody = (
    ar: 'لا يملك هذا العميل خطوط خدمة بعد',
    en: 'This client has no service lines yet',
  );
  static const noServicesHint = (
    ar: 'أضف واحدًا أعلاه لبدء إنشاء مشاريع تحته.',
    en: 'Add one above to start creating projects under it.',
  );
  // "No projects under this service yet."
  static const noProjectsInService = (
    ar: 'لا توجد مشاريع ضمن هذه الخدمة بعد.',
    en: 'No projects under this service yet.',
  );
  // "Attention" / "Needs attention & approvals" / "Nothing assigned to you" /
  // "Nothing needs attention right now" / "Projects at risk and pending client
  // approvals for this client appear here."
  static const attention = (ar: 'تنبيه', en: 'Attention');
  static const attentionTitle = (
    ar: 'يحتاج إلى انتباه واعتمادات',
    en: 'Needs attention & approvals',
  );
  static const attentionScope = (
    ar: 'مفيش حاجة مسندة ليك',
    en: 'Nothing assigned to you',
  );
  static const attentionEmptyTitle = (
    ar: 'لا شيء يحتاج إلى اهتمام حاليًا',
    en: 'Nothing needs attention right now',
  );
  static const attentionEmptyBody = (
    ar:
        'ستظهر هنا المشاريع المعرّضة للخطر واعتمادات العميل قيد الانتظار لهذا العميل.',
    en:
        'Projects at risk and pending client approvals for this client appear here.',
  );
  // "Accountability" / "Activity" / "No activity recorded yet."
  static const accountability = (ar: 'المساءلة', en: 'Accountability');
  static const activity = (ar: 'النشاط', en: 'Activity');
  static const noActivity = (
    ar: 'لا يوجد نشاط مسجل بعد.',
    en: 'No activity recorded yet.',
  );
}
