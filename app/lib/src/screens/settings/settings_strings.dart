/// The words on the settings page.
///
/// Every line below that the web also has is copied from the web's own
/// localization table, read off the rendered `/settings` page at full
/// resolution - card for card, word for word, including the punctuation and the
/// Egyptian register the web mixes with its MSA. Nothing here is paraphrased.
///
/// Lines marked `ADDITION` are sentences the table does not have. They exist
/// because the desktop has to say something the web never has to: that a
/// control is not in this build, or what a write did. They are written in the
/// same register as the card they sit in, and they are listed in the report so
/// the round knows exactly which words are new.
///
/// Two lines DIVERGE from the web on purpose: the web says المتصفح (the
/// browser) in two places, and this is a Windows program. The rest of the rule
/// holds - the web's word is the product's word - but a sentence that names a
/// browser inside the desktop is simply wrong, so it says البرنامج / الجهاز.
library;

import '../../settings/display_prefs.dart';

abstract final class ArSettings {
  // The page itself.
  static const eyebrow = 'التحكم بمساحة العمل';
  static const title = 'الإعدادات';
  static const subtitle = 'التفضيلات المحلية وحالة اتصال النظام الحالية.';
  /// DIVERGENCE: the web's chip says محلي على المتصفح.
  static const statusLocal = 'محلي على الجهاز';

  // 1. مراحل الإنتاج
  static const stagesEyebrow = 'ورك ستيشن';
  static const stagesTitle = 'مراحل الإنتاج';
  static const stagesOpen = 'مفتوح';
  static const stagesBody =
      'أعمدة البورد. إضافة أو تعديل أو حذف مرحلة بتتعمل من هنا، مش من البورد، وللمالكين بس.';
  /// ADDITION: the desktop has no stages editor.
  static const stagesNotHere =
      'تعديل المراحل لسه مش موجود في نسخة ويندوز؛ البورد بيعرض الأعمدة زي ما هي.';

  // 2. المظهر المرئي
  static const themeEyebrow = 'المظهر';
  static const themeTitle = 'المظهر المرئي';
  static const themeBody = 'الألوان والتباين بس، من غير أي تغيير في الشكل أو الترتيب.';
  static const themeLight = 'فاتح';
  static const themeDark = 'داكن';
  static const themeMidnight = 'منتصف الليل';
  /// ADDITION: the desktop ships one theme.
  static const themeNotHere = 'نسخة ويندوز فيها المظهر الداكن بس دلوقتي.';

  // 3. شاشة السكون
  static const sleepEyebrow = 'الخصوصية';
  static const sleepTitle = 'شاشة السكون';
  static const sleepNow = 'سكون الآن';
  static const sleepBody =
      'تغطي التطبيق فوراً حتى لا يرى من حولك بياناتك. متاحة أيضاً من زر القمر في الشريط العلوي. '
      'الرقم السري يُطلب مرة واحدة عند فتح البرنامج، وبعدها لا يقفل البرنامج نفسه من تلقاء نفسه.';
  static const sleepAskPassword = 'اطلب كلمة المرور للاستيقاظ';
  static const sleepSavedHere = 'محفوظ على هذا الجهاز.';
  static const sleepStyleTitle = 'شكل شاشة السكون (لكل الموظفين)';
  static const sleepStyleAurora = 'شفق';
  static const sleepStyleOrbit = 'مدار';
  static const sleepStyleStars = 'ليلة نجوم';
  static const sleepStyleClock = 'ساعة فقط';
  static const sleepStyleImage = 'صورة أو GIF';
  static const sleepStyleImageBody =
      'PNG أو JPG أو WEBP أو GIF متحرك، حتى 3 ميجا. الصورة تُعرض بملء الشاشة.';
  /// ADDITION: the desktop locks to the PIN gate, there is no overlay.
  static const sleepStyleNotHere =
      'القفل في نسخة ويندوز بيروح على شاشة الرقم السري، فشكل السكون مش موجود هنا.';

  // 4. الحساب المسجَّل الدخول
  static const profileEyebrow = 'الملف الشخصي';
  static const profileTitle = 'الحساب المسجَّل الدخول';
  static const readOnly = 'قراءة فقط';
  static const profileName = 'الاسم';
  static const profileEmail = 'البريد الإلكتروني';
  static const profileManaged =
      'تُدار الهوية والدور من خلال لوحة التحكم بواسطة مسؤول فني.';
  static const profileOpen = 'عرض ملفي الشخصي كموظف';
  static const signOut = 'تسجيل الخروج';

  // 5. تغيير كلمة المرور
  static const passwordEyebrow = 'الأمان';
  static const passwordTitle = 'تغيير كلمة المرور';
  static const currentPassword = 'كلمة المرور الحالية';
  static const newPassword = 'كلمة مرور جديدة';
  static const changePassword = 'تغيير كلمة المرور';
  static const passwordBody =
      'تغيير كلمة المرور بيخرجك من كل الجلسات التانية للحساب ده، والجلسة دي بتفضل مفتوحة.';

  // 6. تغيير اسم المستخدم
  static const usernameEyebrow = 'الأمان';
  static const usernameTitle = 'تغيير اسم المستخدم';
  static const newUsername = 'اسم المستخدم الجديد';
  static const changeUsername = 'تغيير اسم المستخدم';
  static const usernameRule =
      'اسم المستخدم من 3 إلى 32 حرفًا: حروف أو أرقام أو نقطة أو شرطة أو شرطة سفلية.';
  static const usernameBody =
      'تغيير اسم المستخدم أو كلمة المرور يسجّل الخروج من أجهزتك الأخرى. هذا الجهاز يفضل مسجلًا.';

  // 7. الجلسات النشطة
  static const sessionsEyebrow = 'الأمان';
  static const sessionsTitle = 'الجلسات النشطة';
  static const sessionStarted = 'بدأت';
  static const sessionExpires = 'تنتهي صلاحيته';
  static const sessionStatus = 'الحالة';
  static const sessionActive = 'نشط';
  static const sessionThisDevice = 'هذا الجهاز';
  static const sessionRevoked = 'مُلغاة';
  static const sessionEnd = 'إنهاء الجلسة';
  static const sessionEndOthers = 'إلغاء كل الجلسات الأخرى';

  // 8. تفضيلات العرض المحلية
  static const displayEyebrow = 'إمكانية الوصول';
  static const displayTitle = 'تفضيلات العرض المحلية';
  static const displaySavedTag = 'تم الحفظ محليًا';
  static const reduceMotion = 'تقليل الحركة في مساحة العمل';
  static const syncDiagnostics = 'عرض تشخيصات المزامنة';
  static const saveDisplay = 'حفظ التفضيلات المحلية';

  // 9. الجاهزية دون اتصال
  static const offlineEyebrow = 'الاتصال';
  static const offlineTitle = 'الجاهزية دون اتصال';
  /// DIVERGENCE: the web says يمكن للمتصفح (the browser).
  static const offlineBody = 'يمكن للبرنامج محاولة تنفيذ عمليات الخادم المدعومة.';
  static const queueLabel = 'قائمة انتظار المزامنة';
  static const queueStateLabel = 'حالة قائمة الانتظار';
  static const queueSyncing = 'جارٍ المزامنة…';
  /// ADDITION: the web's label is only ever shown mid-sync.
  static const queueIdle = 'مفيش حاجة في الانتظار';
  static const online = 'متصل';
  static const offline = 'بدون اتصال';

  // 10. العمل المدعوم فقط
  static const supportedEyebrow = 'المزامنة';
  static const supportedTitle = 'العمل المدعوم فقط';
  static const supportedTag = 'قائمة الانتظار المشتركة';
  static const supportedBody =
      'تحتوي قائمة الانتظار فقط على العمليات التي أنشأتها وحدات لها عقود خادم. '
      'لا يتم إنشاء عمليات الموظفين والمشاريع والخدمات غير المدعومة أو أي كتابات مؤجلة أخرى هنا أبدًا.';
  static const lastAttempt = 'آخر محاولة';

  // 11. نشاط غير مقروء
  static const unreadEyebrow = 'الإشعارات';
  static const unreadTitle = 'نشاط غير مقروء';
  static const unreadLabel = 'غير مقروء';
  static const totalLabel = 'الإجمالي';
  static const unreadBody =
      'تفضيلات الإشعارات لكل قناة (البريد الإلكتروني/الدفع/إلغاء الاشتراك داخل التطبيق) غير مدعومة '
      'بإعداد حقيقي بعد — هذا نشاط فعلي غير مقروء/إجمالي فقط، وليس مفتاح تبديل نقوم باختلاقه.';
  static const openNotifications = 'فتح مركز الإشعارات';

  // 12. سياستك الفعلية
  static const policyEyebrow = 'التواصل';
  static const policyTitle = 'سياستك الفعلية';
  static const policyBody =
      'بيتحدد من الإعداد الافتراضي للنظام. بيتحدد من مسؤول في لوحة التحكم، ومش بتقدر تغيّره من هنا.';
  static const policyText = 'نص';
  static const policyAttachments = 'المرفقات';
  static const policyVoice = 'صوت';
  static const policyVideo = 'فيديو';
  static const policyScreenShare = 'مشاركة الشاشة';
  static const policyRecording = 'جارٍ التسجيل';
  static const policyOn = 'مفعَّل';
  static const policyOff = 'معطَّل';

  // 13. لوحة التحكم
  static const adminEyebrow = 'الإدارة';
  static const adminTitle = 'لوحة التحكم';
  static const adminTag = 'مميّز';
  static const adminBody =
      'أصبحت إدارة المؤسسة والأدوار والأقسام وحسابات الموظفين والأمان الآن ضمن لوحة التحكم — '
      'وهي منطقة مميزة ومنفصلة عن هذه التفضيلات الشخصية.';
  static const adminOpen = 'فتح لوحة التحكم';
  /// ADDITION: the desktop has no control-panel route.
  static const adminNotHere = 'لوحة التحكم لسه مش موجودة في نسخة ويندوز.';

  // What a write answered. ADDITIONS: the web shows these as toasts.
  static const passwordChanged = 'اتغيّرت كلمة المرور، والجلسات التانية اتقفلت.';
  static const passwordWrong = 'كلمة المرور الحالية مش صح.';
  static const usernameChanged = 'اتغيّر اسم المستخدم.';
  static const sessionEnded = 'اتقفلت الجلسة.';
  static const sessionsEnded = 'اتقفلت الجلسات التانية.';
  static const sessionsNone = 'مفيش جلسات تانية مفتوحة.';
  static const prefsSaved = 'اتحفظت التفضيلات على الجهاز ده.';
  static const prefsNotKept = 'التفضيلات شغالة دلوقتي، بس الجهاز ما حفظهاش.';

  // Failures, in the same words the communication pages use.
  static const noConnection = 'مفيش اتصال بالسيرفر.';
  static const appLocked = 'البرنامج مقفول. افتحه بالرقم السري الأول.';
  static const sessionExpired = 'الجلسة انتهت. سجّل الدخول تاني.';
  static const nothingToRead = 'مقدرناش نقرا الصفحة دلوقتي.';
  static const invalid = 'البيانات ناقصة أو مش مظبوطة.';
  static const forbidden = 'مالكش صلاحية تعمل التغيير ده.';
  static String refused(int? status) => 'السيرفر رفض الطلب (${status ?? '؟'}).';
  static String refusedEn(int? status) => 'The server refused the request (${status ?? '?'}).';

  // Column values that are numbers: the web writes them as plain digits.
  static String inQueue(int count) => '$count في الانتظار';
  static String inQueueEn(int count) => '$count waiting';
}

/// The same settings page in English.
///
/// Every row here is either the web's own English for that sentence or, where
/// the web has no such sentence (the PIN, the local database, the offline
/// queue, the updater - desktop-only ideas), a plain sentence written for this
/// build and listed as such in the commit that added it. The pairing came from
/// the published web build's own dictionary, read out of its assembly, so the
/// two surfaces say the same words wherever the web has them.
class EnSettings {
  static const eyebrow = 'Workspace control';
  static const title = 'Settings';
  static const subtitle = 'Local preferences and the current system connection state.';
  static const statusLocal = 'On this device';
  static const stagesEyebrow = 'Production Board';
  static const stagesTitle = 'Production stages';
  static const stagesOpen = 'Open';
  static const stagesBody = "The board's columns. Adding, renaming or removing a stage happens here, never on the board, and only the owners can do it.";
  static const stagesNotHere = 'Editing the stages is not in the Windows build yet; the board shows the columns as they are.';
  static const themeEyebrow = 'Appearance';
  static const themeTitle = 'Visual Theme';
  static const themeBody = 'Colors and contrast only, never layout or density.';
  static const themeLight = 'Light';
  static const themeDark = 'Dark';
  static const themeMidnight = 'Midnight';
  static const themeNotHere = 'The Windows build has the dark theme only for now.';
  static const sleepEyebrow = 'Privacy';
  static const sleepTitle = 'Sleep screen';
  static const sleepNow = 'Sleep now';
  static const sleepBody = "Covers the app while you're away so people nearby can't read your data. Also available from the moon button in the top bar.";
  static const sleepAskPassword = 'Ask for my password to wake';
  static const sleepSavedHere = 'Saved on this device.';
  static const sleepStyleTitle = 'Sleep screen look (for everyone)';
  static const sleepStyleAurora = 'Aurora';
  static const sleepStyleOrbit = 'Orbit';
  static const sleepStyleStars = 'Starry night';
  static const sleepStyleClock = 'Clock only';
  static const sleepStyleImage = 'Picture or GIF';
  static const sleepStyleImageBody = 'PNG, JPG, WEBP or animated GIF, up to 3 MB. Pictures are shown full-screen.';
  static const sleepStyleNotHere = 'Locking on Windows goes to the PIN screen, so the sleep screen itself is not here.';
  static const profileEyebrow = 'Profile';
  static const profileTitle = 'Signed-in account';
  static const readOnly = 'Read only';
  static const profileName = 'Name';
  static const profileEmail = 'Email';
  static const profileManaged = 'Identity and role are managed through the Control Panel by a technical administrator.';
  static const profileOpen = 'View my employee profile';
  static const signOut = 'Sign out';
  static const passwordEyebrow = 'Security';
  static const passwordTitle = 'Change password';
  static const currentPassword = 'Current password';
  static const newPassword = 'New password';
  static const changePassword = 'Change password';
  static const passwordBody = 'Changing your password signs out every other active session for this account; this one stays signed in.';
  static const usernameEyebrow = 'Security';
  static const usernameTitle = 'Change username';
  static const newUsername = 'New username';
  static const changeUsername = 'Change username';
  static const usernameRule = 'Username rules';
  static const usernameBody = 'Changing your username or your password signs out your other devices. This one stays signed in.';
  static const sessionsEyebrow = 'Security';
  static const sessionsTitle = 'Active sessions';
  static const sessionStarted = 'Started';
  static const sessionExpires = 'Expires';
  static const sessionStatus = 'Status';
  static const sessionActive = 'Active';
  static const sessionThisDevice = 'This device';
  static const sessionRevoked = 'Revoked';
  static const sessionEnd = 'Revoke session';
  static const sessionEndOthers = 'Revoke all other sessions';
  static const displayEyebrow = 'Accessibility';
  static const displayTitle = 'Local display preferences';
  static const displaySavedTag = 'Saved locally';
  static const reduceMotion = 'Reduce motion in the workspace';
  static const syncDiagnostics = 'Show synchronization diagnostics';
  static const saveDisplay = 'Save local preferences';
  static const offlineEyebrow = 'Connectivity';
  static const offlineTitle = 'Offline readiness';
  static const offlineBody = 'The program can still try the server actions it supports.';
  static const queueLabel = 'Sync queue';
  static const queueStateLabel = 'Queue state';
  static const queueSyncing = 'Syncing…';
  static const queueIdle = 'Nothing waiting';
  static const online = 'Online';
  static const offline = 'Offline';
  static const supportedEyebrow = 'Synchronization';
  static const supportedTitle = 'Supported work only';
  static const supportedTag = 'Shared queue';
  static const supportedBody = 'The queue contains only operations created by modules with backend contracts. Unsupported Employees, Projects, Services, and other deferred writes are never created here.';
  static const lastAttempt = 'Last attempt:';
  static const unreadEyebrow = 'Notifications';
  static const unreadTitle = 'Unread activity';
  static const unreadLabel = 'Unread';
  static const totalLabel = 'Total';
  static const unreadBody = "Per-channel notification preferences (email/push/in-app opt-out) aren't backed by a real setting yet -- this is real unread/total activity only, not a toggle we'd fake.";
  static const openNotifications = 'Open Notification Center';
  static const policyEyebrow = 'Communication';
  static const policyTitle = 'Your effective policy';
  static const policyBody = 'Set by the system default. Set by an administrator in the control panel, and you cannot change it here.';
  static const policyText = 'Text';
  static const policyAttachments = 'Attachments';
  static const policyVoice = 'Voice';
  static const policyVideo = 'Video';
  static const policyScreenShare = 'Screen sharing';
  static const policyRecording = 'Recording';
  static const policyOn = 'Enabled';
  static const policyOff = 'Disabled';
  static const adminEyebrow = 'Administration';
  static const adminTitle = 'Control Panel';
  static const adminTag = 'Privileged';
  static const adminBody = 'Organization, roles, departments, employee accounts, and security administration now live in the Control Panel -- a separate, privileged area from these personal preferences.';
  static const adminOpen = 'Open Control Panel';
  static const adminNotHere = 'The control panel is not in the Windows build yet.';
  static const passwordChanged = 'Password changed, and your other sessions were signed out.';
  static const passwordWrong = 'That current password is not right.';
  static const usernameChanged = 'Username changed.';
  static const sessionEnded = 'Session signed out.';
  static const sessionsEnded = 'Your other sessions were signed out.';
  static const sessionsNone = 'No other sessions are open.';
  static const prefsSaved = 'Preferences saved on this device.';
  static const prefsNotKept = 'The preferences are on now, but this device did not save them.';
  static const noConnection = 'No connection to the server.';
  static const appLocked = 'The program is locked. Open it with the PIN first.';
  static const sessionExpired = 'The session expired. Sign in again.';
  static const nothingToRead = 'We could not read this page right now.';
  static const invalid = 'Something in the data is missing or not right.';
  static const forbidden = 'You do not have permission to make this change.';
}


/// Which language the settings page draws in.
///
/// The app's own source is the stored display choice - the same one the
/// workspace seeds itself from, so the page and the shell cannot disagree. A
/// test replaces this with its own answer, because the real one reaches the OS
/// key store.
bool Function() settingsLanguage = () => DisplayPrefs.instance.arabic;

/// The word this page draws, in the language the workspace is in.
///
/// One place, because the alternative is 131 call sites each deciding for
/// themselves.
String t(String ar, String en) => settingsLanguage() ? ar : en;
