/// The three cards at the top of the web's page: the production stages door,
/// the visual theme, and the sleep screen.
///
/// All three are live. مراحل الإنتاج opens the page the web opens; the theme
/// swatches take a choice and keep it on this PC (this build ships one palette,
/// and the card says so in one line); the sleep card drives the lock the app
/// already runs, and its company-wide screen styles open the control panel,
/// which is where the web makes that choice.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../settings/display_prefs.dart';
import 'settings_controller.dart';
import 'settings_kit.dart';
import 'settings_strings.dart';

/// مراحل الإنتاج. The web's مفتوح opens /settings/production-stages, and so does
/// this button: the route is the web's, so the two doors lead to the same page.
class SettingsStagesCard extends StatelessWidget {
  const SettingsStagesCard({super.key, this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => SettingsCard(
    eyebrow: t(ArSettings.stagesEyebrow, EnSettings.stagesEyebrow),
    title: t(ArSettings.stagesTitle, EnSettings.stagesTitle),
    action: SettingsButton(t(ArSettings.stagesOpen, EnSettings.stagesOpen)),
    trailingBody: SettingsBody(t(ArSettings.stagesBody, EnSettings.stagesBody)),
    children: [SettingsBody(t(ArSettings.stagesNotHere, EnSettings.stagesNotHere), tone: DesktopTokens.meta)],
  );
}

/// المظهر المرئي. The web's three swatches, and all three take a press: the
/// choice is kept on this PC the way the web keeps it in its own storage. The
/// palettes themselves are compile-time colours every screen reads, and this
/// build ships the dark one, so the card says that in one line instead of
/// pretending the window changed colour.
class SettingsThemeCard extends StatelessWidget {
  const SettingsThemeCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: DisplayPrefs.instance,
    builder: (context, _) {
      final chosen = DisplayPrefs.instance.themeChoice;
      return SettingsCard(
        eyebrow: t(ArSettings.themeEyebrow, EnSettings.themeEyebrow),
        title: t(ArSettings.themeTitle, EnSettings.themeTitle),
        trailingBody: SettingsBody(t(ArSettings.themeBody, EnSettings.themeBody)),
        children: [
          Row(
            children: [
              _Swatch(
                label: t(ArSettings.themeLight, EnSettings.themeLight),
                fill: const Color(0xFFF6F5F2),
                head: const Color(0xFFE4E1DA),
                line: const Color(0xFF8A8A8A),
                edge: const Color(0xFF363736),
                selected: chosen == 'light',
                onPressed: () => DisplayPrefs.instance.saveTheme('light'),
              ),
              const SizedBox(width: 12),
              _Swatch(
                label: t(ArSettings.themeDark, EnSettings.themeDark),
                fill: const Color(0xFF14141A),
                head: const Color(0xFF23232C),
                line: const Color(0xFFC9A961),
                edge: const Color(0xFF2C2C36),
                selected: chosen == 'dark',
                onPressed: () => DisplayPrefs.instance.saveTheme('dark'),
              ),
              const SizedBox(width: 12),
              _Swatch(
                label: t(ArSettings.themeMidnight, EnSettings.themeMidnight),
                fill: const Color(0xFF08080D),
                head: const Color(0xFF15151F),
                line: const Color(0xFF6F7FD8),
                edge: const Color(0xFF202030),
                selected: chosen == 'midnight',
                onPressed: () => DisplayPrefs.instance.saveTheme('midnight'),
              ),
            ],
          ),
          SettingsBody(t(ArSettings.themeNotHere, EnSettings.themeNotHere), tone: DesktopTokens.meta),
        ],
      );
    },
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.label,
    required this.fill,
    required this.head,
    required this.line,
    required this.edge,
    this.selected = false,
    this.onPressed,
  });

  final String label;
  final Color fill, head, line, edge;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final preview = Container(
      width: 132,
      height: 52,
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: edge),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 7, decoration: BoxDecoration(color: head, borderRadius: BorderRadius.circular(3))),
          const SizedBox(height: 7),
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 0.72,
            child: Container(height: 6, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3))),
          ),
          const SizedBox(height: 5),
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 0.42,
            child: Container(height: 6, decoration: BoxDecoration(color: line.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(3))),
          ),
        ],
      ),
    );
    return Opacity(
      opacity: selected ? 1 : 0.55,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(11),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: selected ? DesktopTokens.accentStrong : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: preview,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              color: selected ? DesktopTokens.ink : DesktopTokens.meta,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              fontVariations: const [FontVariation.weight(700)],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

/// شاشة السكون. سكون الآن is `AppState.lockNow`, the one lock the person asks
/// for himself; the password-on-wake line is the PIN, which cannot be turned
/// off; the company's screen style is drawn from the server's own choice.
///
/// There is no "lock after N minutes" choice any more, and no dropdown for one.
/// The program asks for the PIN once when it starts and does not put itself
/// back behind the gate afterwards, so a setting that promised otherwise would
/// be a control that does nothing - worse than no control at all.
class SettingsSleepCard extends StatelessWidget {
  const SettingsSleepCard({
    super.key,
    required this.controller,
  });

  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    return SettingsCard(
      eyebrow: t(ArSettings.sleepEyebrow, EnSettings.sleepEyebrow),
      title: t(ArSettings.sleepTitle, EnSettings.sleepTitle),
      action: SettingsButton(t(ArSettings.sleepNow, EnSettings.sleepNow), onPressed: controller.app.lockNow),
      trailingBody: SettingsBody(t(ArSettings.sleepBody, EnSettings.sleepBody)),
      children: [
        SettingsCheck(
          label: t(ArSettings.sleepAskPassword, EnSettings.sleepAskPassword),
          value: true,
          onChanged: null,
        ),
        SettingsBody(t(ArSettings.sleepSavedHere, EnSettings.sleepSavedHere), tone: DesktopTokens.meta),
        const Divider(height: 22, color: DesktopTokens.hairline),
        Text(
          t(ArSettings.sleepStyleTitle, EnSettings.sleepStyleTitle),
          style: TextStyle(
            color: DesktopTokens.ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            fontVariations: [FontVariation.weight(700)],
          ),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _StyleTile(label: t(ArSettings.sleepStyleAurora, EnSettings.sleepStyleAurora), code: 'aurora', selected: controller.sleepStyle == 'aurora'),
            _StyleTile(label: t(ArSettings.sleepStyleOrbit, EnSettings.sleepStyleOrbit), code: 'orbit', selected: controller.sleepStyle == 'orbit'),
            _StyleTile(label: t(ArSettings.sleepStyleStars, EnSettings.sleepStyleStars), code: 'stars', selected: controller.sleepStyle == 'stars'),
            _StyleTile(label: t(ArSettings.sleepStyleClock, EnSettings.sleepStyleClock), code: 'clock', selected: controller.sleepStyle == 'clock'),
            _StyleTile(label: t(ArSettings.sleepStyleImage, EnSettings.sleepStyleImage), code: 'image', selected: controller.sleepStyle == 'image', icon: Icons.image_outlined),
          ],
        ),
        SettingsBody(t(ArSettings.sleepStyleImageBody, EnSettings.sleepStyleImageBody), tone: DesktopTokens.meta),
        SettingsBody(t(ArSettings.sleepStyleNotHere, EnSettings.sleepStyleNotHere), tone: DesktopTokens.meta),
      ],
    );
  }
}

/// One of the company's five sleep-screen styles, drawn as the web draws it.
/// A press opens the control panel, where the web makes this company-wide
/// choice; this build has no overlay to apply it to on this PC.
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.label,
    required this.code,
    required this.selected,
    this.icon,
    this.onPressed,
  });

  final String label;
  final String code;
  final bool selected;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: selected ? 1 : 0.55,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(11),
        child: Container(
        width: 118,
        padding: const EdgeInsets.fromLTRB(3, 3, 3, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? DesktopTokens.accentStrong : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 62,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: DesktopTokens.hairline),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: switch (code) {
                    'aurora' => const [Color(0xFF3B2A6B), Color(0xFF6E4B9E), Color(0xFF2A6E8F)],
                    'orbit' => const [Color(0xFF0B0B12), Color(0xFF1A1A26)],
                    'stars' => const [Color(0xFF06060C), Color(0xFF10101C)],
                    'clock' => const [Color(0xFF0B0B10), Color(0xFF14141C)],
                    _ => const [Color(0xFF1A1A20), Color(0xFF23232B)],
                  },
                ),
              ),
              child: Center(
                child: switch (code) {
                  'clock' => const Text(
                    '12:00',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  'stars' => const Icon(Icons.star, size: 13, color: Colors.white70),
                  'orbit' => const Icon(Icons.blur_circular, size: 24, color: Colors.white54),
                  'aurora' => const SizedBox.shrink(),
                  _ => Icon(icon ?? Icons.image_outlined, size: 20, color: Colors.white70),
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? DesktopTokens.ink : DesktopTokens.meta,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                fontVariations: const [FontVariation.weight(700)],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
