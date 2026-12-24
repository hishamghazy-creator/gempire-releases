namespace Gempire.Web.Localization;

// UX / IA / access-control consolidation (2026-09-26): Access Permissions
// directory + cards, Accounts & Security, the Employee profile's read-only
// access panel, header tooltips, and the profile-picture editor.
// Loc.T looks here after ArabicStrings, ArabicStringsExtra and ArabicStringsAccess.
public static class ArabicStringsConsolidation
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        // Access Permissions
        ["The one place to decide what each employee and each client can see and do."] = "المكان الوحيد لتحديد ما يراه ويفعله كل موظف وكل عميل.",
        ["Only a technical administrator can view or change access permissions."] = "المسؤول التقني فقط يمكنه عرض صلاحيات الوصول أو تعديلها.",
        ["Pages, data scope, actions and employee-card fields for each employee."] = "الصفحات ونطاق البيانات والإجراءات وبنود بطاقة الموظف لكل موظف.",
        ["What each client can see and approve in the client portal, per project."] = "ما يراه كل عميل ويعتمده في بوابة العملاء، لكل مشروع.",
        ["Employees by department"] = "الموظفون حسب القسم",
        ["Directory"] = "الدليل",
        ["Quick find an employee..."] = "بحث سريع عن موظف...",
        ["No employees match."] = "لا يوجد موظفون مطابقون.",
        ["No employees in this department."] = "لا يوجد موظفون في هذا القسم.",
        ["Financial permissions"] = "الصلاحيات المالية",
        ["Login & sessions"] = "الدخول والجلسات",
        ["Highest privilege"] = "أعلى صلاحية",
        ["Bypasses every scope, tier and assignment check. Changing it requires re-entering your own password."] = "يتجاوز كل قيود النطاق والمستوى والإسناد. تغييره يتطلب إعادة إدخال كلمة المرور الخاصة بك.",
        ["You cannot remove your own technical administrator role (self-lockout protection) -- ask another administrator."] = "لا يمكنك إزالة صلاحية المسؤول التقني عن نفسك (حماية من قفل الحساب) -- اطلب ذلك من مسؤول آخر.",
        ["Remove technical administrator"] = "إزالة صلاحية المسؤول التقني",
        ["Make technical administrator"] = "تعيين كمسؤول تقني",
        ["Choose an employee"] = "اختر موظفًا",
        ["Open a department on the left and pick an employee, or use quick find."] = "افتح قسمًا من القائمة واختر موظفًا، أو استخدم البحث السريع.",
        ["Quick find a client..."] = "بحث سريع عن عميل...",
        ["Technical administrator granted."] = "تم منح صلاحية المسؤول التقني.",
        ["Technical administrator removed."] = "تمت إزالة صلاحية المسؤول التقني.",

        // Accounts & Security
        ["Accounts & Security | G-Empire ERP"] = "الحسابات والأمان | G-Empire ERP",
        ["Accounts & Security"] = "الحسابات والأمان",
        ["Login accounts and active sign-in sessions for every employee. Permissions are managed in Access Permissions."] = "حسابات الدخول وجلسات الدخول النشطة لكل موظف. الصلاحيات تُدار من صلاحيات الوصول.",
        ["Login provisioning, password resets and session control are the highest-privilege actions in the system -- only a technical administrator may use this page. Your own sessions are in Settings > Security."] = "إنشاء حسابات الدخول وإعادة تعيين كلمات المرور والتحكم في الجلسات من أعلى الإجراءات صلاحية في النظام -- المسؤول التقني فقط يمكنه استخدام هذه الصفحة. جلساتك الخاصة موجودة في الإعدادات > الأمان.",
        ["Loading accounts..."] = "جارٍ تحميل الحسابات...",
        ["Couldn't load accounts"] = "تعذر تحميل الحسابات",
        ["Account & security"] = "الحساب والأمان",
        ["Login account"] = "حساب الدخول",
        ["Login follows the employee's Active / Inactive state: deactivating an employee in Human Resources also disables their login."] = "حساب الدخول يتبع حالة الموظف (نشط / غير نشط): إيقاف الموظف من الموارد البشرية يوقف دخوله أيضًا.",
        ["Loading sessions..."] = "جارٍ تحميل الجلسات...",
        ["Signed in"] = "تسجيل الدخول",
        ["expires"] = "تنتهي",
        ["Signs this session out immediately -- that device must log in again."] = "ينهي هذه الجلسة فورًا -- يجب تسجيل الدخول مرة أخرى على ذلك الجهاز.",
        ["Revoke session"] = "إنهاء الجلسة",
        ["Signed out"] = "تم تسجيل الخروج",
        ["Signs this employee out of every device."] = "يسجل خروج هذا الموظف من كل الأجهزة.",
        ["Session revoked -- that device is signed out."] = "تم إنهاء الجلسة -- تم تسجيل خروج ذلك الجهاز.",
        ["All sessions revoked -- the employee is signed out everywhere."] = "تم إنهاء كل الجلسات -- تم تسجيل خروج الموظف من كل الأجهزة.",
        ["Signs you out of every other device; this one stays signed in."] = "يسجل خروجك من كل الأجهزة الأخرى؛ هذا الجهاز يبقى مسجلًا.",

        // Employee profile (read-only access panel, departments)
        ["Access & account"] = "الوصول والحساب",
        ["Permissions are edited in one place only: Control Panel > Access Permissions. Login, password reset and active sessions are in Control Panel > Accounts & Security."] = "تُعدَّل الصلاحيات من مكان واحد فقط: لوحة التحكم > صلاحيات الوصول. الدخول وإعادة تعيين كلمة المرور والجلسات النشطة في لوحة التحكم > الحسابات والأمان.",
        ["Manage access permissions"] = "إدارة صلاحيات الوصول",
        ["Your sign-in sessions"] = "جلسات دخولك",
        ["See where you are signed in and sign out other devices from Settings > Security."] = "اعرف أين أنت مسجل الدخول وسجّل الخروج من الأجهزة الأخرى من الإعدادات > الأمان.",
        ["Open Settings > Security"] = "فتح الإعدادات > الأمان",
        ["Team leader"] = "قائد الفريق",
        ["Leads this department"] = "يقود هذا القسم",
        ["Leads this department (team-leader scope)"] = "يقود هذا القسم (نطاق قائد الفريق)",
        ["Job title describes the job; leading a department is what gives team-leader authority over its members."] = "المسمى الوظيفي يصف الوظيفة؛ أما قيادة القسم فهي ما تمنح صلاحية قائد الفريق على أعضائه.",
        ["Saved."] = "تم الحفظ.",
        ["Job title is the job the person does. Organizational role is their authority tier in G-Empire (what they may approve and manage)."] = "المسمى الوظيفي هو العمل الذي يؤديه الشخص. الدور التنظيمي هو مستوى صلاحيته في G-Empire (ما يمكنه اعتماده وإدارته).",
        ["Opening Access Permissions..."] = "جارٍ فتح صلاحيات الوصول...",
        ["Roles & Tiers"] = "الأدوار والمستويات",

        // Header
        ["G-Empire -- Home"] = "G-Empire -- الرئيسية",
        ["Dynamic -- depth, tilt and richer motion"] = "ديناميكي -- عمق وحركة أغنى",
        ["Classic -- calmer layout, lighter motion"] = "كلاسيكي -- تخطيط أهدأ وحركة أخف",
        ["Online -- connected to the G-Empire server"] = "متصل -- متصل بخادم G-Empire",
        ["Offline -- your changes are kept on this device and sync when you reconnect"] = "غير متصل -- تُحفظ تغييراتك على هذا الجهاز وتُزامن عند عودة الاتصال",
        ["Synchronization -- click for details"] = "المزامنة -- اضغط لعرض التفاصيل",

        // Profile-picture editor
        ["Adjust picture"] = "ضبط الصورة",
        ["Drag to reposition. Use the slider, the mouse wheel, or + and - to zoom."] = "اسحب لتغيير الموضع. استخدم شريط التكبير أو عجلة الفأرة أو + و - للتكبير.",
        ["Zoom out"] = "تصغير",
        ["Zoom"] = "تكبير",
        ["Zoom in"] = "تكبير",
        ["Preview"] = "معاينة",
        ["Drag the picture to move it; zoom in to bring a distant face closer."] = "اسحب الصورة لتحريكها؛ كبّر لتقريب الوجه البعيد.",
        ["Save picture"] = "حفظ الصورة",
        ["Reset"] = "إعادة ضبط",
        ["That picture is too large (over 20 MB)."] = "الصورة كبيرة جدًا (أكثر من 20 ميجابايت).",
        ["This file could not be opened as a picture."] = "تعذر فتح هذا الملف كصورة.",
        ["The picture could not be made small enough; try zooming in."] = "تعذر تصغير حجم الصورة بما يكفي؛ جرّب التكبير.",

        // Workspace Visibility (group defaults only; one employee = Access Permissions)
        ["Which navigation modules employees see by default -- per role and per department -- and how the workspace presents itself by default. What ONE employee sees is set only in Access Permissions. This never decides what anyone is allowed to do: every endpoint enforces authorization separately."] = "الوحدات التي يراها الموظفون في القائمة افتراضيًا -- لكل دور ولكل قسم -- وطريقة عرض مساحة العمل افتراضيًا. ما يراه موظف واحد بعينه يُضبط فقط من صلاحيات الوصول. هذه الصفحة لا تحدد أبدًا ما يُسمح لأي شخص بفعله: كل واجهة في الخادم تتحقق من الصلاحيات بشكل مستقل.",
        ["Open Access Permissions"] = "فتح صلاحيات الوصول",
    };
}
