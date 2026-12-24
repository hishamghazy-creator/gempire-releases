namespace Gempire.Web.Localization;

// UI organization batch (2026-10-02): top bar groups (Appearance / Account),
// the Tasks list status filter, My Projects filters and the executive
// Company Overview. Only keys that no other ArabicStrings* map defines.
public static class ArabicStringsUiOrg
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        // top bar
        ["Appearance"] = "المظهر",
        ["Theme"] = "السمة",
        ["Experience"] = "التجربة",
        ["Language"] = "اللغة",
        ["Account"] = "الحساب",
        ["Connection status"] = "حالة الاتصال",

        // Tasks list status filter
        ["Filter by status"] = "تصفية حسب الحالة",
        ["Needs my action"] = "يحتاج إجرائي",
        ["New & review"] = "جديدة ومراجعة",
        ["Publishing"] = "النشر",
        ["Closed"] = "مغلقة",
        ["New task"] = "مهمة جديدة",
        ["Exact status"] = "الحالة بالتحديد",
        ["All in this group"] = "كل المجموعة",
        ["Approvals waiting for you could not be checked right now (offline?). Showing your own work only."] = "تعذّر التحقق من الاعتمادات المنتظرة لك الآن (غير متصل؟). يتم عرض عملك أنت فقط.",

        // My Projects
        ["Needs Attention"] = "تحتاج انتباه",
        ["On Hold"] = "معلّق",
        ["Filter by health"] = "تصفية حسب الحالة الصحية",
        ["Filter by project status"] = "تصفية حسب حالة المشروع",
        ["Showing {0} of {1} projects in your scope."] = "عرض {0} من {1} مشروعًا ضمن نطاقك.",
        ["Try clearing the search, or show every health and status category above."] = "جرّب مسح البحث، أو أظهر كل فئات الحالة بالأعلى.",

        // Task Details groups + lifecycle labels
        ["Task sections"] = "أقسام المهمة",
        ["The work"] = "العمل",
        ["Exceptions & management"] = "الاستثناءات والإدارة",
        ["In Progress"] = "قيد التنفيذ",
        ["Under Review"] = "قيد المراجعة",
        ["At Publishing Station"] = "في محطة النشر",
        ["Published"] = "منشورة",

        // Tasks list lifecycle actions
        ["Sent for approval."] = "تم الإرسال للموافقة.",
        ["Saved on this device -- it will be sent for approval when you are back online."] = "حُفظت على هذا الجهاز -- ستُرسل للموافقة عند عودة الاتصال.",

        // Task lifecycle bar / action bar / Home (2026-10-03)
        ["Lifecycle & workflow"] = "دورة العمل والإجراءات",
        ["Work"] = "العمل",
        ["Review & approval"] = "المراجعة والاعتماد",
        ["New / Assigned"] = "جديدة / مُسندة",
        ["Off the normal path right now -- it continues once this is resolved."] = "خارج المسار المعتاد حاليًا -- تستكمل بعد حل ذلك.",
        ["Published."] = "تم النشر.",
        ["Approved -- now at the Publishing Station."] = "تم الاعتماد -- في محطة النشر الآن.",
        ["Sent back to the Account Manager."] = "أُعيدت إلى مدير الحساب.",
        ["Completed work"] = "العمل المكتمل",
        ["Subtasks closed & published"] = "مهام فرعية مغلقة ومنشورة",
        ["Work pipeline"] = "مسار العمل",
        ["Publishing pipeline"] = "مسار النشر",
        ["Projects by status"] = "المشاريع حسب الحالة",

        // Lifecycle actions everywhere (2026-10-03, second pass)
        ["Approved, waiting to publish"] = "معتمدة، في انتظار النشر",
        ["Being worked on"] = "يجري العمل عليها",
        ["Plan approved -- the Subtasks can start."] = "تم اعتماد الخطة -- يمكن بدء المهام الفرعية.",
        ["Plan sent for Coordinator review."] = "تم إرسال الخطة لمراجعة المنسق.",
        ["Submitted work awaiting your approval"] = "أعمال مُرسلة في انتظار اعتمادك",
        ["Submitted, awaiting approval"] = "مُرسلة، في انتظار الاعتماد",
        ["Task plan"] = "خطة المهمة",
        ["{0} subtasks closed & published"] = "{0} مهمة فرعية مغلقة ومنشورة",

        // Company Overview
        ["How the company is doing right now -- across every project visible to your session."] = "وضع الشركة الآن -- عبر كل المشاريع المتاحة لك.",
        ["No projects are visible to this session."] = "لا توجد مشاريع متاحة لهذه الجلسة.",
        ["The overview is built only from projects your role and assignments allow you to see. When a project is assigned to you, its numbers appear here."] = "تُبنى النظرة العامة فقط من المشاريع التي يسمح لك دورك وإسناداتك برؤيتها. عندما يُسند إليك مشروع ستظهر أرقامه هنا.",
        ["Projects in scope"] = "المشاريع ضمن نطاقك",
        ["Task completion"] = "إنجاز المهام",
        ["{0} of {1} tasks closed & published (cancelled excluded)"] = "{0} من {1} مهمة مغلقة ومنشورة (بدون الملغاة)",
        ["Not closed or cancelled"] = "غير مغلقة أو ملغاة",
        ["Delayed tasks"] = "المهام المتأخرة",
        ["{0} past due date"] = "{0} تجاوزت موعدها",
        ["Project health"] = "صحة المشاريع",
        ["Healthy = no warning signal; Needs Attention = 1; At Risk = 2; Critical = 3 or more (SLA breach, blocked, overdue, escalation)."] = "سليم = لا توجد إشارة تحذير؛ تحتاج انتباه = إشارة واحدة؛ معرّض للخطر = إشارتان؛ حرج = 3 أو أكثر (تجاوز SLA، تعطّل، تأخر، تصعيد).",
        ["Project status"] = "حالة المشاريع",
        ["Project status distribution"] = "توزيع حالات المشاريع",
        ["Where the work is"] = "أين يقف العمل",
        ["{0}/{1} stages"] = "{0}/{1} مراحل",
        ["No stages yet"] = "لا توجد مراحل بعد",
        ["{0} overdue"] = "{0} متأخرة",
        ["Trend"] = "الاتجاه",
        ["Work intake -- tasks created per month"] = "حجم العمل الوارد -- المهام المُنشأة شهريًا",
        ["Tasks created per month"] = "المهام المُنشأة شهريًا",
        ["No tasks yet."] = "لا توجد مهام بعد.",
        ["Company growth rate, on-time delivery rate and employee performance are not shown: the system has no valid source for them yet (a task records no completion time, and there is no revenue or headcount time series behind this view). They are left out rather than estimated."] = "لا يتم عرض معدل نمو الشركة ولا معدل التسليم في الموعد ولا أداء الموظفين: لا يوجد لها مصدر صحيح في النظام بعد (المهمة لا تسجّل وقت إنجازها، ولا توجد سلسلة زمنية للإيرادات أو عدد الموظفين خلف هذه الصفحة). تُركت بدلًا من تقديرها.",
        ["Scope: a technical administrator sees every project company-wide; any other session sees exactly the projects and tasks its role and assignments already grant -- the same visibility rule the server enforces on every list, not a separate company-wide bypass."] = "النطاق: المسؤول التقني يرى كل مشاريع الشركة؛ وأي جلسة أخرى ترى فقط المشاريع والمهام التي يمنحها لها دورها وإسناداتها -- نفس قاعدة الرؤية التي يطبقها الخادم على كل قائمة، وليست تجاوزًا على مستوى الشركة.",
    };
}
