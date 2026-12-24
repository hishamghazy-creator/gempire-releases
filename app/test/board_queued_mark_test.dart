/// The mark a card draws while a write on it is still in the queue.
///
/// A queued move to a stage row the server has not created yet changes no
/// field the card draws, so the chip is the only thing on the card that says
/// "your change is kept". These two cases are what keeps it honest in both
/// directions: drawn when there is a waiting write, absent when there is not.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/board_posts.dart';
import 'package:gempire_desktop/src/screens/board_card.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(
        body: SizedBox(width: 320, child: child),
      ),
    );

void main() {
  const post = BoardPost(postId: 11, title: 'ريلز الشتاء', status: 'In Progress');

  testWidgets('a card with a waiting write says so', (tester) async {
    await tester.pumpWidget(_wrap(
      const ProductionBoardCard(task: post, ar: true, isContent: false, queued: true),
    ));
    expect(find.byKey(const ValueKey('board-queued-chip')), findsOneWidget);
    // Hisham, 25 Dec 2026: the card takes the web's own wording for this
    // marker. The web's key is "Waiting", and its Arabic for that key is what
    // the chip now draws - see the change list in the round's notes.
    expect(find.text('مستني'), findsOneWidget);
  });

  testWidgets('a card that cannot delete says why instead of hiding the button', (tester) async {
    await tester.pumpWidget(_wrap(
      const ProductionBoardCard(
        task: post,
        ar: true,
        isContent: false,
        deleteReason: 'الحذف محتاج نت',
      ),
    ));
    // The card's verbs live in its expanded body.
    await tester.tap(find.byKey(const ValueKey('board-expand-11')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('board-delete-11')), findsNothing);
    expect(find.byKey(const ValueKey('board-delete-reason-11')), findsOneWidget);
  });

  testWidgets('a card with nothing waiting draws no chip', (tester) async {
    await tester.pumpWidget(_wrap(
      const ProductionBoardCard(task: post, ar: true, isContent: false),
    ));
    expect(find.byKey(const ValueKey('board-queued-chip')), findsNothing);
  });
}
