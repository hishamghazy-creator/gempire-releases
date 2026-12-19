/// The three cards at the top of the web's page: the production stages door,
/// the visual theme, and the sleep screen.
///
/// Two of the three are present but not wired on Windows, and the card says so
/// in one short line rather than offering a control that does nothing: this
/// build ships one theme, and it locks to the PIN gate instead of drawing an
/// overlay. سكون الآن and the idle timer are real and drive the lock the app
/// already runs.
library;

import 'package:flutter/material.dart';

import '../../design/desktop_tokens.dart';
import '../../settings/display_prefs.dart';
import 'settings_controller.dart';
import 'settings_kit.dart';
import 'settings_strings.dart';

/// مراحل الإنتاج. The web opens its stages editor; this build has none.
class SettingsStagesCard extends StatelessWidget {
  const SettingsStagesCard({super.key});

  @override
  Widget build(BuildContext context) => SettingsCard(
    eyebrow: ArSettings.stagesEyebrow,
    title: ArSettings.stagesTitle,
    action: const SettingsButton(ArSettings.stagesOpen),
    trailingBody: const SettingsBody(ArSettings.stagesBody),
    children: const [SettingsBody(ArSettings.stagesNotHere, tone: DesktopTokens.meta)],
  );
}

/// المظهر المرئي. Three swatches, the shipped one selected. The other two are
/// drawn and disabled: `DesktopTokens` and `ErpTheme` are compile-time colours
/// that every screen reads, so a second theme is a palette rewrite and not a
/// switch on this card.
class SettingsThemeCard extends StatelessWidget {
  const SettingsThemeCard({super.key});

  @override
  Widget build(BuildContext context) => SettingsCard(
    eyebrow: ArSettings.themeEyebrow,
    title: ArSettings.themeTitle,
    trailingBody: const SettingsBody(ArSettings.themeBody),
    children: [
      Row(
        children: const [
          _Swatch(label: ArSettings.themeLight, fill: Color(0xFFF6F5F2), head: Color(0xFFE4E1DA), line: Color(0xFF8A8A8A), edge: Color(0xFF363736)),
          SizedBox(width: 12),
          _Swatch(label: ArSettings.themeDark, fill: Color(0xFF14141A), head: Color(0xFF23232C), line: Color(0xFFC9A961), edge: Color(0xFF2C2C36), selected: true),
          SizedBox(width: 12),
          _Swatch(label: ArSettings.themeMidnight, fill: Color(0xFF08080D), head: Color(0xFF15151F), line: Color(0xFF6F7FD8), edge: Color(0xFF202030)),
        ],
      ),
      const SettingsBody(ArSettings.themeNotHere, tone: DesktopTokens.meta),
    ],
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
  });

  final String label;
  final Color fill, head, line, edge;
  final bool selected;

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
    );
  }
}

/// شاشة السكون. سكون الآن and the idle timer are wired to `AppState.lockNow`
/// and `IdleLock`; the password-on-wake line is the PIN, which cannot be turned
/// off; the company's screen style is drawn from the server's own choice.
class SettingsSleepCard extends StatelessWidget {
  const SettingsSleepCard({super.key, required this.controller});

  final SettingsController controller;

  static const _options = <int, String>{
    0: ArSettings.sleepOff,
    1: ArSettings.sleepMinutes1,
    2: ArSettings.sleepMinutes2,
    5: ArSettings.sleepMinutes5,
    10: ArSettings.sleepMinutes10,
    15: ArSettings.sleepMinutes15,
    30: ArSettings.sleepMinutes30,
    60: ArSettings.sleepHour,
  };

  @override
  Widget build(BuildContext context) {
    final current = _options.containsKey(controller.idleMinutes)
        ? controller.idleMinutes
        : DisplayPrefs.defaultIdleMinutes;
    return SettingsCard(
      eyebrow: ArSettings.sleepEyebrow,
      title: ArSettings.sleepTitle,
      action: SettingsButton(ArSettings.sleepNow, onPressed: controller.app.lockNow),
      trailingBody: const SettingsBody(ArSettings.sleepBody),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    ArSettings.sleepAfterLabel,
                    style: TextStyle(color: DesktopTokens.meta, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: DesktopTokens.sunken,
                      border: Border.all(color: DesktopTokens.hairline),
                      borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        key: const ValueKey('settings-idle-minutes'),
                        value: current,
                        isExpanded: true,
                        dropdownColor: DesktopTokens.overlay,
                        icon: const Icon(Icons.expand_more, size: 18, color: DesktopTokens.meta),
                        // Built from the theme's own body style: a bare
                        // TextStyle here replaces the family, and an Arabic
                        // item then draws as empty boxes on Windows.
                        style: (Theme.of(context).textTheme.bodyMedium ?? const TextStyle())
                            .copyWith(color: DesktopTokens.ink, fontSize: 13),
                        items: [
                          for (final entry in _options.entries)
                            DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                        ],
                        onChanged: (value) {
                          if (value != null) controller.setIdleMinutes(value);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              flex: 2,
              child: Padding(
                padding: EdgeInsets.only(top: 24),
                child: SettingsCheck(
                  label: ArSettings.sleepAskPassword,
                  value: true,
                  onChanged: null,
                ),
              ),
            ),
          ],
        ),
        const SettingsBody(ArSettings.sleepSavedHere, tone: DesktopTokens.meta),
        const Divider(height: 22, color: DesktopTokens.hairline),
        const Text(
          ArSettings.sleepStyleTitle,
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
            _StyleTile(label: ArSettings.sleepStyleAurora, code: 'aurora', selected: controller.sleepStyle == 'aurora'),
            _StyleTile(label: ArSettings.sleepStyleOrbit, code: 'orbit', selected: controller.sleepStyle == 'orbit'),
            _StyleTile(label: ArSettings.sleepStyleStars, code: 'stars', selected: controller.sleepStyle == 'stars'),
            _StyleTile(label: ArSettings.sleepStyleClock, code: 'clock', selected: controller.sleepStyle == 'clock'),
            _StyleTile(label: ArSettings.sleepStyleImage, code: 'image', selected: controller.sleepStyle == 'image', icon: Icons.image_outlined),
          ],
        ),
        const SettingsBody(ArSettings.sleepStyleImageBody, tone: DesktopTokens.meta),
        const SettingsBody(ArSettings.sleepStyleNotHere, tone: DesktopTokens.meta),
      ],
    );
  }
}

/// One of the company's five sleep-screen styles, drawn as the web draws it and
/// never clickable here: the choice belongs to the control panel, and this
/// build has no overlay to apply it to.
class _StyleTile extends StatelessWidget {
  const _StyleTile({
    required this.label,
    required this.code,
    required this.selected,
    this.icon,
  });

  final String label;
  final String code;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: selected ? 1 : 0.55,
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
    );
  }
}
