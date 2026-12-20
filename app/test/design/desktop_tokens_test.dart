// Match the app's Material import until the dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';

void main() {
  test('text, outlines and focus have distinct contrast floors', () {
    for (final bg in [
      DesktopTokens.canvas,
      DesktopTokens.column,
      DesktopTokens.raised,
      DesktopTokens.overlay,
    ]) {
      for (final fg in [
        DesktopTokens.ink,
        DesktopTokens.secondary,
        DesktopTokens.meta,
        DesktopTokens.accent,
        DesktopTokens.success,
        DesktopTokens.warning,
        DesktopTokens.info,
        DesktopTokens.danger,
      ]) {
        expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5));
      }
      expect(_contrast(DesktopTokens.controlEdge, bg), greaterThanOrEqualTo(3));
      expect(_contrast(DesktopTokens.focus, bg), greaterThanOrEqualTo(3));
    }
    expect(
      _contrast(DesktopTokens.onAccent, DesktopTokens.accent),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(DesktopTokens.focus, DesktopTokens.accentSoft),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets(
    'a focused control has a visible ring and activates before another frame',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      var pressed = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: DesktopTheme.dark(arabic: false),
          home: Scaffold(
            body: Center(
              child: FilledButton(
                focusNode: focus,
                onPressed: () => pressed++,
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      );
      final theme = Theme.of(tester.element(find.byType(FilledButton)));
      final style = theme.filledButtonTheme.style!;
      expect(
        style.side!.resolve({WidgetState.focused}),
        const BorderSide(color: DesktopTokens.focus, width: 2),
      );
      expect(style.animationDuration, Duration.zero);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(pressed, 1);
      await tester.tap(find.byType(FilledButton));
      expect(pressed, 2);
    },
  );

  testWidgets(
    'polish animation follows reduce-motion and accessible-navigation',
    (tester) async {
      for (final (disabled, accessible) in [
        (false, false),
        (true, false),
        (false, true),
      ]) {
        late Duration resolved;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              disableAnimations: disabled,
              accessibleNavigation: accessible,
            ),
            child: Builder(
              builder: (context) {
                resolved = DesktopTokens.duration(
                  context,
                  DesktopTokens.medium,
                );
                return const SizedBox();
              },
            ),
          ),
        );
        expect(
          resolved,
          disabled || accessible
              ? Duration.zero
              : const Duration(milliseconds: 160),
        );
      }
    },
  );
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (x > y ? (x + .05) / (y + .05) : (y + .05) / (x + .05));
}
