import 'package:flutter/material.dart';

import 'nav_presentation.dart';

/// The theme owner supplies semantic colors and the shared icon renderer.
/// Widths and row geometry belong here, not in the catalog or page bodies.
typedef ShellIconBuilder = Widget Function(String key, double size, Color tint);

/// A project the signed-in person may open. [amUserId] is the project's own
/// account manager, carried so a card's "may I move this" question can be
/// answered without another round trip; null when the server sent none.
typedef ScopedProject = ({int id, String label, int? amUserId});

enum ProjectDisclosureStatus { idle, loading, ready, unavailable }

class SidebarRail extends StatelessWidget {
  const SidebarRail({
    super.key,
    required this.manifest,
    required this.arabic,
    required this.icons,
    required this.surface,
    required this.border,
    required this.strong,
    required this.muted,
    required this.accent,
    required this.selectedFill,
    required this.expandedGroups,
    required this.onToggleGroup,
    required this.onNavigate,
    required this.route,
    required this.onToggleProjects,
    required this.onProject,
    this.collapsed = false,
    this.selectedLinkId,
    this.version,
    this.expandedProjectsId,
    this.projectStatus = ProjectDisclosureStatus.idle,
    this.projects = const [],
  });

  final NavRail manifest;
  final bool arabic;
  final ShellIconBuilder icons;
  final Color surface, border, strong, muted, accent, selectedFill;
  final Set<String> expandedGroups;
  final ValueChanged<String> onToggleGroup;
  final ValueChanged<NavRow> onNavigate;
  final String route;
  final bool collapsed;
  final String? selectedLinkId;
  final String? version;
  final ValueChanged<NavRow> onToggleProjects;
  final void Function(NavRow, ScopedProject) onProject;
  final String? expandedProjectsId;
  final ProjectDisclosureStatus projectStatus;
  final List<ScopedProject> projects;

  @override
  Widget build(BuildContext context) {
    final selected = manifest.activeLink(route, selectedId: selectedLinkId);
    final settings = manifest.settings;
    return Material(
      color: surface,
      child: Container(
        width: collapsed ? 64 : 240,
        decoration: BoxDecoration(
          border: BorderDirectional(end: BorderSide(color: border)),
        ),
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            collapsed ? 8 : 16,
            24,
            collapsed ? 8 : 16,
            16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  primary: false,
                  child: Column(
                    children: [
                      for (final group in manifest.groups)
                        _group(context, group, selected),
                    ],
                  ),
                ),
              ),
              if (!collapsed && settings != null)
                Semantics(
                  link: true,
                  selected: selected?.linkId == settings.linkId,
                  child: InkWell(
                    onTap: () => onNavigate(settings),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        settings.title.forLanguage(arabic),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: selected?.linkId == settings.linkId
                              ? accent
                              : strong,
                          decorationColor: selected?.linkId == settings.linkId
                              ? accent
                              : strong,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ),
              if (!collapsed) ...[
                Container(height: 1, color: border),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(8, 12, 8, 0),
                  child: Text(
                    '${arabic ? 'الإصدار' : 'Version'} \u2066${version ?? '…'}\u2069',
                    style: TextStyle(color: muted, fontSize: 11, height: 1.6),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(BuildContext context, NavGroup group, NavRow? selected) {
    final title = group.label(arabic ? 'ar' : 'en');
    final open = expandedGroups.contains(group.code);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Semantics(
            button: true,
            expanded: open,
            header: true,
            child: Tooltip(
              message: title,
              child: InkWell(
                key: ValueKey('rail-group-${group.code}'),
                onTap: () => onToggleGroup(group.code),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: collapsed ? 8 : 18,
                    vertical: 14,
                  ),
                  child: Row(
                    mainAxisAlignment: collapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      icons(group.icon, collapsed ? 24 : 16, strong),
                      if (!collapsed) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: strong,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              height: 1.35,
                            ),
                          ),
                        ),
                        _chevron(context, open, strong),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (open)
            for (final link in group.rows) ...[
              _link(context, link, selected?.linkId == link.linkId),
              if (link.permissionScoped &&
                  !collapsed &&
                  expandedProjectsId == link.linkId)
                _projectList(context, link),
            ],
        ],
      ),
    );
  }

  Widget _link(BuildContext context, NavRow link, bool selected) {
    final tint = selected ? accent : muted;
    final label = link.title.forLanguage(arabic);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              link: true,
              selected: selected,
              child: Tooltip(
                message: label,
                child: Ink(
                  decoration: BoxDecoration(
                    color: selected ? selectedFill : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: InkWell(
                    key: ValueKey(link.linkId),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onNavigate(link),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: collapsed ? 8 : 11,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisAlignment: collapsed
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: icons(link.icon, collapsed ? 26 : 18, tint),
                          ),
                          if (!collapsed) ...[
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: tint,
                                  fontSize: 14,
                                  height: 1.3,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (link.permissionScoped && !collapsed)
            InkWell(
              key: ValueKey('${link.linkId}:disclose'),
              onTap: () => onToggleProjects(link),
              child: Tooltip(
                message: arabic ? 'اعرض المشاريع' : 'Show the projects',
                child: Semantics(
                  expanded: expandedProjectsId == link.linkId,
                  button: true,
                  child: SizedBox(
                    width: 24,
                    height: 32,
                    child: Center(
                      child: _chevron(
                        context,
                        expandedProjectsId == link.linkId,
                        muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _projectList(BuildContext context, NavRow link) {
    final note = switch (projectStatus) {
      ProjectDisclosureStatus.idle || ProjectDisclosureStatus.loading =>
        arabic ? 'بنحمّل المشاريع…' : 'Loading projects…',
      ProjectDisclosureStatus.unavailable =>
        arabic
            ? 'المشاريع مش متاحة دلوقتي'
            : 'Projects are not available right now.',
      ProjectDisclosureStatus.ready when projects.isEmpty =>
        arabic
            ? 'مفيش مشاريع متاحة ليك'
            : 'No projects are visible to you yet.',
      _ => null,
    };
    if (note != null) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(note, style: TextStyle(color: muted, fontSize: 11)),
        ),
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .4,
      ),
      child: ListView.builder(
        shrinkWrap: true,
        primary: false,
        itemCount: projects.length,
        itemBuilder: (context, index) {
          final project = projects[index];
          return InkWell(
            onTap: () => onProject(link, project),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(30, 8, 8, 8),
              child: Text(
                project.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted, fontSize: 14),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _chevron(BuildContext context, bool open, Color color) => Icon(
    open
        ? Icons.arrow_drop_down
        : Directionality.of(context) == TextDirection.rtl
        ? Icons.arrow_left
        : Icons.arrow_right,
    size: 14,
    color: color,
  );
}
