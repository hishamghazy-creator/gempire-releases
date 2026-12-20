/// The lower half of the web's page: what this PC can do with no line, what the
/// queue holds, the unread count, the policy that applies to this account, and
/// the door to the control panel.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../shell/desktop_shell.dart';
import 'settings_controller.dart';
import 'settings_kit.dart';
import 'settings_strings.dart';

/// تفضيلات العرض المحلية. Two switches that change the workspace itself, and
/// the button that stores them on this PC.
class SettingsDisplayCard extends StatefulWidget {
  const SettingsDisplayCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  State<SettingsDisplayCard> createState() => _SettingsDisplayCardState();
}

class _SettingsDisplayCardState extends State<SettingsDisplayCard> {
  late bool _reduceMotion = widget.controller.prefs.reduceMotion;
  late bool _syncDiagnostics = widget.controller.prefs.syncDiagnostics;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return SettingsCard(
      eyebrow: t(ArSettings.displayEyebrow, EnSettings.displayEyebrow),
      title: t(ArSettings.displayTitle, EnSettings.displayTitle),
      tag: t(ArSettings.displaySavedTag, EnSettings.displaySavedTag),
      children: [
        SettingsCheck(
          label: t(ArSettings.reduceMotion, EnSettings.reduceMotion),
          value: _reduceMotion,
          onChanged: (value) => setState(() => _reduceMotion = value),
        ),
        SettingsCheck(
          label: t(ArSettings.syncDiagnostics, EnSettings.syncDiagnostics),
          value: _syncDiagnostics,
          onChanged: (value) => setState(() => _syncDiagnostics = value),
        ),
        if (controller.prefsNote != null)
          SettingsBody(controller.prefsNote!, tone: DesktopTokens.accent),
        SettingsButton(
          t(ArSettings.saveDisplay, EnSettings.saveDisplay),
          primary: true,
          expand: true,
          onPressed: () => controller.saveDisplay(
            reduceMotion: _reduceMotion,
            syncDiagnostics: _syncDiagnostics,
          ),
        ),
      ],
    );
  }
}

/// الجاهزية دون اتصال. Everything on it is a fact the app already holds: the
/// line, the queue and whether a sync is running.
class SettingsOfflineCard extends StatelessWidget {
  const SettingsOfflineCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final app = controller.app;
    final queued = app.queued;
    return SettingsCard(
      eyebrow: t(ArSettings.offlineEyebrow, EnSettings.offlineEyebrow),
      title: t(ArSettings.offlineTitle, EnSettings.offlineTitle),
      action: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: app.online ? const Color(0xFF4FA86B) : DesktopTokens.meta,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            app.online ? t(ArSettings.online, EnSettings.online) : t(ArSettings.offline, EnSettings.offline),
            style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
          ),
        ],
      ),
      trailingBody: SettingsBody(t(ArSettings.offlineBody, EnSettings.offlineBody)),
      children: [
        SettingsFact(label: t(ArSettings.queueLabel, EnSettings.queueLabel), value: t(ArSettings.inQueue(queued), ArSettings.inQueueEn(queued))),
        SettingsFact(
          label: t(ArSettings.queueStateLabel, EnSettings.queueStateLabel),
          value: queued > 0 ? t(ArSettings.queueSyncing, EnSettings.queueSyncing) : t(ArSettings.queueIdle, EnSettings.queueIdle),
        ),
      ],
    );
  }
}

/// العمل المدعوم فقط. The shared queue's own sentence, and when the engine last
/// tried to push it.
class SettingsSupportedCard extends StatelessWidget {
  const SettingsSupportedCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final last = controller.app.lastSync;
    return SettingsCard(
      eyebrow: t(ArSettings.supportedEyebrow, EnSettings.supportedEyebrow),
      title: t(ArSettings.supportedTitle, EnSettings.supportedTitle),
      tag: t(ArSettings.supportedTag, EnSettings.supportedTag),
      trailingBody: SettingsBody(t(ArSettings.supportedBody, EnSettings.supportedBody)),
      children: [
        Text(
          last == null
              ? '${t(ArSettings.lastAttempt, EnSettings.lastAttempt)}: —'
              : '${t(ArSettings.lastAttempt, EnSettings.lastAttempt)}: ${settingsWhen(last)}',
          style: const TextStyle(color: DesktopTokens.meta, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// نشاط غير مقروء. The two counts the app already carries, and the door to the
/// centre that lists them.
class SettingsUnreadCard extends StatelessWidget {
  const SettingsUnreadCard({super.key, required this.controller});

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final app = controller.app;
    return SettingsCard(
      eyebrow: t(ArSettings.unreadEyebrow, EnSettings.unreadEyebrow),
      title: t(ArSettings.unreadTitle, EnSettings.unreadTitle),
      children: [
        SettingsFact(label: t(ArSettings.unreadLabel, EnSettings.unreadLabel), value: '${app.unreadNotifications}'),
        SettingsFact(label: t(ArSettings.totalLabel, EnSettings.totalLabel), value: '${app.notifications.length}'),
        SettingsBody(t(ArSettings.unreadBody, EnSettings.unreadBody)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SettingsButton(
            t(ArSettings.openNotifications, EnSettings.openNotifications),
            onPressed: () => ShellNavigator.maybeOf(context)?.open('/notifications'),
          ),
        ),
      ],
    );
  }
}

/// سياستك الفعلية. Six values, read from the policy that applies to this
/// account, shown and never editable - the control panel owns them.
class SettingsPolicyCard extends StatelessWidget {
  const SettingsPolicyCard({super.key, required this.controller});

  final SettingsController controller;

  static final _rows = <String, String>{
    'text_enabled': t(ArSettings.policyText, EnSettings.policyText),
    'attachments_enabled': t(ArSettings.policyAttachments, EnSettings.policyAttachments),
    'voice_enabled': t(ArSettings.policyVoice, EnSettings.policyVoice),
    'video_enabled': t(ArSettings.policyVideo, EnSettings.policyVideo),
    'screen_sharing_enabled': t(ArSettings.policyScreenShare, EnSettings.policyScreenShare),
    'recording_enabled': t(ArSettings.policyRecording, EnSettings.policyRecording),
  };

  @override
  Widget build(BuildContext context) {
    final values = controller.policyValues;
    return SettingsCard(
      eyebrow: t(ArSettings.policyEyebrow, EnSettings.policyEyebrow),
      title: t(ArSettings.policyTitle, EnSettings.policyTitle),
      tag: t(ArSettings.readOnly, EnSettings.readOnly),
      trailingBody: SettingsBody(t(ArSettings.policyBody, EnSettings.policyBody)),
      children: [
        if (values == null)
          SettingsBody(
            controller.policyNote ?? (controller.policyLoading ? '…' : t(ArSettings.nothingToRead, EnSettings.nothingToRead)),
            tone: DesktopTokens.meta,
          )
        else
          for (final row in _rows.entries)
            SettingsFact(
              label: row.value,
              value: values[row.key] == true ? t(ArSettings.policyOn, EnSettings.policyOn) : t(ArSettings.policyOff, EnSettings.policyOff),
            ),
      ],
    );
  }
}

/// لوحة التحكم. The web's button opens /control-panel, and so does this one:
/// the route is the web's own, so both doors lead to the same page.
class SettingsAdminCard extends StatelessWidget {
  const SettingsAdminCard({super.key, this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => SettingsCard(
    eyebrow: t(ArSettings.adminEyebrow, EnSettings.adminEyebrow),
    title: t(ArSettings.adminTitle, EnSettings.adminTitle),
    tag: t(ArSettings.adminTag, EnSettings.adminTag),
    trailingBody: SettingsBody(t(ArSettings.adminBody, EnSettings.adminBody)),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SettingsButton(t(ArSettings.adminOpen, EnSettings.adminOpen)),
      ),
      SettingsBody(t(ArSettings.adminNotHere, EnSettings.adminNotHere), tone: DesktopTokens.meta),
    ],
  );
}
