// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gempire_sync/gempire_sync.dart';

import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../strings.dart' show arDate;
import '../finance/finance_widgets.dart';
import '../hr/hr_data.dart';
import '../hr/hr_widgets.dart';
import 'control_panel_kit_a.dart';

/// لوحة التحكم: the privileged administration hub, card for card with the web's
/// `/control-panel`.
///
/// The four figures at the top and the line under each card are read from the
/// same endpoints the web calls - `/internal/employees`, `/departments`,
/// `/assignment-exceptions`, `/service-lines`, `/organizational-roles` and
/// `/audit-events` - so a number here and the same number on the web are the
/// same row on the server, not two counts that drift apart.
///
/// A card whose page this build does not carry is drawn without a press: the
/// shell already leaves those routes out of the rail, and a card that opens a
/// stated gap would be the same mistake in a different shape.
class ControlPanelPage extends StatefulWidget {
  const ControlPanelPage({
    super.key,
    required this.api,
    required this.onOpen,
    this.hasScreen,
  });

  final PageApi api;
  final ValueChanged<String> onOpen;
  final bool Function(String route)? hasScreen;

  @override
  State<ControlPanelPage> createState() => _ControlPanelPageState();
}

/// One row of `GET /audit-events`.
class _AuditRow {
  const _AuditRow({
    required this.occurredAt,
    required this.actor,
    required this.action,
    required this.entity,
  });

  final String occurredAt;
  final String actor;
  final String action;
  final String entity;

  static _AuditRow fromJson(Object? json) {
    final map = json is Map ? json.cast<String, dynamic>() : const <String, dynamic>{};
    final actorType = '${map['actor_type'] ?? ''}';
    final actorId = map['actor_user_id'];
    final entityType = '${map['related_entity_type'] ?? ''}';
    final entityId = map['related_entity_id'];
    return _AuditRow(
      occurredAt: '${map['occurred_at'] ?? ''}',
      // The web prints the actor in English on both language settings, so the
      // same two words are used here instead of inventing an Arabic actor.
      actor: actorType == 'internal_user'
          ? 'Internal user #${actorId ?? ''}'
          : actorType.isEmpty
          ? ''
          : actorType[0].toUpperCase() + actorType.substring(1),
      action: '${map['action'] ?? ''}',
      entity: entityId == null ? entityType : '$entityType #$entityId',
    );
  }
}

class _ControlPanelPageState extends State<ControlPanelPage> {
  bool _loading = true;
  String? _failure;
  List<EmployeeRow>? _employees;
  List<DepartmentRow>? _departments;
  List<({int id, String name})> _roles = const [];
  List<({int id, String name})> _serviceLines = const [];
  int? _openExceptions;
  List<_AuditRow>? _audit;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant ControlPanelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.api, widget.api)) unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final results = await Future.wait([
      widget.api.get('/internal/employees'),
      widget.api.get('/departments'),
      widget.api.get('/organizational-roles'),
      widget.api.get('/service-lines'),
      widget.api.get('/assignment-exceptions', query: const {'resolved': 'false'}),
      widget.api.get('/audit-events', query: const {'page': '1', 'page_size': '10'}),
    ]);
    if (!mounted) return;
    final employees = results[0];
    final departments = results[1];
    final roles = results[2];
    final lines = results[3];
    final exceptions = results[4];
    final audit = results[5];
    setState(() {
      final items = employees.map?['items'];
      _employees = items is List
          ? [for (final row in items) EmployeeRow.fromJson(row)]
          : null;
      _departments = departments.ok && departments.list != null
          ? [for (final row in departments.list!) DepartmentRow.fromJson(row)]
          : null;
      _roles = [
        for (final row in roles.list ?? const [])
          if (row is Map && row['role_id'] is int)
            (id: row['role_id'] as int, name: '${row['role_name'] ?? ''}'),
      ];
      _serviceLines = [
        for (final row in lines.list ?? const [])
          if (row is Map && row['service_line_id'] is int)
            (
              id: row['service_line_id'] as int,
              name: '${row['name'] ?? ''}',
            ),
      ];
      _openExceptions = exceptions.ok
          ? (exceptions.list ?? const []).length
          : null;
      final auditItems = audit.map?['items'];
      _audit = auditItems is List
          ? [for (final row in auditItems) _AuditRow.fromJson(row)]
          : null;
      _loading = false;
      _failure = employees.kind == ApiResultKind.unauthorized
          ? null
          : employees.ok
          ? null
          : failureSentence(employees);
    });
  }

  /// The sentence a failed read is worth. The page still draws what it has.
  String? failureSentence(ApiResult result) => switch (result.kind) {
    ApiResultKind.offline => 'لا يوجد اتصال. الصفحة بتعرض آخر بيانات وصلت.',
    ApiResultKind.unauthorized => 'الجلسة انتهت. سجّل الدخول تاني.',
    ApiResultKind.notFound => 'الصفحة مش موجودة على السيرفر.',
    _ => 'السيرفر رفض الطلب${result.status == null ? '' : ' (${result.status})'}.',
  };

  bool _opens(String route) => widget.hasScreen?.call(route) ?? true;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    String t(String ar, String en) => rtl ? ar : en;

    final employees = _employees;
    final departments = _departments;
    final activeEmployees = employees?.where((e) => e.isActive).length;
    final admins = employees?.where((e) => e.isAdmin).length;
    final activeDepartments = departments?.where((d) => d.isActive).length;

    String count(int? value, String ar, String en) =>
        value == null ? t('غير متاح', 'Unavailable') : '$value ${t(ar, en)}';
    String figure(int? value) =>
        value == null ? t('غير متاح', 'Unavailable') : '$value';

    // The web opens this page on its own gold band, not on the shared page
    // header: the band carries the mark, the eyebrow, the title and the
    // description on the gold, and the whole page is built around it. That is
    // this page's identity, so it is drawn here rather than inherited.
    return Material(
      color: DesktopTokens.canvas,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DesktopTokens.space32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Banner(
              eyebrow: t('إدارة النظام', 'System administration'),
              title: t('لوحة التحكم', 'Control Panel'),
              description: t(
                'المؤسسة والأدوار والأقسام وحسابات الموظفين والأمان والتدقيق — طبقة الإدارة المميزة في G-Empire، المنفصلة عن شاشات التشغيل اليومية. كل إجراء هنا يُطبَّق ويُدقَّق على مستوى الخادم.',
                'The organization, roles, departments, employee accounts, security and audit — the privileged administration layer of G-Empire, separate from the day-to-day screens. Every action here is applied and audited on the server.',
              ),
            ),
            const SizedBox(height: DesktopTokens.space20),
          if (_failure != null) ...[
            HrNote(_failure!, color: DesktopTokens.warning),
            const SizedBox(height: DesktopTokens.space16),
          ],
          IntrinsicHeight(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Kpi(
                  label: t('الموظفون', 'Employees'),
                  value: figure(employees?.length),
                  meta: employees == null
                      ? t('العدد غير متاح', 'Count unavailable')
                      : t(
                          '${activeEmployees ?? 0} نشط، ${(employees.length - (activeEmployees ?? 0))} غير نشط',
                          '${activeEmployees ?? 0} active, ${employees.length - (activeEmployees ?? 0)} inactive',
                        ),
                ),
              ),
              const SizedBox(width: DesktopTokens.space20),
              Expanded(
                child: _Kpi(
                  label: t('المسؤولون التقنيون', 'Technical administrators'),
                  value: figure(admins),
                  meta: t('أعلى صلاحية في G-Empire', 'The highest authority in G-Empire'),
                ),
              ),
              const SizedBox(width: DesktopTokens.space20),
              Expanded(
                child: _Kpi(
                  label: t('الأقسام', 'Departments'),
                  value: figure(departments?.length),
                  meta: count(activeDepartments, 'نشط', 'active'),
                ),
              ),
              const SizedBox(width: DesktopTokens.space20),
              Expanded(
                child: _Kpi(
                  label: t('فتح استثناءات التكليف', 'Open assignment exceptions'),
                  value: figure(_openExceptions),
                  meta: t('بانتظار إعادة الإسناد يدويًا', 'Waiting for manual reassignment'),
                ),
              ),
            ],
          ),
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('الهوية', 'Identity'),
            title: t('المستخدمون والموظفون', 'Users and employees'),
            tiles: [
              HrTile(
                title: t('الموظفون والحسابات', 'Employees and accounts'),
                description: t(
                  'دليل الموظفين والهوية وبيانات الدخول والجلسات وحالة المسؤول التقني.',
                  'The employee directory, identity, sign-in details, sessions and technical-administrator state.',
                ),
                footer: employees == null
                    ? t('العدد غير متاح', 'Count unavailable')
                    : t(
                        'الإجمالي ${employees.length} · نشط ${activeEmployees ?? 0} · مسؤول تقني ${admins ?? 0}',
                        'Total ${employees.length} · active ${activeEmployees ?? 0} · technical admin ${admins ?? 0}',
                      ),
                onPressed: _opens('/employees')
                    ? () => widget.onOpen('/employees')
                    : null,
              ),
              HrTile(
                title: t('الوصول', 'Access'),
                description: t(
                  'هوية الدخول والأدوار والقسم لكل موظف في مكان واحد -- للمسؤول التقني فقط.',
                  'Sign-in identity, role and department for every employee in one place — for the technical administrator only.',
                ),
                footer: t('الحسابات والأمان', 'Accounts and security'),
                onPressed: _opens('/access') ? () => widget.onOpen('/access') : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('الهيكل', 'Structure'),
            title: t('الهيكل التنظيمي', 'Organization'),
            tiles: [
              HrTile(
                title: t('الأقسام والأدوار', 'Departments and roles'),
                description: t(
                  'إعداد الأقسام وتعيين التسلسل الأساسي من المالك إلى عضو الفريق.',
                  'Set up departments and the basic chain from the owner down to the team member.',
                ),
                footer: departments == null
                    ? t('العدد غير متاح', 'Count unavailable')
                    : t(
                        '${departments.length} قسم · ${activeDepartments ?? 0} نشط',
                        '${departments.length} departments · ${activeDepartments ?? 0} active',
                      ),
                onPressed: _opens('/organization/departments')
                    ? () => widget.onOpen('/organization/departments')
                    : null,
              ),
              HrTile(
                title: t('خطوط الخدمة', 'Service lines'),
                description: t(
                  'قائمة خطوط الخدمة الأساسية والأقسام/أنواع سير العمل ذات الصلة بكل منها.',
                  'The company’s service lines and the departments or workflow types each one relates to.',
                ),
                footer: _serviceLines.isEmpty
                    ? t('مفيش خطوط خدمة', 'No service lines')
                    : t(
                        '${_serviceLines.length} خط خدمة',
                        '${_serviceLines.length} service lines',
                      ),
                onPressed: _opens('/control-panel/service-lines')
                    ? () => widget.onOpen('/control-panel/service-lines')
                    : null,
              ),
              HrTile(
                title: t('المسميات الوظيفية', 'Job titles'),
                description: t(
                  'الوظائف التي يمكن أن يشغلها الأشخاص. ضع الشخص في وظيفة من صفحة الموظف.',
                  'The jobs a person can hold. Put a person in a job from the employee page.',
                ),
                footer: _roles.isEmpty
                    ? t('مفيش أدوار', 'No roles')
                    : t('${_roles.length} دور', '${_roles.length} roles'),
                onPressed: _opens('/control-panel/roles')
                    ? () => widget.onOpen('/control-panel/roles')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('الاستمرارية', 'Continuity'),
            title: t('الإسناد والنطاق', 'Assignment and scope'),
            tiles: [
              HrTile(
                title: t('استثناءات الإسناد', 'Assignment exceptions'),
                description: t(
                  'تكليفات مهام تُركت مفتوحة بسبب موظف معطَّل، بانتظار إعادة الإسناد يدويًا.',
                  'Task assignments left open by a deactivated employee, waiting for manual reassignment.',
                ),
                footer: _openExceptions == null
                    ? t('العدد غير متاح', 'Count unavailable')
                    : _openExceptions == 0
                    ? t('لا يوجد مفتوح', 'None open')
                    : t('$_openExceptions مفتوح', '$_openExceptions open'),
                onPressed: _opens('/assignment-exceptions')
                    ? () => widget.onOpen('/assignment-exceptions')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('المالية', 'Finance'),
            title: t('صلاحيات المالية', 'Financial permissions'),
            tiles: [
              HrTile(
                title: t(r'الصلاحيات المالية', 'Financial permissions'),
                description: t(
                  'صلاحية المالية مستقلة عن الدور التشغيلي -- امنح كل مستخدم ما يحتاجه فقط.',
                  'Financial permission is separate from the operational role — give each user only what they need.',
                ),
                footer: t('المستخدم · المنح', 'User · grants'),
                onPressed: _opens('/finance/permissions')
                    ? () => widget.onOpen('/finance/permissions')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('مساحة العمل', 'Workspace'),
            title: t('مساحة العمل والتواصل', 'Workspace and communication'),
            tiles: [
              HrTile(
                title: t('إعدادات التواصل', 'Communication settings'),
                description: t(
                  'مزودو الاجتماعات وسياسة التواصل على مستوى الشركة -- تفعيل الميزات والمرفقات والتسجيل والاحتفاظ والحذف.',
                  'Meeting providers and the company-wide communication policy — features, attachments, recording, retention and deletion.',
                ),
                footer: t('المزودون · السياسة', 'Providers · policy'),
                onPressed: _opens('/control-panel/communication')
                    ? () => widget.onOpen('/control-panel/communication')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('الأمان', 'Security'),
            title: t('الأمان والبيانات', 'Security and data'),
            tiles: [
              HrTile(
                title: t('النسخ الاحتياطي والاستعادة', 'Backup and restore'),
                description: t(
                  'نسخ احتياطي يدوي ومجدول لقاعدة البيانات، والسجل، واسترجاع موثّق مشروط بالتأكيد -- للمالك فقط.',
                  'Manual and scheduled database backups, the log, and a restore that requires confirmation — owner only.',
                ),
                footer: t('للمالك فقط', 'Owner only'),
                onPressed: _opens('/control-panel/backup')
                    ? () => widget.onOpen('/control-panel/backup')
                    : null,
              ),
              HrTile(
                title: t('النظام والبيانات', 'System and data'),
                description: t(
                  'قاعدة البيانات المتصلة بها هذه البيئة، وحالة الترحيلات، وأعداد صفوف جداول الأعمال الفعلية.',
                  'The database this environment is connected to, the state of the migrations, and the real row counts.',
                ),
                footer: t('قاعدة البيانات · الترحيلات', 'Database · migrations'),
                onPressed: _opens('/control-panel/system')
                    ? () => widget.onOpen('/control-panel/system')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('المساءلة', 'Accountability'),
            title: t('المساءلة', 'Accountability'),
            tiles: [
              HrTile(
                title: t('سجل التدقيق', 'Audit log'),
                description: t(
                  'السجل الكامل غير القابل للتغيير والمعتمد من الخادم لكل إجراء ذي صلاحية في النظام.',
                  'The full, immutable, server-certified record of every privileged action in the system.',
                ),
                footer: _audit == null
                    ? t('السجل غير متاح', 'Log unavailable')
                    : t(
                        '${_audit!.length} أحداث حديثة',
                        '${_audit!.length} recent events',
                      ),
                onPressed: _opens('/audit-log')
                    ? () => widget.onOpen('/audit-log')
                    : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          _Group(
            eyebrow: t('التفضيلات', 'Preferences'),
            title: t('تفضيلاتك', 'Your preferences'),
            tiles: [
              HrTile(
                title: t('أماني', 'My security'),
                description: t(
                  'كلمة مرورك وجلساتك النشطة.',
                  'Your password and your active sessions.',
                ),
                footer: t('كلمة المرور · الجلسات', 'Password · sessions'),
                onPressed: _opens('/settings') ? () => widget.onOpen('/settings') : null,
              ),
            ],
          ),
          const SizedBox(height: DesktopTokens.space20),
          HrPanel(
            eyebrow: t('المساءلة', 'Accountability'),
            title: t('النشاط الإداري الأخير', 'Recent administrative activity'),
            trailing: FinanceButton(
              label: t('فتح سجل التدقيق الكامل', 'Open the full audit log'),
              onPressed: _opens('/audit-log')
                  ? () => widget.onOpen('/audit-log')
                  : null,
            ),
            child: _AuditTable(rows: _audit, loading: _loading, t: t),
          ),
          ],
        ),
      ),
    );
  }
}

/// One of the four figures across the top: the label, the number, and the line
/// that says what the number counts.
class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.meta});

  final String label;
  final String value;
  final String meta;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(DesktopTokens.space20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      border: Border.all(color: DesktopTokens.hairline),
      color: DesktopTokens.raised,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: DesktopTokens.meta,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: DesktopTokens.space8),
        Text(
          value,
          style: const TextStyle(
            color: DesktopTokens.ink,
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        const SizedBox(height: DesktopTokens.space4),
        Text(
          meta,
          style: const TextStyle(
            color: DesktopTokens.accent,
            fontSize: 12.5,
            height: 1.5,
          ),
        ),
      ],
    ),
  );
}

/// A group of cards: the small gold word, the section heading, then the tiles.
class _Group extends StatelessWidget {
  const _Group({
    required this.eyebrow,
    required this.title,
    required this.tiles,
  });

  final String eyebrow;
  final String title;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => FinancePanel(
    eyebrow: eyebrow,
    title: title,
    // The web lays every group on three equal columns and starts at the right
    // edge: a group of two cards fills the first two columns and leaves the
    // third empty, a group of one fills one. The cards are that column wide,
    // not a fixed narrow width, and the row is as tall as its tallest card.
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var column = 0; column < 3; column++) ...[
            if (column > 0) const SizedBox(width: DesktopTokens.space20),
            Expanded(
              child: column < tiles.length ? tiles[column] : const SizedBox(),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The gold band the web opens لوحة التحكم on: the eyebrow, the title and the
/// description printed on the gold, with the ⌘ mark at the band's far edge.
class _Banner extends StatelessWidget {
  const _Banner({
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  final String eyebrow;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(DesktopTokens.radiusCard),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFD8BC74), Color(0xFFC9A961), Color(0xFFAE8C42)],
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: Color(0xFF5B4413),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF17130A),
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFF3B2F13),
                  fontSize: 14.5,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 28),
        const _CommandMark(size: 78),
      ],
    ),
  );
}

/// The ⌘ mark, drawn as a shape rather than typed: the bundled Cairo face has
/// no glyph for it, and a box in the middle of the band is worse than a mark
/// drawn by hand.
class _CommandMark extends StatelessWidget {
  const _CommandMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: const _CommandPainter(Color(0xFF6B501A)),
      isComplex: false,
    ),
  );
}

class _CommandPainter extends CustomPainter {
  const _CommandPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.08;
    final radius = size.width * 0.19;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final left = radius + stroke / 2;
    final right = size.width - radius - stroke / 2;
    final top = radius + stroke / 2;
    final bottom = size.height - radius - stroke / 2;
    for (final centre in [
      Offset(left, top),
      Offset(right, top),
      Offset(left, bottom),
      Offset(right, bottom),
    ]) {
      canvas.drawCircle(centre, radius, paint);
    }
    canvas.drawLine(Offset(left, top), Offset(right, top), paint);
    canvas.drawLine(Offset(left, bottom), Offset(right, bottom), paint);
    canvas.drawLine(Offset(left, top), Offset(left, bottom), paint);
    canvas.drawLine(Offset(right, top), Offset(right, bottom), paint);
  }

  @override
  bool shouldRepaint(covariant _CommandPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AuditTable extends StatelessWidget {
  const _AuditTable({
    required this.rows,
    required this.loading,
    required this.t,
  });

  final List<_AuditRow>? rows;
  final bool loading;
  final String Function(String ar, String en) t;

  String _when(String iso, bool rtl) {
    final date = DateTime.tryParse(iso);
    if (date == null) return iso;
    final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final meridiem = date.hour < 12 ? 'ص' : 'م';
    return rtl
        ? '${arDate(iso)}، $hour12:$minute $meridiem'
        : '${arDate(iso)} $hour12:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (loading && rows == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: CircularProgressIndicator(color: DesktopTokens.accent),
        ),
      );
    }
    final list = rows;
    if (list == null) {
      return HrEmpty(t('تعذّر تحميل سجل التدقيق.', 'Could not load the audit log.'));
    }
    if (list.isEmpty) {
      return HrEmpty(t('مفيش نشاط إداري مسجّل.', 'No administrative activity recorded.'));
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(DesktopTokens.column),
        columnSpacing: 36,
        columns: [
          DataColumn(label: CpWide(Text(t('متى', 'When')), width: 210)),
          DataColumn(label: CpWide(Text(t('الجهة الفاعلة', 'Actor')))),
          DataColumn(label: Text(t('إجراء', 'Action'))),
          DataColumn(label: Text(t('الكيان', 'Entity'))),
        ],
        rows: [
          for (final row in list)
            DataRow(
              cells: [
                DataCell(CpWide(Text(_when(row.occurredAt, rtl)), width: 210)),
                DataCell(CpWide(Text(row.actor))),
                DataCell(Text(row.action)),
                DataCell(Text(row.entity)),
              ],
            ),
        ],
      ),
    );
  }
}
