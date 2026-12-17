// Keep the same Material import as the app until its dependency migrates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/design/desktop_surface.dart';
import 'package:gempire_desktop/src/design/desktop_theme.dart';

// A review-only fixture. Neither the app nor a production route imports it.
void main() {
  setUpAll(() async {
    final fonts = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/cairo-variable.ttf'));
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  testWidgets('Arabic board body, 1440x900, draft tokens', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: DesktopTheme.dark(arabic: true),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const RepaintBoundary(child: _BoardSample()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(_BoardSample),
      matchesGoldenFile('goldens/desktop-design-sample-ar.png'),
    );
  });
}

Text _text(String text, DesktopType role, [Color? color]) => Text(
  text,
  style: role.style(arabic: true, color: color),
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
);

const _stages = [
  'كونتنت',
  'ميديا برودكشن',
  'تصميم',
  'مراجعة',
  'جاهز للنشر',
  'تم النشر',
];

class _BoardSample extends StatelessWidget {
  const _BoardSample();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Padding(
      padding: const EdgeInsets.fromLTRB(40, 48, 40, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _text('ورك ستيشن', DesktopType.label, DesktopTokens.accent),
          const SizedBox(height: DesktopTokens.space4),
          Row(
            children: [
              _text('مشروع تجريبي', DesktopType.screenTitle),
              const SizedBox(width: DesktopTokens.space8),
              const _Chevron(),
            ],
          ),
          const SizedBox(height: DesktopTokens.space16),
          const Divider(height: 1),
          const SizedBox(height: DesktopTokens.space24),
          Row(
            children: [
              const _StagePill('‹'),
              const _StagePill('›'),
              const _StagePill('الشهور  ›'),
              for (var i = 0; i < _stages.length; i++)
                _StagePill(_stages[i], selected: i == 0),
            ],
          ),
          const SizedBox(height: DesktopTokens.space12),
          ClipRRect(
            borderRadius: BorderRadius.circular(DesktopTokens.radiusSmall),
            child: const LinearProgressIndicator(
              value: 0.5,
              minHeight: 8,
              color: DesktopTokens.accent,
              backgroundColor: DesktopTokens.sunken,
              borderRadius: BorderRadius.all(Radius.circular(10)),
              stopIndicatorColor: Colors.transparent,
              trackGap: 0,
            ),
          ),
          const SizedBox(height: DesktopTokens.space12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 44,
                  child: DesktopSurface(
                    tier: DesktopSurfaceTier.card,
                    padding: const EdgeInsets.only(top: DesktopTokens.space16),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: _text('الشهور · ديسمبر 2026', DesktopType.meta),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: DesktopTokens.space12),
                const Expanded(child: _StageColumn(index: 0, cards: [])),
                const SizedBox(width: DesktopTokens.space12),
                const Expanded(
                  child: _StageColumn(
                    index: 1,
                    cards: [
                      (
                        'تجهيز تصوير المنتج',
                        'اتنقل ومفيش مسؤول',
                        '',
                        DesktopTokens.warning,
                      ),
                      (
                        'مونتاج فيديو التعريف',
                        'قيد التنفيذ',
                        'مُسند إلى فريق الإنتاج · ميديا برودكشن',
                        DesktopTokens.info,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DesktopTokens.space12),
                const Expanded(
                  child: _StageColumn(
                    index: 2,
                    cards: [
                      (
                        'تصميم غلاف الحملة',
                        'قيد التنفيذ',
                        'مُسند إلى فريق التصميم · تصميم',
                        DesktopTokens.info,
                      ),
                      (
                        'تجهيز قالب المنشورات',
                        'قيد التنفيذ',
                        '',
                        DesktopTokens.info,
                      ),
                      (
                        'مراجعة الصور النهائية',
                        'قيد التنفيذ',
                        'مُسند إلى فريق التصميم · تصميم',
                        DesktopTokens.info,
                      ),
                      (
                        'تصميم نسخة الإعلان',
                        'قيد التنفيذ',
                        '',
                        DesktopTokens.info,
                      ),
                      (
                        'تجهيز صورة الغلاف',
                        'قيد التنفيذ',
                        '',
                        DesktopTokens.info,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Chevron extends StatelessWidget {
  const _Chevron();
  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.keyboard_arrow_down, size: 17, color: DesktopTokens.ink);
}

class _StagePill extends StatelessWidget {
  const _StagePill(this.label, {this.selected = false});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: DesktopTokens.space8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? DesktopTokens.accent : DesktopTokens.canvas,
        borderRadius: BorderRadius.circular(DesktopTokens.radiusField),
        border: Border.all(
          color: selected ? DesktopTokens.accent : DesktopTokens.controlEdge,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DesktopTokens.space12,
          vertical: DesktopTokens.space4,
        ),
        child: _text(
          label,
          DesktopType.meta,
          selected ? DesktopTokens.onAccent : DesktopTokens.secondary,
        ),
      ),
    ),
  );
}

class _StageColumn extends StatelessWidget {
  const _StageColumn({required this.index, required this.cards});
  final int index;
  final List<(String, String, String, Color)> cards;

  @override
  Widget build(BuildContext context) => DesktopSurface(
    tier: DesktopSurfaceTier.column,
    padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 34,
          child: Row(
            children: [
              _text(_stages[index], DesktopType.section),
              const Spacer(),
              _text('${cards.length}', DesktopType.meta),
              if (index == 0) ...[
                const SizedBox(width: DesktopTokens.space8),
                OutlinedButton(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(30, 30),
                    padding: EdgeInsets.zero,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _text(
                    '+',
                    DesktopType.cardTitle,
                    DesktopTokens.accent,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: DesktopTokens.space8),
        if (cards.isEmpty)
          _text(
            'مفيش كروت هنا',
            DesktopType.bodySmall,
            DesktopTokens.secondary,
          ),
        for (final (title, status, assignee, color) in cards)
          Padding(
            padding: const EdgeInsets.only(bottom: DesktopTokens.space8),
            child: DesktopSurface(
              tier: DesktopSurfaceTier.card,
              padding: const EdgeInsets.symmetric(
                horizontal: DesktopTokens.space12,
                vertical: DesktopTokens.space8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: DesktopTokens.danger,
                        ),
                        child: SizedBox.square(
                          dimension: 8,
                          child: ColoredBox(
                            color: color == DesktopTokens.warning
                                ? DesktopTokens.warning
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      const SizedBox(width: DesktopTokens.space8),
                      _text(
                        'مشروع تجريبي',
                        DesktopType.meta,
                        DesktopTokens.accent,
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_drop_down,
                        size: 14,
                        color: DesktopTokens.meta,
                      ),
                      const SizedBox(width: DesktopTokens.space4),
                      const Icon(
                        Icons.north_east,
                        size: 12,
                        color: DesktopTokens.secondary,
                      ),
                    ],
                  ),
                  _text(title, DesktopType.cardTitle),
                  const SizedBox(height: DesktopTokens.space4),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        DesktopTokens.radiusSmall,
                      ),
                      border: Border.all(color: color),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DesktopTokens.space8,
                      ),
                      child: _text(status, DesktopType.meta, color),
                    ),
                  ),
                  if (assignee.isNotEmpty) ...[
                    const SizedBox(height: DesktopTokens.space2),
                    _text(assignee, DesktopType.meta),
                  ],
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
