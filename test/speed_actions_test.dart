import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/domain/characters/character.dart';
import 'package:heroclix_simulator_trainer/domain/characters/movement_ability.dart';
import 'package:heroclix_simulator_trainer/domain/characters/vision_ability.dart';
import 'package:heroclix_simulator_trainer/domain/movement/movement.dart';
import 'package:heroclix_simulator_trainer/domain/movement/speed_actions.dart';
import 'package:heroclix_simulator_trainer/domain/movement/route_planner.dart';
import 'package:heroclix_simulator_trainer/domain/rules/line_of_sight.dart';
import 'package:heroclix_simulator_trainer/domain/rules/target_analysis_service.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/terrain.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/edge_wall.dart';

import 'support/movement_contract.dart';
import 'support/vision_contract.dart';
import 'character_editor_test.dart' show press, keyed;
import 'vision_editor_test.dart' show openRules;

Character actor(
  SpeedPower? power, {
  int n = 1,
  String at = 'A1',
  int speed = 5,
  int range = 1,
  List<MovementAbility> im = const [],
  List<VisionAbility> it = const [],
}) {
  final f = vf(n, at);
  return f.revised(
    CharacterDraft(
      name: f.name,
      position: f.position,
      teamId: n == 1 ? 'team-1' : 'team-2',
      speedPower: power,
      speed: speed,
      range: range,
      movementAbilities: im,
      abilities: it,
    ),
  );
}

VisionSnapshot board(
  Character f, {
  String? enemy,
  SpeedPower? other,
  Map<String, TerrainType> terrain = const {},
  bool indoor = false,
  List<EdgeWall> walls = const [],
  Map<String, int> levels = const {},
  List<Character> extra = const [],
}) {
  final w = mw(columns: 8, terrain: terrain, elevations: levels, walls: walls);
  return VisionSnapshot(
    dimensions: w.dimensions,
    terrain: indoor
        ? w.terrain.setEnvironment(MapEnvironment.indoor)
        : w.terrain,
    walls: w.walls,
    characters: [
      f,
      if (enemy != null) actor(other, n: 2, at: enemy),
      ...extra,
    ],
  );
}

void main() {
  const rules = SpeedActions.movement;
  const normal = MovementContext(usePower: false);
  for (final p in [
    SpeedPower.charge,
    SpeedPower.runningShot,
    SpeedPower.sidestep,
  ]) {
    test('$p · presupuesto, elección MOVE y búsqueda', () {
      final w = board(actor(p));
      final budget = p == SpeedPower.sidestep ? 2 : 3;
      expect(me(w, 'A1 B1').budget, budget);
      expect(me(w, 'A1 B1 C1 D1 E1').canConfirm, false);
      expect(me(w, 'A1 B1 C1 D1 E1', context: normal).canConfirm, true);
      expect(
        const RoutePlanner().search(w, 'figure-1', vc('E1')).routes,
        isEmpty,
      );
      expect(w.characters.first.speed, 5);
    });
  }
  test('Leap/Climb y Phasing distinguen interior y exterior, ocupación y elevación', () {
    for (final indoor in [true, false]) {
      for (final p in [SpeedPower.leapClimb, SpeedPower.phasingTeleport]) {
        final w = board(
          actor(p),
          indoor: indoor,
          terrain: {'B1': TerrainType.blocking},
          levels: {'C1': 2},
          enemy: 'D1',
        );
        expect(
          me(w, 'A1 B1 C1 D1 E1').canConfirm,
          !indoor || p == SpeedPower.phasingTeleport,
        );
        expect(me(w, 'A1 B1').canConfirm, false);
        expect(me(w, 'A1 B1 C1 D1').canConfirm, false);
      }
    }
    final w = board(actor(SpeedPower.phasingTeleport), enemy: 'B1');
    expect(me(w, 'A1 B1 C1').canConfirm, true);
    expect(me(w, 'A1 B1 C1', context: normal).canConfirm, false);
  });
  test('Plasticity, excepciones y reentrada tras separación', () {
    for (final p in <SpeedPower?>[
      null,
      SpeedPower.plasticity,
      SpeedPower.leapClimb,
      SpeedPower.hypersonicSpeed,
      SpeedPower.phasingTeleport,
    ]) {
      final w = board(actor(p), enemy: 'A2', other: SpeedPower.plasticity);
      final threshold = p == null
          ? 6
          : p == SpeedPower.plasticity
          ? 2
          : 4;
      for (var roll = 1; roll <= 6; roll++) {
        expect(
          me(
            w,
            'A1 B1 C1',
            context: MovementContext(usePower: false, breakRoll: roll),
          ).canConfirm,
          roll >= threshold,
        );
      }
    }
    final w = board(
      actor(SpeedPower.charge),
      enemy: 'A2',
      extra: [actor(null, at: 'C2', n: 3)],
    );
    expect(
      me(
        w,
        'A1 B1 C1',
        context: const MovementContext(breakRoll: 6),
      ).canConfirm,
      false,
    );
  });
  test('Earthbound suprime IM e IT incluso en laboratorio', () {
    final f = actor(
      SpeedPower.earthboundNeutralized,
      im: [MovementAbility.blocking],
      it: [VisionAbility.blocking],
    );
    final w = board(f, enemy: 'D1', terrain: {'B1': TerrainType.blocking});
    expect(me(w, 'A1 B1 C1').canConfirm, false);
    expect(
      const TargetAnalysisService()
          .evaluate(w, f.id, VisionContext(laboratoryAbilities: f.abilities))
          .targets
          .single
          .vision
          .status,
      VisionStatus.blocked,
    );
    expect(f.abilities, isNotEmpty);
  });
  test('Stealth distingue turno, adyacencia e IT', () {
    for (final adjacent in [false, true]) {
      for (final ignore in [false, true]) {
        for (final turn in [false, true]) {
          final dest = adjacent ? 'B1' : 'D1';
          final f = actor(null, it: ignore ? [VisionAbility.hindering] : []);
          final w = board(
            f,
            enemy: dest,
            other: SpeedPower.stealth,
            terrain: {dest: TerrainType.hindering},
          );
          final result = const TargetAnalysisService()
              .evaluate(w, f.id, VisionContext(targetTurn: turn))
              .targets
              .single;
          expect(
            result.vision.status,
            ignore
                ? VisionStatus.clear
                : turn || adjacent
                ? VisionStatus.hindered
                : VisionStatus.blocked,
          );
        }
      }
    }
  });
  test(
    'Hypersonic reparte velocidad, reduce alcance y no atraviesa rivales',
    () {
      final w = board(actor(SpeedPower.hypersonicSpeed, range: 5), enemy: 'C1');
      const second = MovementContext(spent: 3, afterAttack: true);
      expect(rules.figure(w, 'figure-1', second)!.range, 3);
      expect(me(w, 'A1 A2', context: second).budget, 2);
      expect(me(w, 'A1 B1 C1 D1').canConfirm, false);
      expect(SpeedActions.followUp(w.characters.first, second), isNull);
    },
  );
  test('Force Blast y Mind Control usan mínimo cuatro con visión', () {
    for (final p in [SpeedPower.forceBlast, SpeedPower.mindControl]) {
      final f = actor(p);
      for (final dest in ['E1', 'F1']) {
        final mode = p == SpeedPower.forceBlast
            ? AttackMode.push
            : AttackMode.either;
        expect(
          SpeedActions.targets(
            board(f, enemy: dest),
            f,
            mode,
            minimumFour: true,
          ).isNotEmpty,
          dest == 'E1',
        );
        expect(
          SpeedActions.targets(
            board(f, enemy: dest, terrain: {'B1': TerrainType.blocking}),
            f,
            mode,
            minimumFour: true,
          ),
          isEmpty,
        );
      }
    }
  });
  test('Retroceso, colisiones, caída y dirección diagonal', () {
    final f = actor(SpeedPower.forceBlast);
    void check(VisionSnapshot w, String end, int damage) => expect(
      SpeedActions.push(w, f, w.characters[1]),
      (end: vc(end), damage: damage),
    );
    check(board(f, enemy: 'B1'), 'E1', 0);
    check(board(f, enemy: 'H1'), 'H1', 1);
    check(board(f, enemy: 'B1', extra: [vf(3, 'D1')]), 'C1', 0);
    check(
      board(f, enemy: 'B1', walls: [EdgeWall.between(vc('C1'), vc('D1'))]),
      'C1',
      1,
    );
    check(board(f, enemy: 'B1', levels: {'B1': 2}), 'C1', 1);
    check(
      board(f, enemy: 'B1', terrain: {'C1': TerrainType.blocking}),
      'B1',
      1,
    );
    check(board(f, enemy: 'D2'), 'F4', 1);
  });
  for (final p in [
    SpeedPower.forceBlast,
    SpeedPower.flurry,
    SpeedPower.mindControl,
    SpeedPower.hypersonicSpeed,
    SpeedPower.runningShot,
    SpeedPower.charge,
  ]) {
    testWidgets('Mesa · $p', (t) async {
      final c = await openRules(
        t,
        data: board(
          actor(p, range: 5),
          enemy: p == SpeedPower.flurry
              ? 'B1'
              : p == SpeedPower.charge
              ? 'C1'
              : 'D1',
        ),
      );
      await press(t, 'tool-movement');
      c.beginMovement('figure-1');
      await t.pumpAndSettle();
      Future<void> option(Object i) => press(t, 'pac-option-$i');
      if (SpeedActions.moves.contains(p)) {
        c.movementCell(vc('B1'));
        await t.pumpAndSettle();
        await press(t, 'movement-apply');
        await option(0);
        await option(1);
        if (p == SpeedPower.hypersonicSpeed) {
          expect(c.movement.result!.budget, 4);
          expect(keyed('pac-zero'), findsNothing);
        } else {
          expect(c.movement.sourceId, isNull);
        }
        return;
      }
      await press(t, 'pac-action');
      if (p == SpeedPower.forceBlast) {
        await option(1);
        await option(0);
        await option(true);
        expect(c.value.characters.byId('figure-2')!.position, vc('G1'));
        c.undo();
        expect(c.value.characters.byId('figure-2')!.position, vc('D1'));
      } else if (p == SpeedPower.mindControl) {
        await option(0);
        await option(true);
        expect(c.movement.result!.budget, 3);
        expect(c.movement.context.controlTeam, 'team-1');
        c.movementCell(vc('C1'));
        await t.pumpAndSettle();
        await press(t, 'movement-apply');
        expect(c.value.characters.byId('figure-2')!.teamId, 'team-2');
        expect(c.value.characters.byId('figure-2')!.position, vc('C1'));
      } else {
        await option(0);
        await option(1);
        expect(find.text('Flurry · 2/2'), findsOneWidget);
        await option(0);
        await option(1);
        expect(keyed('pac-action'), findsOneWidget);
      }
    });
  }

  testWidgets(
    'Plasticity fallida termina Charge sin ataque ni desplazamiento',
    (t) async {
      final c = await openRules(
        t,
        data: board(
          actor(SpeedPower.charge),
          enemy: 'A2',
          other: SpeedPower.plasticity,
        ),
      );
      await press(t, 'tool-movement');
      c.beginMovement('figure-1');
      await t.pumpAndSettle();
      await press(t, 'pac-break');
      await press(t, 'pac-option-5');
      expect(keyed('pac-zero'), findsNothing);
      c.movementCell(vc('B1'));
      expect(c.confirmMovement(), isNotNull);
      expect(c.value.characters.byId('figure-1')!.position, vc('A1'));
      await t.pumpAndSettle();
      await press(t, 'pac-break');
      expect(c.movement.sourceId, isNull);
    },
  );
  testWidgets(
    'Mind Control ataca antes de mover, elimina y revierte el equipo',
    (t) async {
      final c = await openRules(
        t,
        data: board(
          actor(SpeedPower.mindControl),
          enemy: 'D1',
          extra: [actor(null, n: 3, at: 'E1')],
        ),
      );
      await press(t, 'tool-movement');
      c.beginMovement('figure-1');
      await t.pumpAndSettle();
      for (final key in [
        'pac-action',
        'pac-option-0',
        'pac-option-true',
        'pac-zero',
        'pac-option-0',
        'pac-option-3',
      ]) {
        await press(t, key);
      }
      expect(c.value.characters.byId('figure-3'), isNull);
      expect(c.movement.context.afterAttack, true);
      expect(c.movement.result!.budget, 3);
      c.movementCell(vc('C1'));
      await t.pumpAndSettle();
      await press(t, 'movement-apply');
      expect(c.value.characters.byId('figure-2')!.teamId, 'team-2');
      expect(c.value.characters.byId('figure-2')!.position, vc('C1'));
      expect(c.movement.sourceId, isNull);
    },
  );
  testWidgets('Sidestep alterna con MOVE sin perder el trazo', (t) async {
    final c = await openRules(t, data: board(actor(SpeedPower.sidestep)));
    await press(t, 'tool-movement');
    c.beginMovement('figure-1');
    c.updateMovement((m) => m.appendCells(['B1', 'C1', 'D1'].map(vc)));
    await t.pumpAndSettle();
    expect(c.movement.result!.canConfirm, false);
    await press(t, 'pac-mode');
    expect(c.movement.result!.canConfirm, true);
    expect(c.movement.result!.budget, 5);
    await press(t, 'pac-mode');
    expect(c.movement.result!.canConfirm, false);
  });
  test(
    'IM e IT no conceden permisos al rival y la base múltiple no retrocede',
    () {
      final f = actor(SpeedPower.runningShot, it: [VisionAbility.adjacent]);
      final w = board(f, enemy: 'B1');
      expect(SpeedActions.targets(w, f, AttackMode.ranged), isNotEmpty);
      expect(
        SpeedActions.targets(
          w,
          actor(SpeedPower.runningShot),
          AttackMode.ranged,
        ),
        isEmpty,
      );
      final multi = vf(2, 'B1', team: 'team-2', footprint: Footprint.square2);
      expect(
        SpeedActions.targets(board(f, extra: [multi]), f, AttackMode.push),
        isEmpty,
      );
    },
  );
}
