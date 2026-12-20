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
/// The web's word is the product's word, including where it names the browser:
/// the header chip reads محلي على المتصفح exactly as the live page does. One
/// line still diverges on purpose - the sentence about where a value is kept
/// names this machine rather than a browser - and it is marked below.
library;

abstract final class ArSettings {
  // The page itself.
  static const eyebrow = 'التحكم بمساحة العمل';
  static const title = 'الإعدادات';
  static const subtitle = 'التفضيلات المحلية وحالة اتصال النظام الحالية.';
  /// "محلي على المتصفح" / "Local to the browser", read off the live page.
  static const statusLocal = 'محلي على المتصفح';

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
      'تغطي التطبيق أثناء غيابك حتى لا يرى من حولك بياناتك. متاحة أيضاً من زر القمر في الشريط العلوي.';
  static const sleepAfterLabel = 'السكون بعد عدم النشاط';
  static const sleepOff = 'متوقف (زر القمر فقط)';
  static const sleepMinutes1 = '1 دقائق';
  static const sleepMinutes2 = '2 دقائق';
  static const sleepMinutes5 = '5 دقائق';
  static const sleepMinutes10 = '10 دقائق';
  static const sleepMinutes15 = '15 دقائق';
  static const sleepMinutes30 = '30 دقائق';
  static const sleepHour = 'ساعة';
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
  static const idleSaved = 'اتحفظ وقت السكون على الجهاز ده.';
  static const idleNotKept = 'وقت السكون شغال دلوقتي، بس الجهاز ما حفظهوش.';

  // Failures, in the same words the communication pages use.
  static const noConnection = 'مفيش اتصال بالسيرفر.';
  static const appLocked = 'البرنامج مقفول. افتحه بالرقم السري الأول.';
  static const sessionExpired = 'الجلسة انتهت. سجّل الدخول تاني.';
  static const nothingToRead = 'مقدرناش نقرا الصفحة دلوقتي.';
  static const invalid = 'البيانات ناقصة أو مش مظبوطة.';
  static const forbidden = 'مالكش صلاحية تعمل التغيير ده.';
  static String refused(int? status) => 'السيرفر رفض الطلب (${status ?? '؟'}).';

  // Column values that are numbers: the web writes them as plain digits.
  static String inQueue(int count) => '$count في الانتظار';
}
