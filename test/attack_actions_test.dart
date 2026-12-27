import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/application/board/attack_actions.dart';
import 'package:heroclix_simulator_trainer/application/board/movement_analysis.dart';
import 'package:heroclix_simulator_trainer/application/scenarios/scenario_codec.dart';
import 'package:heroclix_simulator_trainer/domain/characters/character.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/terrain.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/edge_wall.dart';
import 'package:heroclix_simulator_trainer/domain/rules/line_of_sight.dart';
import 'package:heroclix_simulator_trainer/presentation/editor/editor_controller.dart';

import 'support/vision_contract.dart';
import 'character_editor_test.dart' show press, keyed, openEditor, openFigure;
import 'vision_editor_test.dart' show openRules;
import 'vision_state_test.dart' show visionSession;
import 'scenario_codec_test.dart' show sampleDocument;

Character hero(AttackPower p, {SpeedPower? speed}) => vf(1, 'A1').revised(
  CharacterDraft(
    name: 'A',
    teamId: 'team-1',
    position: vc('A1'),
    attackPower: p,
    speedPower: speed,
  ),
);
Character enemy(String cell) => vf(2, cell, team: 'team-2');
VisionSnapshot table(
  AttackPower p, {
  String dest = 'B1',
  SpeedPower? speed,
  List<Character> extra = const [],
}) => vs(
  source: false,
  destination: false,
  columns: 6,
  extras: [
    hero(p, speed: speed),
    enemy(dest),
    ...extra,
  ],
);
Future<EditorController> start(
  WidgetTester t,
  AttackPower p, {
  String dest = 'B1',
  SpeedPower? speed,
  List<Character> extra = const [],
}) async {
  final c = await openRules(
    t,
    data: table(p, dest: dest, speed: speed, extra: extra),
  );
  await press(t, 'tool-movement');
  c.beginMovement('figure-1');
  await t.pumpAndSettle();
  return c;
}

Future<void> steps(WidgetTester t, List<String> keys) async {
  for (final k in keys) {
    expect(keyed(k), findsOneWidget, reason: k);
    await press(t, k);
  }
}

void main() {
  test(
    '12 poderes, estado y marcadores sobreviven al JSON sin alterar velocidad',
    () {
      const codec = ScenarioCodec();
      final obj = codec.toMap(sampleDocument());
      final raw = (obj['characters'] as List).first as Map;
      raw['speedPower'] = 'charge';
      raw['combat'] = {'moved': true, 'tokens': 2, 'holding': false};
      obj['pacMarkers'] = [
        {'cell': 'A1', 'owner': 'team-1'},
      ];
      for (final p in AttackPower.values) {
        raw['attackPower'] = p.name;
        final s = codec.decode(codec.encode(codec.fromMap(obj))).session;
        final f = s.characters.byId('figure-1')!;
        expect(f.speedPower, SpeedPower.charge);
        expect(f.data.at(vc('C2')).withTeam('team-2').attackPower, p);
        expect(f.combat.tokens, 2);
        expect(s.terrain.at(vc('A1')).type, TerrainType.hindering);
      }
      raw['attackPower'] = 'unknown';
      expect(() => codec.fromMap(obj), throwsFormatException);
    },
  );
  test('Blades y Precision Strike respetan los mínimos', () {
    expect(Attacks.blades(5, 1), 4);
    expect(Attacks.blades(2, 6), 6);
    expect(() => Attacks.blades(2, 7), throwsRangeError);
    expect(Attacks.precision(3, 4), 1);
    expect(Attacks.precision(0, 1), 0);
  });
  test(
    'Energy Explosion incluye aliados adyacentes y excluye rivales distantes',
    () {
      final w = table(
        AttackPower.energyExplosion,
        dest: 'C1',
        extra: [
          vf(3, 'D2'),
          vf(4, 'F1', team: 'team-2'),
        ],
      );
      expect(
        Attacks.area(
          w,
          w.characters.first,
          AttackPower.energyExplosion,
          primary: w.characters[1],
        ).map((t) => t.label),
        ['B', 'C'],
      );
    },
  );
  test(
    'Pulse Wave ignora personajes y Stealth, respeta muros y exige rival',
    () {
      final f = hero(AttackPower.pulseWave);
      final stealth = enemy('D1').revised(
        CharacterDraft(
          name: 'D',
          teamId: 'team-2',
          position: vc('D1'),
          speedPower: SpeedPower.stealth,
        ),
      );
      for (final blocked in [false, true]) {
        final w = vs(
          source: false,
          destination: false,
          extras: [f, vf(3, 'B1'), stealth],
          terrain: {'D1': TerrainType.hindering},
          walls: [if (blocked) EdgeWall.between(vc('C1'), vc('D1'))],
        );
        expect(
          Attacks.area(w, f, AttackPower.pulseWave).length,
          blocked ? 0 : 2,
        );
      }
    },
  );
  test('Quake destruye antes de comprobar adyacencia, respeta humo y terreno lejano', () {
    final f = hero(AttackPower.quake);
    final s = visionSession(
      vs(
        source: false,
        destination: false,
        extras: [f, enemy('B1')],
        terrain: {'A2': TerrainType.blocking, 'D4': TerrainType.blocking},
        walls: [EdgeWall.between(vc('A1'), vc('B1'))],
      ),
    );
    final next = Attacks.quake(
      Attacks.markers(s, [(cell: vc('B2'), owner: 'team-1')]),
      f,
    );
    expect(
      next.terrain.debrisCells,
      containsAll([vc('A2'), vc('A1'), vc('B1')]),
    );
    expect(next.terrain.at(vc('D4')).type, TerrainType.blocking);
    expect(next.terrain.marked(vc('B2')), true);
    expect(
      Attacks.area(
        MovementAnalysis().snapshot(next),
        f,
        AttackPower.quake,
      ).single.label,
      'B',
    );
  });
  test(
    'Smoke Cloud exige cadena, rango, visión, máximo 6 y una penalización',
    () {
      final w = table(AttackPower.smokeCloud);
      final f = w.characters.first;
      bool valid(String cells) =>
          Attacks.smokeValid(w, f, cells.split(' ').map(vc).toList());
      expect(valid('B1 B2 C2 D2 D3 D4'), true);
      for (final bad in ['B1 B1', 'B1 D2', 'B1 B2 C2 D2 D3 D4 E4', 'F1']) {
        expect(valid(bad), false);
      }
      final s = Attacks.markers(visionSession(w), [
        (cell: vc('B1'), owner: 'team-1'),
      ]);
      expect(
        Attacks.smokePenalty(MovementAnalysis().snapshot(s), w.characters.last),
        true,
      );
      expect(Attacks.startTurn(s, 'team-2').terrain.markers, isNotEmpty);
      expect(Attacks.startTurn(s, 'team-1').terrain.markers, isEmpty);
    },
  );
  test('Poison bloquea después de mover y vuelve con inicio de turno', () {
    final w = table(AttackPower.poison);
    final moved = visionSession(w).moveCharacter('figure-1', vc('A2'));
    for (final s in [moved, Attacks.startTurn(moved, 'team-1')]) {
      expect(
        Attacks.area(
          MovementAnalysis().snapshot(s),
          s.characters.all.first,
          AttackPower.poison,
        ).length,
        s == moved ? 0 : 1,
      );
    }
  });
  test('Incapacitate no supera dos fichas', () {
    var s = visionSession(table(AttackPower.incapacitate));
    for (int i = 0; i < 3; i++) {
      s = Attacks.incapacitate(s, s.characters.byId('figure-2')!);
    }
    expect(s.characters.byId('figure-2')!.combat.tokens, 2);
  });
  test('Telekinesis comprueba equipo, ocupación y línea doble', () {
    final ally = vf(3, 'A3');
    final w = table(AttackPower.telekinesis, extra: [ally]);
    bool legal(String a) => Attacks.tkDestination(
      w,
      w.characters.first,
      ally.position,
      vc(a),
      ally: ally,
    );
    final corner = vf(3, 'A2');
    final blocked = table(AttackPower.telekinesis, extra: [corner]);
    expect(
      Attacks.tkDestination(
        blocked,
        blocked.characters.first,
        corner.position,
        vc('B2'),
        ally: corner,
      ),
      false,
    );
    expect(legal('B3'), true);
    expect(legal('B1'), false);
    expect(legal('C1'), false);
    expect(legal('F3'), false);
    expect(
      Attacks.tkDestination(
        w,
        w.characters.first,
        vc('B1'),
        vc('B2'),
        ally: w.characters[1],
      ),
      false,
    );
  });
  testWidgets('PAC inicia plegada, solo abre una sección y permite cancelar', (
    t,
  ) async {
    final c = await openEditor(t);
    c.saveCharacter(hero(AttackPower.quake).data);
    await t.pumpAndSettle();
    await openFigure(t);
    await press(t, 'open-pac');
    expect(keyed('pac-charge'), findsNothing);
    expect(keyed('pac-quake'), findsNothing);
    await steps(t, ['pac-speed', 'pac-charge', 'pac-attack']);
    expect(keyed('pac-charge'), findsNothing);
    await steps(t, [
      'pac-smokeCloud',
      'picker-accept',
      'open-pac',
      'pac-attack',
      'pac-poison',
      'picker-cancel',
      'save-character',
    ]);
    expect(c.value.characters.all.single.attackPower, AttackPower.smokeCloud);
    expect(c.value.characters.all.single.speedPower, SpeedPower.charge);
  });
  testWidgets('Smoke Cloud aparece y se deshace sin perder la base', (t) async {
    final c = await start(t, AttackPower.smokeCloud);
    await steps(t, [
      'pac-attack-action',
      'pac-option-smoke',
      'attack-cell-B1',
      'attack-cell-C1',
      'attack-apply',
    ]);
    expect(c.value.terrain.markers.length, 2);
    c.undo();
    expect(c.value.terrain.markers, isEmpty);
  });
  testWidgets('Flurry puede usar Incapacitate en cada ataque', (t) async {
    final c = await start(
      t,
      AttackPower.incapacitate,
      speed: SpeedPower.flurry,
    );
    await steps(t, [
      'pac-action',
      'pac-option-0',
      'pac-option-token',
      'pac-option-0',
      'pac-option-token',
    ]);
    expect(c.value.characters.byId('figure-2')!.combat.tokens, 2);
  });
  for (final p in [
    AttackPower.stealEnergy,
    AttackPower.superStrength,
    AttackPower.psychicBlast,
  ]) {
    testWidgets('Ataque individual · $p', (t) async {
      final range = p == AttackPower.psychicBlast;
      await start(t, p, dest: range ? 'D1' : 'B1');
      await steps(t, [
        'pac-attack-action',
        range ? 'pac-option-range' : 'pac-option-close',
        'pac-option-0',
      ]);
      if (range) expect(find.textContaining('penetrante'), findsOneWidget);
      await press(t, 'pac-option-hit');
      if (p == AttackPower.superStrength) {
        expect(find.text('KNOCKBACK'), findsOneWidget);
      }
      if (p == AttackPower.stealEnergy) {
        expect(find.textContaining('Cura 1 clic'), findsOneWidget);
      }
    });
  }

  testWidgets(
    'Telekinesis coloca un aliado, marca colocación y admite deshacer',
    (t) async {
      final c = await start(t, AttackPower.telekinesis, extra: [vf(3, 'A3')]);
      await steps(t, [
        'pac-attack-action',
        'pac-option-tk',
        'pac-option-1',
        'attack-cell-B3',
      ]);
      expect(c.value.characters.byId('figure-3')!.position, vc('B3'));
      expect(c.value.characters.byId('figure-3')!.combat.moved, true);
      c.undo();
      expect(c.value.characters.byId('figure-3')!.position, vc('A3'));
    },
  );
  testWidgets(
    'Super Strength recoge y suelta el marcador sin alterar el mapa impreso',
    (t) async {
      final c = await start(t, AttackPower.superStrength, dest: 'D1');
      await steps(t, [
        'pac-attack-action',
        'pac-option-marker',
        'attack-cell-B1',
      ]);
      c.beginMovement('figure-1');
      await t.pumpAndSettle();
      await steps(t, [
        'pac-attack-action',
        'pac-option-hold',
        'attack-cell-B1',
      ]);
      expect(c.value.characters.byId('figure-1')!.combat.holding, true);
      c.beginMovement('figure-1');
      await t.pumpAndSettle();
      await steps(t, [
        'pac-attack-action',
        'pac-option-hold',
        'attack-cell-A2',
      ]);
      expect(c.value.terrain.marked(vc('A2')), true);
      expect(c.value.characters.byId('figure-1')!.combat.holding, false);
    },
  );
  testWidgets(
    'Running Shot ofrece Energy Explosion al terminar el movimiento',
    (t) async {
      final c = await start(
        t,
        AttackPower.energyExplosion,
        speed: SpeedPower.runningShot,
        dest: 'D1',
        extra: [vf(3, 'E1')],
      );
      c.movementCell(vc('B1'));
      await t.pumpAndSettle();
      await steps(t, ['movement-apply', 'pac-option-true', 'pac-option-0']);
      expect(find.textContaining('E1'), findsWidgets);
      await press(t, 'attack-apply');
      expect(c.value.characters.byId('figure-1')!.position, vc('B1'));
    },
  );
}
