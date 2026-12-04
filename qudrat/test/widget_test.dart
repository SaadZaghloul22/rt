import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qudrat/main.dart';
import 'package:qudrat/screens/session_screen.dart';
import 'package:qudrat/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('practice round, mistakes and progress', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
    final app = AppState(await SharedPreferences.getInstance());
    await tester.pumpWidget(QudratRoot(app: app, checkUpdates: false));
    await tester.pump();

    await tester.tap(find.byKey(const Key('mixed-btn')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      final s = tester.state<SessionScreenState>(find.byType(SessionScreen));
      // Answer the first question wrongly, the rest correctly.
      final pick = i == 0 ? (s.q.answer + 1) % 4 : s.q.answer;
      await tester.tap(find.byKey(Key('opt-$pick')));
      await tester.pump();
      await tester.scrollUntilVisible(find.byKey(const Key('solution')), 200,
          scrollable: find.descendant(of: find.byKey(const Key('session-list')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('solution')), findsOneWidget);
      await tester.tap(find.byKey(const Key('next-btn')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('score')), findsOneWidget);
    expect(app.totalTried, 10);
    expect(app.totalRight, 9);
    expect(app.mistakes.length, 1);
    expect(app.todayCount, 10);
    expect(app.streak, 1);

    // Retrying the mistake correctly clears it.
    Navigator.of(tester.element(find.byKey(const Key('score')))).pop();
    await tester.pumpAndSettle();
    tester.state<HomeShellState>(find.byType(HomeShell)).go(1);
    await tester.pump();
    await tester.tap(find.byKey(const Key('redo-mistakes')));
    await tester.pumpAndSettle();
    final s = tester.state<SessionScreenState>(find.byType(SessionScreen));
    await tester.tap(find.byKey(Key('opt-${s.q.answer}')));
    await tester.pump();
    expect(app.mistakes, isEmpty);

    // A timed test.
    await tester.tap(find.byKey(const Key('next-btn')));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byKey(const Key('score')))).pop();
    await tester.pumpAndSettle();
    tester.state<HomeShellState>(find.byType(HomeShell)).go(0);
    await tester.pump();
    await tester.tap(find.byKey(const Key('test-btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('timer')), findsOneWidget);
    final ts = tester.state<SessionScreenState>(find.byType(SessionScreen));
    await tester.tap(find.byKey(const Key('map-3')));
    await tester.pump();
    expect(ts.index, 3);
    await tester.tap(find.byKey(const Key('flag-btn')));
    await tester.pump();
    expect(ts.flagged, contains(3));
    await tester.pump(const Duration(minutes: 21));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('score')), findsOneWidget);
  });
}
