# The web rail, transcribed (reference for the desktop shell)

Source: photographs of the live web at 1440, taken 2026-12-17 and sent by the
user through the assistant. Owner rail and account-manager rail, Arabic and
English. This file is a transcription for checking, not a source of truth: the
rail the desktop draws must come from the server's section list, and these
labels are what the server's labels will be checked against.

Two spellings that differ between the two photographs are marked below. They
are the reason the labels have to come from one place: the same web build shows
two different spellings of the same menu item.

The rulings, so the check does not have to reopen them (owner's decision,
2026-12-17):

- Group two is **ورك ستيشن**. ورش ستين is a web defect to be fixed in the web,
  not a spelling the desktop copies.
- The HR logins item is **آخر دخول للموظفين**, with the madda. The version
  without it is misspelled Arabic, and the same defect treatment applies.

When the server's labels arrive, diff them against this file and report every
disagreement as a list. Do not pick a winner inside the desktop.

## Owner rail, 57 items in 8 groups, in order

| # | Arabic | English | children |
|---|---|---|---|
| 1 | الرئيسية | Home | لوحة التحكم / Dashboard |
| 2 | ورك ستيشن (manager photo: ورش ستين) | Workstation | خط السير / Pipeline · أعمال اليوم / My Day · تدفق المشاريع / Projects stream |
| 3 | مشاريعي | My Projects | العملاء / Clients · المشاريع / Projects · الخدمات / Services |
| 4 | الموارد البشرية | Human Resources | نظرة عامة / Overview · بصمة الحضور / Attendance punch · الأقسام / Departments · الموظفون / Employees · كارت الموظف / My Employee Card · آخر دخول للموظفين (manager photo: أخر) / Employee logins |
| 5 | المالية | Finance | نظرة عامة / Overview · الفواتير / Invoices · المدفوعات / Payments · المصروفات / Expenses · فئات المصروفات / Expense categories · الرواتب / Payroll · سجلات الرواتب / Payroll records · المكافآت / Bonuses · الخصومات / Deductions · السلف / Advances · الفترات المالية / Financial Periods · التقارير المالية / Financial Reports · تقرير المستحقات / Receivables report · تقرير أعمار الديون / Aging report · تقرير الإيرادات / Revenue report · تقرير المصروفات / Expenses report |
| 6 | الأداء | Performance | نظرة عامة / Overview · مؤشرات الأداء / KPI & Performance · التقارير / Reports · SLA / SLA · مؤشرات الفريق / Team KPIs · إجازة / Leave |
| 7 | لوحة التحكم | Control Panel | نظرة عامة / Overview · خطوط الخدمة / Service Lines · أذونات الوصول / Access Permissions · الحسابات والأمان / Accounts & Security · المسميات الوظيفية / Job titles · إعدادات التواصل / Communication Settings · النسخ الاحتياطي والاستعادة / Backup & Recovery · جدولة النسخ الاحتياطي / Backup schedule · وحدات مساحة العمل / Workspace modules · النظام والبيانات / System & Data · التصعيدات / Escalations · المتابعات / Follow-ups · استثناءات الإسناد / Assignment Exceptions · الصلاحيات المالية / Financial Permissions · سجل التدقيق / Audit Log |
| 8 | التواصل | Communication | مركز التواصل / Communication Center · البريد الداخلي / Internal Mail · إشعارات التواصل / Communication notifications · المحادثات المؤرشفة / Archived rooms · سياسات التواصل / Communication policies · مزودو الاجتماعات / Meeting providers |

Foot of the rail: الإعدادات / Settings, then a hairline and the version line.

## The account-manager rail, 19 items in 6 groups

Same eight groups minus المالية and لوحة التحكم, and with three fewer HR items
(نظرة عامة, الأقسام, الموظفون absent) and two fewer Performance items. Which
items a person gets is the server's decision, which is why the desktop asks.

## The version line

Every photograph says 1.3.144. An earlier note in this file claimed the tallest
owner shot said 1.3.146; that was a misread of the whole 3014-pixel image shrunk
into a thumbnail, and reading the foot at 4x shows 1.3.144. There is no 1.3.146.

The web's foot is not a build constant: the app fetches `/version.json` on every
load and prints what it says. So the desktop does exactly the same - fetch that
file from the site, show it, keep the last one it saw if a fetch fails, and never
show a number of its own. The two then cannot disagree. The build number of the
desktop itself belongs in About and in the updater, not in the rail's foot.

## Drawing notes read off the photographs

- Group row: icon, label, chevron at the inline-end (left, in Arabic). Label is
  bold, sentence case, not uppercase.
- Child row: icon, label, no chevron, muted colour, indented under the group.
- Collapsed groups keep their chevron pointing at the start of the line; the
  sideways chevrons in the photographs are a stylesheet artefact of forcing
  groups open for the shot, not a state to copy.
- Settings is an underlined link, not a row with an icon.
- Version line sits under a hairline at the foot, muted, small.
