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
      eyebrow: ArSettings.displayEyebrow,
      title: ArSettings.displayTitle,
      tag: ArSettings.displaySavedTag,
      children: [
        SettingsCheck(
          label: ArSettings.reduceMotion,
          value: _reduceMotion,
          onChanged: (value) => setState(() => _reduceMotion = value),
        ),
        SettingsCheck(
          label: ArSettings.syncDiagnostics,
          value: _syncDiagnostics,
          onChanged: (value) => setState(() => _syncDiagnostics = value),
        ),
        if (controller.prefsNote != null)
          SettingsBody(controller.prefsNote!, tone: DesktopTokens.accent),
        SettingsButton(
          ArSettings.saveDisplay,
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
      eyebrow: ArSettings.offlineEyebrow,
      title: ArSettings.offlineTitle,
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
            app.online ? ArSettings.online : ArSettings.offline,
            style: const TextStyle(color: DesktopTokens.secondary, fontSize: 12),
          ),
        ],
      ),
      trailingBody: const SettingsBody(ArSettings.offlineBody),
      children: [
        SettingsFact(label: ArSettings.queueLabel, value: ArSettings.inQueue(queued)),
        SettingsFact(
          label: ArSettings.queueStateLabel,
          value: queued > 0 ? ArSettings.queueSyncing : ArSettings.queueIdle,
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
      eyebrow: ArSettings.supportedEyebrow,
      title: ArSettings.supportedTitle,
      tag: ArSettings.supportedTag,
      trailingBody: const SettingsBody(ArSettings.supportedBody),
      children: [
        Text(
          last == null
              ? '${ArSettings.lastAttempt}: —'
              : '${ArSettings.lastAttempt}: ${settingsWhen(last)}',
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
      eyebrow: ArSettings.unreadEyebrow,
      title: ArSettings.unreadTitle,
      children: [
        SettingsFact(label: ArSettings.unreadLabel, value: '${app.unreadNotifications}'),
        SettingsFact(label: ArSettings.totalLabel, value: '${app.notifications.length}'),
        const SettingsBody(ArSettings.unreadBody),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SettingsButton(
            ArSettings.openNotifications,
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

  static const _rows = <String, String>{
    'text_enabled': ArSettings.policyText,
    'attachments_enabled': ArSettings.policyAttachments,
    'voice_enabled': ArSettings.policyVoice,
    'video_enabled': ArSettings.policyVideo,
    'screen_sharing_enabled': ArSettings.policyScreenShare,
    'recording_enabled': ArSettings.policyRecording,
  };

  @override
  Widget build(BuildContext context) {
    final values = controller.policyValues;
    return SettingsCard(
      eyebrow: ArSettings.policyEyebrow,
      title: ArSettings.policyTitle,
      tag: ArSettings.readOnly,
      trailingBody: const SettingsBody(ArSettings.policyBody),
      children: [
        if (values == null)
          SettingsBody(
            controller.policyNote ?? (controller.policyLoading ? '…' : ArSettings.nothingToRead),
            tone: DesktopTokens.meta,
          )
        else
          for (final row in _rows.entries)
            SettingsFact(
              label: row.value,
              value: values[row.key] == true ? ArSettings.policyOn : ArSettings.policyOff,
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
    eyebrow: ArSettings.adminEyebrow,
    title: ArSettings.adminTitle,
    tag: ArSettings.adminTag,
    trailingBody: const SettingsBody(ArSettings.adminBody),
    children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SettingsButton(ArSettings.adminOpen, onPressed: onOpen),
      ),
      const SettingsBody(ArSettings.adminNotHere, tone: DesktopTokens.meta),
    ],
  );
}
