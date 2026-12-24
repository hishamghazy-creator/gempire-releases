namespace Gempire.Web.Localization;

// Arabic text fixes from the 2026-12-17 text audit (Hisham: English blocks on
// Arabic screens, wrong refusals, drift from the names he set).
//
// This map is consulted FIRST in Loc.TryGet, so a key that already lives in an
// older ArabicStrings* map is overridden here without touching that file. Two
// rules for anything added here:
//   - Egyptian Arabic that reads like a person wrote it, not a literal
//     translation of the English key.
//   - Technical terms, column names and product names stay English (SLA, KPI,
//     endpoint, بورد -> ورك ستيشن per Hisham, 2026-12-06).
public static class ArabicStringsFixes
{
    public static readonly Dictionary<string, string> Map = new(StringComparer.Ordinal)
    {
        // ---- Missing keys: English was falling through to the screen ----
        // Settings > board columns
        ["The board's columns. Adding, renaming or removing a stage happens here, never on the board, and only the owners can do it."] = "أعمدة البورد. إضافة أو تعديل أو حذف مرحلة بتتعمل من هنا، مش من البورد، وللمالكين بس.",
        // Settings > change password
        ["Changing your password signs out every other active session for this account; this one stays signed in."] = "تغيير كلمة المرور بيخرجك من كل الجلسات التانية للحساب ده، والجلسة دي بتفضل مفتوحة.",
        ["The current password is wrong."] = "كلمة المرور الحالية غلط.",
        // Sign-in
        ["The username or password is wrong."] = "اسم المستخدم أو كلمة المرور غلط.",
        ["Username or email"] = "اسم المستخدم أو البريد",
        ["Username"] = "اسم المستخدم",
        ["Resolved from {0}."] = "بيتحدد من {0}.",
        ["Set by an administrator in the Control Panel. You can't change it from here."] = "بيتحدد من مسؤول في لوحة التحكم، ومش بتقدر تغيّره من هنا.",
        // Home quick card (he renamed the section to ورك ستيشن)
        ["Every post in its stage: open the board"] = "كل بوست في مرحلته، افتح البورد",
        // Employees
        ["Base salary (EGP)"] = "الراتب الأساسي (ج.م)",
        ["Registered"] = "مُسجَّل",
        ["Edit hire details"] = "تعديل بيانات التعيين",
        ["Save hire details"] = "حفظ بيانات التعيين",
        ["Edit salary"] = "تعديل الراتب",
        ["Save salary"] = "حفظ الراتب",
        ["Last raise date"] = "تاريخ آخر زيادة",
        ["Leader:"] = "المسؤول:",
        ["Department leaders | G-Empire ERP"] = "مسؤولو الأقسام | G-Empire ERP",
        ["Nobody active in this department."] = "مفيش حد شغال في القسم ده.",
        ["This makes {0} the leader of this department. Whoever led it before goes back to member. Leadership is recorded with its date; nothing is deleted."] = "{0} هيبقى مسؤول القسم ده. اللي كان مسؤول قبله يرجع عضو. المسؤولية بتتسجل بتاريخها، ومفيش حاجة بتتمسح.",
        ["This removes the leadership from {0}; they stay a member. The old leadership is closed with its date."] = "ده بيشيل المسؤولية من {0}، ويفضل عضو. المسؤولية القديمة بتتقفل بتاريخها.",
        ["Who leads each department. Setting a new leader returns the old one to a member; the old leadership is closed with its date."] = "مين مسؤول كل قسم. لما تحدد مسؤول جديد، القديم يرجع عضو، والمسؤولية القديمة بتتقفل بتاريخها.",
        // Control panel
        ["Control panel"] = "لوحة التحكم",
        ["Which navigation modules employees see by default -- per role and per department. What ONE employee sees is set only in Access Permissions. This never decides what anyone is allowed to do: every endpoint enforces authorization separately."] = "الموديولات اللي بتظهر في القائمة افتراضيًا — حسب الدور وحسب القسم. اللي موظف واحد بيشوفه بيتحدد في صلاحيات الوصول بس. ده مش بيحدد حد مسموح له يعمل إيه: كل endpoint بيتحقق من الصلاحية لوحده.",
        // Clients
        ["Add a service for this client"] = "ضيف خدمة للعميل ده",
        ["Load the service list"] = "حمّل قائمة الخدمات",
        ["The service list could not be loaded."] = "قائمة الخدمات ما اتحملتش.",
        ["This project has no account manager yet. Set one first, then add the card."] = "المشروع ده لسه مفيش له مدير حساب. حدد واحد الأول، وبعدين ضيف الكارت.",
        ["Client since {0}"] = "عميل من {0}",
        // Requests
        ["Couldn't load the requests."] = "مقرناش نجيب الطلبات.",
        ["Everyone"] = "الكل",
        ["HR"] = "الموارد البشرية",
        ["How long"] = "المدة",
        ["View all"] = "شوف الكل",
        // Attendance / office code
        ["Add my current address"] = "ضيف عنواني الحالي",
        ["Add this network"] = "ضيف الشبكة دي",
        ["Allow this address"] = "اسمح بالعنوان ده",
        ["New screen key"] = "كود شاشة جديد",
        ["New screen key made. The old one stops working now."] = "اتعمل كود شاشة جديد. القديم بطّل يشتغل من دلوقتي.",
        ["No address was seen"] = "مفيش عنوان ظهر",
        ["no address was seen"] = "مفيش عنوان ظهر",
        ["inside a saved network"] = "جوه شبكة محفوظة",
        ["not in any saved network"] = "مش جوه أي شبكة محفوظة",
        ["your address is inside it now"] = "عنوانك جواها دلوقتي",
        ["Office address or block, e.g. 41.32.10.0/24"] = "عنوان المكتب أو البلوك، مثال 41.32.10.0/24",
        ["Office network address"] = "عنوان شبكة المكتب",
        ["Office code"] = "كود المكتب",
        ["Office code | G-Empire ERP"] = "كود المكتب | G-Empire ERP",
        ["Office code: off"] = "كود المكتب: مقفول",
        ["Office code: on"] = "كود المكتب: شغال",
        ["The office code is switched off."] = "كود المكتب مقفول.",
        ["Office screen"] = "شاشة المكتب",
        ["Open the office screen"] = "افتح شاشة المكتب",
        ["Paste the screen key once. It is in Attendance settings, in the office code block."] = "الصق كود الشاشة مرة واحدة. موجود في إعدادات الحضور، جوه بلوك كود المكتب.",
        ["Reading the code..."] = "بيقرا الكود...",
        ["Recently refused punches"] = "محاولات حضور مرفوضة قريب",
        ["Saved networks"] = "الشبكات المحفوظة",
        ["Screen key"] = "كود الشاشة",
        ["Screen key (paste it on the office screen, or use the link above):"] = "كود الشاشة (الصقه على شاشة المكتب، أو استخدم اللينك اللي فوق):",
        ["Seconds per code"] = "ثواني لكل كود",
        ["Set how long a code lasts"] = "حدد مدة صلاحية الكود",
        ["Show the code"] = "إظهار الكود",
        ["Show the people"] = "إظهار الموظفين",
        ["Switch the code off"] = "اقفل الكود",
        ["Switch the code on"] = "شغّل الكود",
        ["That did not go through. Try again."] = "ما اتنفذش. حاول تاني.",
        ["That is not a valid address or block. Type something like 41.32.10.0/24."] = "العنوان أو البلوك ده مش صح. اكتب حاجة زي 41.32.10.0/24.",
        ["That saved network is no longer there. Reload the page."] = "الشبكة المحفوظة دي مش موجودة خلاص. اعمل تحديث للصفحة.",
        ["That screen key was not accepted."] = "كود الشاشة ده مرفوض.",
        ["The 6 digits on the office screen."] = "الـ6 أرقام اللي على شاشة المكتب.",
        ["Punch not recorded. Reason: session_expired -- your sign-in has ended. Sign in again and punch."] = "الحضور ما اتسجلش. السبب: الجلسة خلصت. سجّل الدخول تاني واضرب حضور.",

        // ---- KPI metric labels the server sends in English ----
        ["Average delay"] = "متوسط التأخير",
        ["Average score"] = "متوسط التقييم",
        ["Late & open"] = "متأخر ومفتوح",
        ["On-time %"] = "معدل الالتزام بالوقت",
        ["KPIs defined"] = "مؤشر متعرّف عليه",
        ["KPI definitions"] = "تعريفات مؤشرات الأداء",

        // ---- Wording he called out ----
        ["Filters"] = "الفلاتر",
        ["Work Station"] = "ورك ستيشن",
        ["Work Station | G-Empire ERP"] = "ورك ستيشن | G-Empire ERP",
        ["Production board"] = "ورك ستيشن",
        ["Production Board"] = "ورك ستيشن",
        ["Starred"] = "المعلّمة بنجمة",
        ["All clear"] = "مفيش حاجة مسندة ليك",
        ["KPI & Performance"] = "مؤشرات الأداء",
        ["KPI & Performance | G-Empire ERP"] = "مؤشرات الأداء | G-Empire ERP",
        ["My monthly payslips"] = "قسائم مرتبي الشهرية",
        ["Monthly payslips and penalties"] = "قسائم المرتب الشهرية والجزاءات",
        ["Deleted employees wait here. Their history, payroll and payslips are kept. You can bring someone back. Only an Owner can remove someone for good."] = "الموظفين المحذوفين بيستنوا هنا. تاريخهم ومرتباتهم وقسائمهم محفوظة. تقدر ترجّع أي حد. وبس المالك يقدر يمسح حد نهائيًا.",
        ["report(s)"] = "تقارير",
        ["definition(s)"] = "تعريفات",
        ["dimension(s)"] = "أبعاد",
        ["provider(s) available"] = "مزوّدين متاحين",
        ["employees"] = "موظف",
        ["No SLA dimensions configured yet"] = "مفيش أهداف متعرّفة لاتفاقية مستوى الخدمة (SLA)",
        ["Definitions only -- this schema has no live current-value column, so no numeric figure is shown or invented."] = "التعريفات بس، مفيش قيم حالية بعد.",
        ["Departments are configurable, not hard-coded (Blueprint §2.6). An Inactive department cannot receive new assignments, but its history, employees, and audit trail stay intact (§2.21)."] = "الأقسام قابلة للتعديل من النظام. القسم غير النشط مايستقبلش تكليفات جديدة، لكن سجله وموظفيه وأثر التدقيق بتفضل زي ما هي.",
        ["Assembling Work Station -- pulling every visible project's workflow and task state..."] = "بنجهّز ورك ستيشن — بنحمّل سير العمل والمهام لكل مشروع ظاهر...",
        ["Assembling the company overview -- pulling every visible project's workflow, tasks, and SLA state..."] = "بنجهّز نظرة الشركة العامة — بنحمّل سير العمل والمهام وحالة SLA لكل مشروع ظاهر...",
        ["Assembling your projects -- pulling workflow, tasks, and SLA state..."] = "بنجهّز مشاريعك — بنحمّل سير العمل والمهام وحالة SLA...",

        ["Audit"] = "السجل",
        ["{0} providers · {1} on"] = "{0} مزوّدين · {1} شغّالين",
        ["Internal user #{0}"] = "مستخدم داخلي #{0}",
        ["Client contact"] = "جهة اتصال عميل",
        ["Client contact #{0}"] = "جهة اتصال عميل #{0}",
        ["Revenue − Expenses − Adjustments"] = "الإيراد − المصروف − التسويات",
        ["Rejected expense"] = "مرفوض",
        ["From (payer)"] = "مِن مين",
        ["the system default"] = "الإعداد الافتراضي للنظام",
        ["Which database this environment is actually connected to, its migration state, and real record counts for the core business tables."] = "قاعدة البيانات اللي البيئة دي متوصلة بيها فعلًا، وحالة الـ migrations، وأعداد السجلات الحقيقية في جداول الشغل الأساسية.",
        ["The canonical list of G-Empire service lines, and which Departments are relevant to each. These mappings are advisory: they help filter choices in the workspace, and the Account Manager still picks the Department for each Stage directly."] = "قائمة خطوط خدمات G-Empire، والأقسام المرتبطة بكل خط. الربط ده استرشادي: بيساعد في تصفية الاختيارات جوه مساحة العمل، ومدير الحساب لسه بيحدد القسم لكل مرحلة بنفسه.",
        ["Runs a real pg_dump against the live database now. It is only reported as succeeded when a real file with real content exists afterward."] = "بيعمل نسخة احتياطية حقيقية من قاعدة البيانات على طول. ومش بيتقال إنها نجحت غير لما يكون فيه ملف حقيقي فيه بيانات فعلًا.",
        ["On-time delivery is measured from the task's completion time, recorded only from when that field was added, so older tasks have no completion moment to measure."] = "التسليم في الوقت بيتقاس من وقت إنجاز المهمة، والوقت ده بيتسجل من ساعة ما الحقل ده اتضاف بس، فالمهام القديمة مفيش لها وقت إنجاز يتقاس.",

        // ---- Workspace module names and descriptions (server strings) ----
        ["Tasks, Operations Pipeline, Cancellations, Approvals, Publishing Station."] = "المهام، خط سير التشغيل، الإلغاءات، الاعتمادات، محطة النشر.",
        ["Clients, Services, Projects, Complaints."] = "العملاء، الخدمات، المشاريع، الشكاوى.",
        ["Employees, Hiring."] = "الموظفين، التوظيف.",
        ["Communication Center, Notifications."] = "مركز التواصل، الإشعارات.",
        ["Invoices, Payments, Expenses, Payroll, Financial Periods, Financial Reports."] = "الفواتير، المدفوعات، المصروفات، الرواتب، الفترات المالية، التقارير المالية.",
        ["KPI & Performance, Reports, SLA."] = "مؤشرات الأداء، التقارير، SLA.",
        ["Privileged system administration: organization, accounts, security, audit."] = "إدارة النظام للمسؤولين: الهيكل، الحسابات، الأمان، سجل التدقيق.",
        ["Employee login identity, credential provisioning, password resets, and technical administrator status."] = "بيانات دخول الموظف، إنشاء الحساب، إعادة تعيين كلمة المرور، وحالة المسؤول التقني.",
        ["Work"] = "الشغل",
        ["People"] = "الأفراد",
        ["Buckets"] = "الفئات",
        ["{0} pending"] = "{0} في الانتظار",
        // audit entity types
        ["workflow stage instance"] = "مرحلة سير عمل",
        ["workflow instance"] = "سير عمل",
        ["backup run"] = "نسخة احتياطية",
        ["stored file"] = "ملف",
        ["app user"] = "موظف",
        // ---- Units that read wrong after a number ----
        ["tasks · one"] = "مهمة واحدة",
        ["times · one"] = "مرة واحدة",
        ["employees · one"] = "موظف واحد",
        ["departments · one"] = "قسم واحد",
        ["posts · one"] = "بوست واحد",
        ["reports · one"] = "تقرير واحد",
        ["definitions · one"] = "تعريف واحد",
        ["dimensions · one"] = "هدف واحد",
        // ---- Changing your own username (Hisham, Dec 17 2026) ----
        ["Change username"] = "تغيير اسم المستخدم",
        ["New username"] = "اسم المستخدم الجديد",
        ["Username rules"] = "اسم المستخدم من 3 إلى 32 حرفًا: حروف أو أرقام أو نقطة أو شرطة أو شرطة سفلية.",
        ["Username changed. Your other devices were signed out."] = "تم تغيير اسم المستخدم، وتم تسجيل الخروج من أجهزتك الأخرى.",
        ["Changing your username or your password signs out your other devices. This one stays signed in."] = "تغيير اسم المستخدم أو كلمة المرور يسجّل الخروج من أجهزتك الأخرى. هذا الجهاز يفضل مسجلًا.",
    };
}
