# Performance area: desktop against the web

Scope: the Performance section of the desktop program and everything it reports.
Written 2026-12-19 for the reviewer of the seven desktop areas.

**Status: picture-verified.** The web was opened as the owner in a cloud browser
and its Performance pages were read and captured; the desktop was rendered from
its real widget tree at 1440x900. The four web frames are listed at the end.
Where a field name mattered, the source is the API's own response model in
`hishamghazy-creator/gempire-backend-git` (`quality_kpi.py`, `reporting.py`,
`sla.py`).

## What the web actually shows (read from the live pages, not from strings)

| Route | The web's body |
|---|---|
| `/performance` | Three figures - completed and measurable, on-time rate, average revisions - then "By employee". **Today it shows neither: the data has no completed work, so it draws the stated empty state**, "لا يوجد عمل مكتمل بعد / لا يوجد شيء قابل للقياس بعد". |
| `/reports` | Two sections: "التقارير المُنشأة" (generated reports, with a type filter) and "تعريفات مؤشرات الأداء" (KPI, category, applicable role, definition) with the note "التعريفات بس، مفيش قيم حالية بعد." |
| `/kpi` | The eleven-column team table, then a second section "إعداد المؤشرات" listing each KPI with show/hide controls. |
| `/sla` | "إعدادات اتفاقية مستوى الخدمة (SLA)", panel "الأبعاد المُهيَّأة", empty "مفيش أهداف متعرّفة لاتفاقية مستوى الخدمة (SLA)". Its eyebrow reads **SC-43**, a ticket code left in the UI. |
| `/performance/overview` | The three cards: KPIs defined, reports, definitions. |

## Differences found, and what happened to each

| # | Difference | Class | Status |
|---|---|---|---|
| 1 | `/performance` and `/performance/overview` both opened the hub, so two menu rows opened one screen and the hub's first card looped back to itself. | bug | fixed |
| 2 | `/kpi` had no screen; the eleven-column table existed with no adapter behind it. | missing | fixed |
| 3 | `/reports` had no screen, and the KPI definitions the web shows there had no desktop home at all. | missing | fixed |
| 4 | `/sla` had no screen. | missing | fixed |
| 5 | `/performance` first drawn as KPI-definition cards. Wrong: the web's `/performance` is the metrics-and-people page, and the definitions belong on `/reports`. | bug | fixed |
| 6 | Team KPIs is refused for anyone below coordinator and the web shows that person their own row; the desktop had no fallback. | missing | fixed |
| 7 | The team table hard-coded eleven columns while the web builds them from the configured KPI list the server sends on each row, so a KPI added later would vanish. | bug | fixed - columns now come from `metrics`, with the eleven flat figures only as fallback |
| 8 | In Arabic, SLA targets rendered as "hours 4", tiers as "2#" and report timestamps reordered the date and time. | bug (RTL) | fixed with LTR isolates - the hash is kept, the number is isolated, not deleted |
| 9 | Hub card footers read "KPIs defined 6" in an Arabic interface. | styling | fixed - "6 مؤشرات", "5 تقارير", "6 تعريفات" |
| 10 | The KPI definition row printed "3 الوظيفة" - an id glued to a word. | styling | fixed - the role name is not on this endpoint, so the cell prints "كل الأدوار" or the bare id |
| 11 | The team table was drawn flat on the page while every other page sits in a card; long department names wrapped and made rows ragged. | styling | fixed - card, fixed-height cells, department may take two lines and always shows its whole word |
| 12 | Failed reads drew nothing and confirmed-empty reads drew an empty table. | missing | fixed - stated messages, and the web's own empty state |
| 13 | Register: the page mixed MSA copied from the web with colloquial written locally. The rule settled by the frames is "copy the web's string wherever one exists", which is what the copy now does. | styling | fixed |
| 14 | The web offers writes this build does not: add/hide a KPI, add a report, set an SLA target; and the `/kpi` "إعداد المؤشرات" show/hide section is not drawn. | missing | open, deliberate - write surfaces are his decision |
| 15 | The web's `/sla` eyebrow is "SC-43", a ticket code left in the UI. Not copied; logged as a web defect. | bug (web) | reported |
| 16 | "The last 30 days" on `/kpi` while the server defaults to the month so far. Both surfaces send no dates, so the numbers agree and the sentence is wrong on both. | bug (copy, both sides) | reported |
| 17 | "Currently blocked" is one of the web's `/performance` columns; the KPI row the server sends carries no blocked count, so the desktop draws five columns and says what is missing. | missing | open, needs a server field |
| 18 | The owner's later call on `/reports` copy, applied in three places. (a) The type cell prints a Latin slug on the web; the desktop now prints Arabic labels and keeps the slug on the row for filtering. (b) Every date is written in words with a 12-hour clock, never a raw ISO string. (c) The recipient cell uses the web's Latin form. | styling + copy | fixed |
| 19 | The "مكتمل وقابل للقياس" tile and the section badge above it both printed 120, so the badge looked like a second count of the same thing. The badge is now `N موظف`, which is what it counts. | bug (copy) | fixed |
| 20 | The reports type filter was built outside the state class and drew an unlabelled box. Moved inside; it now sits in the card with the web's placeholder. | bug (layout) | fixed |

## What each screen reads

| Screen | Read | Drawn |
|---|---|---|
| `/performance` | `GET /kpi/employees`, falling back to `GET /kpi/me` | Three figures, then a row per employee; the web's empty state when nothing is measurable. |
| `/kpi` | same endpoints | Columns from the configured KPI list, values from the same list, flat eleven as fallback. |
| `/reports` | `GET /reports?page_size=50`, `GET /kpis?page_size=100` | Generated reports, then KPI definitions. |
| `/sla` | `GET /sla-definitions?page_size=100` | Dimension, target, configured state, client tier, service type, "n of m configured". |
| `/performance/overview` | `/kpis`, `/reports`, `/sla-definitions`, one row each | The three cards. |

## The rail number

Owner: **18 of the web's 57 rail rows** (was 15). Account manager: **5 of 19**
(was 4). The rail cannot grow without the pages behind it; the other 39 owner
rows are other workers' areas.

## The Arabic, checked against the web's own table

The web keeps its interface Arabic in `web-erp/Localization/` on branch
`live-1.3.146-recovered`: `ArabicStrings.cs` plus fifteen partials, 3,734 keys.
Every string on these five screens was checked against it, and eighteen were
changed to the table's wording.

**Which file wins when they disagree:** `Fixes` beats `main`, and `main` beats
the `Kpi` partial. That order is not written anywhere in the code; it was read
off the live pages. `/sla` renders Fixes' empty state, `/performance` renders
Fixes' title rather than main's doubled one, and `/kpi` renders main's
`Team KPIs`, `Approved` and `Revisions` rather than the `Kpi` partial's. The
`Kpi` partial is stale against the live site: anything that reads it is wrong on
the team table, quietly.

The strings that changed, and the table value each now uses:

| Where | Was | Now (the table's value) |
|---|---|---|
| Reports, definitions eyebrow | مؤشرات الأداء الرئيسية | مؤشرات الأداء |
| Reports, `KPI` column | المؤشر | مؤشر أداء رئيسي |
| Reports, `Applicable role` | الدور المطبق | الدور المعمول به |
| Reports, loading definitions | جارٍ تحميل تعريفات مؤشرات الأداء... | جارٍ تحميل تعريفات مؤشرات الأداء الرئيسية... |
| Reports, `Generated at` column | تاريخ الإنشاء | تم الإنشاء |
| Reports, capped-page footer | يُعرض N من M تقرير. | عرض N من M |
| Reports, recipient cell | الشركة كلها | على مستوى الشركة |
| Performance, `Completed` column | مكتمل | مكتملة |
| Performance, first tile | مكتمل وقابل للقياس | مكتملة، قابلة للقياس |
| Overview, KPI count | N مؤشرات | N مؤشرات الأداء الرئيسية |
| SLA, page title | تعريفات مستوى الخدمة | إعدادات اتفاقية مستوى الخدمة (SLA) |
| SLA, empty state title | لم تُهيَّأ أبعاد اتفاقية مستوى خدمة بعد | مفيش أهداف متعرّفة لاتفاقية مستوى الخدمة (SLA) |
| SLA, empty state body | الأبعاد بتيجي من إعدادات الخادم... | لا يتم عرض أو افتراض أي هدف رقمي لاتفاقية مستوى الخدمة SLA. |
| SLA, loading | جارٍ تحميل تعريفات مستوى الخدمة... | جارٍ تحميل تعريفات اتفاقية مستوى الخدمة... |
| SLA, `Client tier` column | شريحة العميل | مستوى العميل |
| SLA, state cells | مهيأ / غير مهيأ | مُهيَّأ / غير مُهيَّأ |
| SLA, tier filter | كل الشرائح | كل التصنيفات |
| SLA, service filter | كل الخدمات | كل أنواع الخدمة |

Two strings stay the desktop's own because the table has no key for them and
never can: the twelve month names (the web prints raw ISO dates, so it has no
month keys) and the five report type labels (the web prints the Latin slug).
Both are logged here as desktop-owned, and the server carrying a label later
makes the map a fallback rather than the owner.

One word the table and the live page disagree on: the table carries a damma on
مُقاسة in the performance description, and the live `/performance` page renders
it without one. The desktop matches the live page, because the page is what
ships.

## The `/reports` strings, exactly

The web prints a Latin slug in the type column (`monthly_ops`, `client_perf`,
`payroll_summary`, `sla_compliance`, `revenue`). The owner's call: the label is
Arabic, Latin only for the acronym, and an unknown slug is shown with its
underscores opened rather than hidden.

| Slug | Label drawn |
|---|---|
| `monthly_ops` | العمليات الشهرية |
| `client_perf` | أداء العميل |
| `payroll_summary` | ملخص الرواتب |
| `sla_compliance` | الالتزام بـ SLA |
| `revenue` | الإيرادات |
| anything else | the slug with `_` replaced by a space |

Dates: `1 نوفمبر 2026` / `1 November 2026`. A moment adds the time after a
comma in a 12-hour clock: `1 ديسمبر 2026، 6:12 ص` / `1 December 2026, 6:12 AM`.
The day and the clock time each sit in their own LTR isolate, so an Arabic line
keeps `1` first at the right instead of pushing the numeral to the far end.

Recipient: the web's own form, Latin and lowercase, `client 7` / `employee 12`,
isolated the same way. `الشركة كلها` (the whole company) stays Arabic because it
is a word, not a reference.

This map lives on the desktop because the server sends the slug only. If the
server ever carries a label, the desktop's map is the fallback, not the owner -
the divergence is logged here so the next person knows which side to change.

## Evidence

Desktop frames, rendered by `app/test/performance/performance_pages_render_test.dart`
(each capture is gated by an environment variable):

- `PERF_0_HUB_AR` hub · `PERF_1_KPI_EMPTY_AR` and `PERF_1_KPI_AR` KPI & Performance
  (empty state, then with completed work) · `PERF_1_KPI_EN` its left-to-right body ·
  `PERF_2_REPORTS_AR`, `PERF_2_REPORTS_EMPTY_AR` Reports · `PERF_3_SLA_AR` SLA ·
  `PERF_4_TEAMKPI_AR`, `PERF_4_TEAMKPI_MINE_AR` Team KPIs, manager and non-manager.

Web frames, captured signed in as the owner:

- `/performance` (empty state) · `/reports` (both sections) · `/kpi` (eleven
  columns and the setup section) · `/sla` (0 dimensions, and the SC-43 eyebrow).

## Not reached

- The configurable KPI list's show/hide section (a write surface).
- "Currently blocked" per employee (no server field).
