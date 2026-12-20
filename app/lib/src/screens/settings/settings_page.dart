/// الإعدادات, the web's `/settings` page, card for card.
///
/// Thirteen cards in the web's own order: three full-width ones, then the
/// remaining ten in pairs. The words are the web's, copied from its
/// localization table; the four cards this build cannot drive say so in one
/// line instead of drawing a control that does nothing.
///
/// Everything the page can drive is wired to something that already exists in
/// the desktop: `AppState.lockNow` and `IdleLock` for the sleep screen, the
/// page seam for the account writes and the session table, and the workspace's
/// own `MediaQuery` for reduced motion.
library;

import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../design/desktop_tokens.dart';
import '../../page_api.dart';
import '../../settings/display_prefs.dart';
import 'settings_account_cards.dart';
import 'settings_appearance_cards.dart';
import 'settings_controller.dart';
import 'settings_status_cards.dart';
import 'settings_strings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.app,
    this.api,
    this.prefs,
    this.onOpen,
  });

  final AppState app;

  /// Null when there is no session behind the PIN: the PC's own cards still
  /// draw, and the two server cards say they could not be read.
  final PageApi? api;
  final DisplayPrefs? prefs;

  /// Opens another page by its route. The shell owns routes, so this page asks
  /// it rather than pushing a screen of its own.
  final ValueChanged<String>? onOpen;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsController _controller = SettingsController(
    app: widget.app,
    api: widget.api,
    prefs: widget.prefs,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _controller.loadAll();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(38, 28, 38, 16),
          child: _Heading(),
        ),
        const Divider(height: 1, color: DesktopTokens.hairline),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The web fits two cards in a row at 1440 because its rail is
              // narrow. This shell's rail plus the card padding leaves about
              // 1090px here, and two 530px cards squeeze the session table's
              // four columns until they overflow. So the grid is responsive:
              // two cards a row only when there is room for both, one card a
              // row below that.
              final twoUp = constraints.maxWidth >= 1040;
              return ListView(
                padding: const EdgeInsets.fromLTRB(30, 18, 30, 30),
                children: [
                  SettingsStagesCard(
                    onOpen: () => widget.onOpen?.call('/settings/production-stages'),
                  ),
                  const SizedBox(height: 16),
                  const SettingsThemeCard(),
                  const SizedBox(height: 16),
                  SettingsSleepCard(
                    controller: _controller,
                    onOpen: () => widget.onOpen?.call('/control-panel'),
                  ),
                  const SizedBox(height: 16),
                  if (twoUp) ...[
                    _pair(
                      SettingsProfileCard(controller: _controller),
                      SettingsPasswordCard(controller: _controller),
                    ),
                    const SizedBox(height: 16),
                    // The session table scrolls inside its card, so this pair
                    // is laid out top-aligned rather than forced to one height.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: SettingsUsernameCard(controller: _controller)),
                        const SizedBox(width: 16),
                        Expanded(child: SettingsSessionsCard(controller: _controller)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _pair(
                      SettingsDisplayCard(controller: _controller),
                      SettingsOfflineCard(controller: _controller),
                    ),
                    const SizedBox(height: 16),
                    _pair(
                      SettingsSupportedCard(controller: _controller),
                      SettingsUnreadCard(controller: _controller),
                    ),
                    const SizedBox(height: 16),
                    _pair(
                      SettingsPolicyCard(controller: _controller),
                      SettingsAdminCard(
                        onOpen: () => widget.onOpen?.call('/control-panel'),
                      ),
                    ),
                  ] else ...[
                    SettingsProfileCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsPasswordCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsUsernameCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsSessionsCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsDisplayCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsOfflineCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsSupportedCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsUnreadCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsPolicyCard(controller: _controller),
                    const SizedBox(height: 16),
                    SettingsAdminCard(
                      onOpen: () => widget.onOpen?.call('/control-panel'),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// Two cards side by side, equal height, in the web's grid order: the first
  /// child sits at the reading start (the right, in Arabic).
  Widget _pair(Widget first, Widget second) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ArSettings.eyebrow,
                style: const TextStyle(
                  color: DesktopTokens.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontVariations: [FontVariation.weight(700)],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ArSettings.title,
                style: const TextStyle(
                  color: DesktopTokens.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation.weight(800)],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ArSettings.subtitle,
                style: const TextStyle(color: DesktopTokens.meta, fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: DesktopTokens.accentSoft,
            border: Border.all(color: DesktopTokens.accent.withValues(alpha: 0.55)),
            borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
          ),
          child: const Text(
            ArSettings.statusLocal,
            style: TextStyle(
              color: DesktopTokens.accent,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              fontVariations: [FontVariation.weight(700)],
            ),
          ),
        ),
      ],
    );
  }
}
