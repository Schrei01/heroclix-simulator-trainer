import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/app.dart';
import 'package:heroclix_simulator_trainer/domain/characters/character.dart';
import 'package:heroclix_simulator_trainer/infrastructure/local/android_scenario_files.dart';
import 'package:heroclix_simulator_trainer/presentation/editor/speed_power_picker.dart';
import 'package:heroclix_simulator_trainer/presentation/help/manual_screen.dart';

import 'character_editor_test.dart' show data, openEditor, openFigure, press;
import 'support/test_clock.dart';

void main() {
  testWidgets('Inicio ofrece ambos PDF oficiales y consulta PAC local', (
    t,
  ) async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AndroidScenarioFiles.channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        AndroidScenarioFiles.channel,
        null,
      ),
    );
    await t.pumpWidget(const HeroClixApp(clock: testClock));
    await press(t, 'open-manual');
    await press(t, 'manual-rules');
    await press(t, 'manual-pac');
    expect(
      calls.where((c) => c.method == 'openManual').map((c) => c.arguments),
      ManualScreen.documents.values,
    );
    await press(t, 'manual-speed');
    for (final p in SpeedPower.values) {
      expect(find.text(p.details.$1), findsOneWidget);
    }
  });
  testWidgets(
    'los doce poderes se pueden seleccionar, guardar y volver a editar',
    (t) async {
      final c = await openEditor(t);
      c.saveCharacter(data('A1'));
      await t.pumpAndSettle();
      expect(SpeedPower.values.length, 12);
      for (final power in SpeedPower.values) {
        await openFigure(t);
        await press(t, 'open-pac');
        await press(t, 'pac-speed');
        await press(t, 'pac-${power.name}');
        expect(find.text(power.details.$3), findsOneWidget);
        await press(t, 'picker-accept');
        await press(t, 'save-character');
        final f = c.value.characters.all.single;
        expect(f.speedPower, power);
        expect(f.speed, 6);
        expect(f.movementAbilities, isEmpty);
        expect(f.abilities, isEmpty);
      }
    },
  );
}
