import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  void expectAccess() {
    for (final mode in ['editor', 'trainer', 'priority']) {
      expect(find.byKey(ValueKey('mode-$mode')), findsOneWidget);
    }
    expect(find.textContaining('Versión de prueba finalizada'), findsNothing);
  }

  for (final date in [DateTime.utc(2026, 12, 30, 5), DateTime.utc(2040)]) {
    testWidgets('acceso sin vencimiento al iniciar en $date', (tester) async {
      await tester.pumpWidget(HeroClixApp(clock: () => date));
      await tester.pumpAndSettle();
      expectAccess();
      final about = find.byKey(const ValueKey('open-about'));
      await tester.ensureVisible(about);
      await tester.pumpAndSettle();
      await tester.tap(about);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open-licenses')), findsOneWidget);
      expect(find.textContaining('Vence el'), findsNothing);
      expect(find.textContaining('30 de diciembre'), findsNothing);
    });
  }

  testWidgets('el editor sigue abierto al cruzar la fecha y reanudar', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 30, 4, 59, 59);
    await tester.pumpWidget(HeroClixApp(clock: () => now));
    await tester.pumpAndSettle();
    final editor = find.text('Abrir editor');
    await tester.ensureVisible(editor);
    await tester.pumpAndSettle();
    await tester.tap(editor);
    await tester.pumpAndSettle();
    final tool = find.byKey(const ValueKey('tool-movement'));
    expect(tool, findsOneWidget);
    now = DateTime.utc(2027);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(tool, findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime.utc(2040);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tool, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
