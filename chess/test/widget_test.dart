import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:regalia_chess/main.dart';
import 'package:regalia_chess/src/data/game_repository.dart';

void main() {
  testWidgets('opens the public waiting room from the main menu', (
    tester,
  ) async {
    final repository = DemoGameRepository();
    await tester.pumpWidget(RegaliaApp(repository: repository));

    expect(find.text('Play with\npurpose.'), findsOneWidget);
    expect(find.text('Private match'), findsOneWidget);
    expect(find.textContaining('players in the salon'), findsNothing);
    expect(find.text('Rated matchmaking'), findsNothing);
    await tester.tap(find.byKey(const Key('play-online')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('The Salon'), findsOneWidget);
    expect(find.text('OPEN TABLES'), findsOneWidget);
  });

  testWidgets('closing a hosted table returns to the main menu', (
    tester,
  ) async {
    final repository = DemoGameRepository();
    await tester.pumpWidget(RegaliaApp(repository: repository));

    await tester.tap(find.byKey(const Key('private-match')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CREATE INVITE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('WAITING FOR OPPONENT'), findsOneWidget);

    await tester.ensureVisible(find.text('CLOSE TABLE'));
    await tester.pump();
    await tester.tap(find.text('CLOSE TABLE'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Play with\npurpose.'), findsOneWidget);
    expect(find.text('WAITING FOR OPPONENT'), findsNothing);
  });
}
