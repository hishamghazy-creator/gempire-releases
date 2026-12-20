/// The four account cards: who is signed in, the password, the username, and
/// the sessions that are open on the account.
///
/// Each one is a real control. The two identity writes call the endpoints the
/// web calls, with the bodies those endpoints themselves name; the session
/// table ends a row through the same revoke call the web uses.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../shell/desktop_shell.dart';
import '../../strings.dart';
import 'settings_controller.dart';
import 'settings_kit.dart';
import 'settings_strings.dart';

/// الحساب المسجَّل الدخول. Read-only, exactly as the web says: the identity and
/// the role are edited in the control panel, not here.
class SettingsProfileCard extends StatelessWidget {
  const SettingsProfileCard({super.key, required this.controller});

  final SettingsController controller;

  Future<void> _signOut(BuildContext context) async {
    final app = controller.app;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(Ar.signOutTitle),
        content: Text(
          app.queued > 0
              ? '${Ar.signOutWithQueue}\n${app.queued} ${Ar.queued}'
              : Ar.signOutNoQueue,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text(Ar.stay)),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(Ar.signOutAnyway),
          ),
        ],
      ),
    );
    if (go == true) await app.signOut();
  }

  @override
  Widget build(BuildContext context) => SettingsCard(
    eyebrow: t(ArSettings.profileEyebrow, EnSettings.profileEyebrow),
    title: t(ArSettings.profileTitle, EnSettings.profileTitle),
    tag: t(ArSettings.readOnly, EnSettings.readOnly),
    children: [
      SettingsFact(label: t(ArSettings.profileName, EnSettings.profileName), value: controller.userName),
      SettingsFact(label: t(ArSettings.profileEmail, EnSettings.profileEmail), value: controller.userEmail),
      SettingsBody(t(ArSettings.profileManaged, EnSettings.profileManaged)),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          SettingsButton(
            t(ArSettings.profileOpen, EnSettings.profileOpen),
            onPressed: () => ShellNavigator.maybeOf(context)?.open('/my-card'),
          ),
          SettingsButton(t(ArSettings.signOut, EnSettings.signOut), onPressed: () => _signOut(context)),
        ],
      ),
    ],
  );
}

/// تغيير كلمة المرور. Two fields and one write; the sentence under it is the
/// web's own warning about the other sessions.
class SettingsPasswordCard extends StatefulWidget {
  const SettingsPasswordCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  State<SettingsPasswordCard> createState() => _SettingsPasswordCardState();
}

class _SettingsPasswordCardState extends State<SettingsPasswordCard> {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final current = _current.text;
    final next = _next.text;
    if (current.isEmpty || next.isEmpty) {
      widget.controller.passwordNote = t(ArSettings.invalid, EnSettings.invalid);
      setState(() {});
      return;
    }
    final ok = await widget.controller.changePassword(current: current, next: next);
    if (!mounted) return;
    if (ok) {
      _current.clear();
      _next.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return SettingsCard(
      eyebrow: t(ArSettings.passwordEyebrow, EnSettings.passwordEyebrow),
      title: t(ArSettings.passwordTitle, EnSettings.passwordTitle),
      children: [
        SettingsField(label: t(ArSettings.currentPassword, EnSettings.currentPassword), controller: _current, obscure: true),
        SettingsField(label: t(ArSettings.newPassword, EnSettings.newPassword), controller: _next, obscure: true),
        if (controller.passwordNote != null)
          _Note(controller.passwordNote!, ok: controller.passwordNote == t(ArSettings.passwordChanged, EnSettings.passwordChanged)),
        SettingsButton(
          t(ArSettings.changePassword, EnSettings.changePassword),
          primary: true,
          expand: true,
          onPressed: controller.passwordBusy ? null : _submit,
        ),
        SettingsBody(t(ArSettings.passwordBody, EnSettings.passwordBody)),
      ],
    );
  }
}

/// تغيير اسم المستخدم. The same shape as the password card, with the server's
/// own rule under it.
class SettingsUsernameCard extends StatefulWidget {
  const SettingsUsernameCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  State<SettingsUsernameCard> createState() => _SettingsUsernameCardState();
}

class _SettingsUsernameCardState extends State<SettingsUsernameCard> {
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final current = _current.text;
    final next = _next.text.trim();
    if (current.isEmpty || next.isEmpty) {
      widget.controller.usernameNote = t(ArSettings.invalid, EnSettings.invalid);
      setState(() {});
      return;
    }
    final ok = await widget.controller.changeUsername(current: current, next: next);
    if (!mounted) return;
    if (ok) {
      _current.clear();
      _next.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return SettingsCard(
      eyebrow: t(ArSettings.usernameEyebrow, EnSettings.usernameEyebrow),
      title: t(ArSettings.usernameTitle, EnSettings.usernameTitle),
      children: [
        SettingsField(label: t(ArSettings.currentPassword, EnSettings.currentPassword), controller: _current, obscure: true),
        SettingsField(label: t(ArSettings.newUsername, EnSettings.newUsername), controller: _next),
        if (controller.usernameNote != null)
          _Note(controller.usernameNote!, ok: controller.usernameNote == t(ArSettings.usernameChanged, EnSettings.usernameChanged)),
        SettingsButton(
          t(ArSettings.changeUsername, EnSettings.changeUsername),
          primary: true,
          expand: true,
          onPressed: controller.usernameBusy ? null : _submit,
        ),
        SettingsBody(t(ArSettings.usernameRule, EnSettings.usernameRule)),
        SettingsBody(t(ArSettings.usernameBody, EnSettings.usernameBody)),
      ],
    );
  }
}

/// الجلسات النشطة. The table the web draws, with the same four columns and the
/// same three states: نشط, هذا الجهاز, مُلغاة.
///
/// The list is bounded and scrolls inside its card. The web lets this table run
/// the height of the page - 177 open and closed sessions is 20,000 pixels on a
/// desktop window - so the rows are the same rows, kept in one place a person
/// can reach.
class SettingsSessionsCard extends StatefulWidget {
  const SettingsSessionsCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  State<SettingsSessionsCard> createState() => _SettingsSessionsCardState();
}

class _SettingsSessionsCardState extends State<SettingsSessionsCard> {
  /// The card's own scroll position, so the bar beside the table is always
  /// visible on a desktop window rather than only while the wheel moves.
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final sessions = controller.sessions;
    return SettingsCard(
      eyebrow: t(ArSettings.sessionsEyebrow, EnSettings.sessionsEyebrow),
      title: t(ArSettings.sessionsTitle, EnSettings.sessionsTitle),
      action: SizedBox(
        height: 30,
        child: IconButton(
          tooltip: En.tr(Ar.refresh, En.refresh),
          onPressed: controller.sessionsLoading ? null : controller.loadSessions,
          icon: const Icon(Icons.refresh, size: 17, color: DesktopTokens.secondary),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        ),
      ),
      children: [
        if (controller.sessionsNote != null) _Note(controller.sessionsNote!),
        if (sessions.isEmpty)
          SettingsBody(
            controller.sessionsLoading ? '…' : t(ArSettings.nothingToRead, EnSettings.nothingToRead),
            tone: DesktopTokens.meta,
          )
        else ...[
          const _SessionsHeader(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 330),
            child: Scrollbar(
              thumbVisibility: true,
              controller: _scroll,
              child: ListView.separated(
                controller: _scroll,
                shrinkWrap: true,
                itemCount: sessions.length,
                separatorBuilder: (_, _) => const Divider(height: 1, color: DesktopTokens.hairline),
                itemBuilder: (context, index) => _SessionRow(
                  session: sessions[index],
                  onEnd: () => controller.endSession(sessions[index].id),
                ),
              ),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SettingsButton(
              t(ArSettings.sessionEndOthers, EnSettings.sessionEndOthers),
              onPressed: controller.sessionsLoading ? null : controller.endOtherSessions,
            ),
          ),
        ],
      ],
    );
  }
}

class _SessionsHeader extends StatelessWidget {
  const _SessionsHeader();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Expanded(flex: 3, child: _Cell(t(ArSettings.sessionStarted, EnSettings.sessionStarted), meta: true)),
        Expanded(flex: 3, child: _Cell(t(ArSettings.sessionExpires, EnSettings.sessionExpires), meta: true)),
        Expanded(flex: 2, child: _Cell(t(ArSettings.sessionStatus, EnSettings.sessionStatus), meta: true)),
        SizedBox(width: 108),
      ],
    ),
  );
}

/// One column of the table. Flexible rather than a fixed width: four fixed
/// columns do not fit a half-width card, and a row that overflows draws the
/// framework's warning stripes across the card.
class _Cell extends StatelessWidget {
  const _Cell(this.text, {this.meta = false, this.tone});

  final String text;
  final bool meta;
  final Color? tone;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: tone ?? (meta ? DesktopTokens.meta : DesktopTokens.ink),
      fontSize: meta ? 12 : 12.5,
      fontWeight: FontWeight.w400,
      fontVariations: const [FontVariation.weight(400)],
    ),
  );
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.onEnd});

  final SettingsSession session;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final (status, tone) = session.revoked
        ? (t(ArSettings.sessionRevoked, EnSettings.sessionRevoked), DesktopTokens.meta)
        : session.current
        ? (t(ArSettings.sessionThisDevice, EnSettings.sessionThisDevice), DesktopTokens.accent)
        : (t(ArSettings.sessionActive, EnSettings.sessionActive), DesktopTokens.secondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 3, child: _Cell(settingsWhen(session.createdAt))),
          Expanded(flex: 3, child: _Cell(settingsWhen(session.expiresAt))),
          Expanded(flex: 2, child: _Cell(status, tone: tone)),
          SizedBox(
            width: 108,
            child: session.revoked || session.current
                ? const SizedBox.shrink()
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SettingsButton(t(ArSettings.sessionEnd, EnSettings.sessionEnd), onPressed: onEnd),
                  ),
          ),
        ],
      ),
    );
  }
}

/// One result line under a control: gold when the write landed, the danger tone
/// when it did not.
class _Note extends StatelessWidget {
  const _Note(this.text, {this.ok = false});

  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: ok ? DesktopTokens.accent : DesktopTokens.danger,
      fontSize: 12,
      height: 1.5,
    ),
  );
}
