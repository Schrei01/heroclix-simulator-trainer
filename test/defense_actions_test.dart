import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/application/board/attack_actions.dart';
import 'package:heroclix_simulator_trainer/application/board/defense_actions.dart';
import 'package:heroclix_simulator_trainer/application/board/movement_analysis.dart';
import 'package:heroclix_simulator_trainer/application/scenarios/scenario_codec.dart';
import 'package:heroclix_simulator_trainer/domain/characters/character.dart';
import 'package:heroclix_simulator_trainer/domain/movement/speed_actions.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/edge_wall.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/terrain.dart';
import 'package:heroclix_simulator_trainer/domain/rules/line_of_sight.dart';
import 'package:heroclix_simulator_trainer/presentation/editor/editor_controller.dart';

import 'support/vision_contract.dart';
import 'support/movement_contract.dart' show me;
import 'attack_actions_test.dart' show steps, hero;
import 'character_editor_test.dart'
    show keyed, openEditor, openFigure, press, edit;
import 'vision_editor_test.dart' show openRules;
import 'vision_state_test.dart' show visionSession;
import 'scenario_codec_test.dart' show sampleDocument;

Character unit(
  int n,
  String at,
  DefensePower? p, {
  String team = 'team-2',
  int? points,
  int? printed,
  String keys = '',
  int tokens = 0,
}) => vf(n, at).revised(
  CharacterDraft(
    name: 'P$n',
    teamId: team,
    position: vc(at),
    defensePower: p,
    range: 2,
    stats: (printed: printed, points: points, keywords: keys),
  ).status(tokens: tokens),
);
VisionSnapshot board(
  List<Character> figures, {
  List<EdgeWall> walls = const [],
  Map<String, TerrainType> terrain = const {},
}) => vs(
  columns: 7,
  source: false,
  destination: false,
  extras: figures,
  walls: walls,
  terrain: terrain,
);
Future<EditorController> start(WidgetTester t, VisionSnapshot w) async {
  final c = await openRules(t, data: w);
  await press(t, 'tool-movement');
  c.beginMovement('figure-1');
  await t.pumpAndSettle();
  return c;
}

void main() {
  for (final p in DefensePower.values) {
    test(
      'Ficha y escenario conservan ${p.name} junto a Ataque y Velocidad',
      () {
        const codec = ScenarioCodec();
        final map = codec.toMap(sampleDocument());
        final raw = (map['characters'] as List).first as Map;
        raw.addAll(<String, Object>{
          'defensePower': p.name,
          'attackPower': 'quake',
          'speedPower': 'charge',
          'defenseStats': {'printed': 18, 'points': 60, 'keywords': 'Uno, Dos'},
        });
        final s = codec.decode(codec.encode(codec.fromMap(map))).session;
        final f = s.characters.byId('figure-1')!.forAction(speed: 3);
        expect(f.data.at(vc('E4')).withTeam('team-2').defensePower, p);
        expect(f.stats, (printed: 18, points: 60, keywords: 'Uno, Dos'));
        expect(f.attackPower, AttackPower.quake);
        expect(f.speedPower, SpeedPower.charge);
      },
    );
  }
  test('Rechaza identificador desconocido y una barrera ocupada', () {
    const codec = ScenarioCodec();
    final map = codec.toMap(sampleDocument());
    map['barriers'] = [
      {'cell': 'B2', 'team': 'team-1'},
    ];
    expect(() => codec.fromMap(map), throwsFormatException);
    map.remove('barriers');
    ((map['characters'] as List).first as Map)['defensePower'] = 'bad';
    expect(() => codec.fromMap(map), throwsFormatException);
  });
  test(
    'Super Senses, Precision Strike y Regeneration para los seis resultados',
    () {
      for (var i = 1; i <= 6; i++) {
        expect(Defenses.evades(i), i >= 5);
        expect(Defenses.evades(i, precision: true), i == 6);
        expect(Defenses.healing(i), [1, 1, 2, 2, 3, 3][i - 1]);
      }
      expect(() => Defenses.healing(7), throwsRangeError);
    },
  );
  test('Combat Reflexes y Energy Shield se aplican al tipo correcto', () {
    for (final close in [false, true]) {
      final mode = close ? AttackMode.close : AttackMode.ranged;
      expect(
        Defenses.modifier(DefensePower.combatReflexes, mode),
        close ? 2 : 0,
      );
      expect(
        Defenses.modifier(
          DefensePower.energyShieldDeflection,
          mode,
          hindered: true,
        ),
        close ? 0 : 3,
      );
    }
  });
  test(
    'Reducción simple, penetrante, precisión, Pulse Wave y daño sin ataque',
    () {
      for (final p in [
        DefensePower.toughness,
        DefensePower.invincible,
        DefensePower.invulnerability,
        DefensePower.impervious,
      ]) {
        expect(Defenses.damage(p, 3), p == DefensePower.toughness ? 2 : 1);
        expect(Defenses.damage(p, 1), 0);
        expect(Defenses.damage(p, 1, precision: true), 1);
        expect(
          Defenses.damage(p, 3, penetrating: true, roll: 6),
          p == DefensePower.invincible ? 1 : 3,
        );
        expect(Defenses.damage(p, 1, suppressed: true), 1);
        expect(Defenses.damage(p, 0, precision: true), 0);
      }
      expect(Defenses.damage(DefensePower.impervious, 5, roll: 4), 3);
      expect(Defenses.damage(DefensePower.impervious, 5, roll: 5), 0);
      expect(
        Defenses.damage(DefensePower.impervious, 5, roll: 6, attack: false),
        3,
      );
      expect(
        Defenses.damage(DefensePower.impervious, 5, roll: 6, precision: true),
        1,
      );
    },
  );
  test('Defend exige adyacencia efectiva y amistad', () {
    final t = unit(2, 'B1', null);
    final ally = unit(3, 'C1', DefensePower.defend, printed: 19);
    final chars = [unit(1, 'A1', DefensePower.defend, team: 'team-1'), t, ally];
    expect(Defenses.defenders(board(chars), t).single.stats.printed, 19);
    expect(
      Defenses.defenders(
        board(chars, walls: [EdgeWall.between(vc('B1'), vc('C1'))]),
        t,
      ),
      isEmpty,
    );
  });
  test(
    'Mastermind permite menos puntos o palabra común y excluye impactados',
    () {
      final f = vf(1, 'A1'),
          t = unit(
            2,
            'C2',
            DefensePower.mastermind,
            points: 50,
            keys: 'Alpha, Beta',
          );
      final w = board([
        f,
        t,
        unit(3, 'D2', null, points: 49),
        unit(4, 'C3', null, points: 80, keys: ' beta '),
        unit(5, 'C1', null, points: 50),
        unit(6, 'B2', null, points: 20),
        unit(7, 'G1', null, points: 1),
      ]);
      expect(Defenses.redirects(w, f, t, {'figure-6'}).map((a) => a.label), [
        'C',
        'D',
      ]);
      expect(Defenses.redirects(w, t, t, {}), isEmpty);
    },
  );
  test('Willpower quita una ficha con 5–6 y nunca baja de cero', () {
    final s = visionSession(
      board([unit(1, 'A1', DefensePower.willpower, tokens: 2)]),
    );
    expect(Defenses.willpower(s, 'figure-1', 4), same(s));
    var next = Defenses.willpower(s, 'figure-1', 5);
    expect(next.characters.all.single.combat.tokens, 1);
    next = Defenses.willpower(next, 'figure-1', 6);
    expect(
      Defenses.willpower(
        next,
        'figure-1',
        6,
      ).characters.all.single.combat.tokens,
      0,
    );
  });
  final f = unit(1, 'A1', DefensePower.barrier, team: 'team-1');
  test(
    'Barrier mínimo 4, máximo 4, sin repetidas, ocupadas, sin visión ni huecos',
    () {
      final w = board(
        [f, unit(2, 'B2', null)],
        terrain: {'B1': TerrainType.blocking},
      );
      bool valid(String path) =>
          Defenses.valid(w, f, path.split(' ').map(vc).toList());
      expect(valid('A2 A3 B3 C3'), true);
      expect(valid('A2 B3 C3 D3 E3'), false);
      for (final bad in ['B2', 'B1', 'C1', 'A2 A2', 'A2 D2', 'F1']) {
        expect(valid(bad), false, reason: bad);
      }
      expect(Defenses.valid(board([f]), f, [vc('E1')]), true);
    },
  );
  test('Barrier bloquea visión y movimiento, expira aunque se pierda el poder y respeta terreno impreso', () {
    final s = visionSession(
      board([f, unit(2, 'D1', null)], terrain: {'B1': TerrainType.water}),
    );
    final placed = Defenses.barrier(s, f, [vc('B1')]);
    final w = MovementAnalysis().snapshot(placed);
    expect(me(w, 'A1 B1').canConfirm, false);
    expect(Attacks.sees(w, f, vc('D1'), 4), false);
    expect(Attacks.startTurn(placed, 'team-2').terrain.barriers, isNotEmpty);
    final lost = placed.editCharacter(f.id, vf(1, 'A1').data);
    final end = Attacks.startTurn(lost, f.teamId);
    expect(end.terrain.at(vc('B1')).type, TerrainType.water);
    final destroyed = Attacks.quake(placed, f);
    expect(destroyed.terrain.barriers, isEmpty);
    expect(destroyed.terrain.debrisCells, contains(vc('B1')));
    expect(destroyed.terrain.baseAt(vc('B1')).type, TerrainType.water);
  });
  testWidgets(
    'PAC alterna tres secciones y cancelar conserva Defensa y sus datos',
    (t) async {
      final c = await openEditor(t);
      c.saveCharacter(f.data);
      await t.pumpAndSettle();
      await openFigure(t);
      await steps(t, [
        'open-pac',
        'pac-defense',
        'pac-defend',
        'defense-stats',
      ]);
      await edit(t, 'defense-printed', '18');
      await edit(t, 'defense-points', '60');
      await edit(t, 'defense-keywords', 'Team');
      await press(t, 'pac-speed');
      expect(keyed('pac-defend'), findsNothing);
      await steps(t, [
        'pac-charge',
        'pac-attack',
        'pac-quake',
        'picker-accept',
        'open-pac',
        'pac-defense',
        'pac-defense-none',
        'picker-cancel',
        'save-character',
      ]);
      final saved = c.value.characters.all.single;
      expect(saved.defensePower, DefensePower.defend);
      expect(saved.stats, (printed: 18, points: 60, keywords: 'Team'));
      expect(saved.attackPower, AttackPower.quake);
      expect(saved.speedPower, SpeedPower.charge);
    },
  );
  testWidgets('Barrier se coloca y deshace en el mapa', (t) async {
    final c = await start(t, board([f, unit(2, 'E1', null)]));
    await steps(t, [
      'pac-defense-action',
      'pac-option-barrier',
      'attack-cell-B1',
      'attack-cell-C1',
      'attack-apply',
    ]);
    expect(c.value.terrain.barriers.length, 2);
    c.undo();
    expect(c.value.terrain.barriers, isEmpty);
  });
  testWidgets('Regeneration redondea 5 a 3 clics', (t) async {
    await start(
      t,
      board([unit(1, 'A1', DefensePower.regeneration, team: 'team-1')]),
    );
    await steps(t, ['pac-defense-action', 'pac-option-regen', 'pac-option-5']);
    expect(find.textContaining('curación · 3'), findsOneWidget);
  });
  testWidgets('Willpower se resuelve al iniciar turno y se puede deshacer', (
    t,
  ) async {
    final c = await start(
      t,
      board([unit(1, 'A1', DefensePower.willpower, tokens: 1, team: 'team-1')]),
    );
    await steps(t, ['pac-defense-action', 'pac-option-turn', 'pac-option-6']);
    expect(c.value.characters.all.single.combat.tokens, 0);
    c.undo();
    expect(c.value.characters.all.single.combat.tokens, 1);
  });
  testWidgets('Super Senses evita la ficha de Incapacitate', (t) async {
    final c = await start(
      t,
      board([
        hero(AttackPower.incapacitate),
        unit(2, 'B1', DefensePower.superSenses),
      ]),
    );
    await steps(t, [
      'pac-attack-action',
      'pac-option-close',
      'pac-option-0',
      'pac-option-token',
      'pac-option-5',
    ]);
    expect(find.textContaining('Evasión'), findsOneWidget);
    expect(c.value.characters.byId('figure-2')!.combat.tokens, 0);
  });
  testWidgets('Invincible reduce daño penetrante en el flujo de ataque', (
    t,
  ) async {
    await start(
      t,
      board([
        hero(AttackPower.psychicBlast),
        unit(2, 'D1', DefensePower.invincible),
      ]),
    );
    await steps(t, [
      'pac-attack-action',
      'pac-option-range',
      'pac-option-0',
      'pac-option-hit',
      'pac-option-3',
    ]);
    expect(find.textContaining('3 → 1'), findsOneWidget);
  });

  test('Barrera guardada y recargada conserva el equipo y no altera el terreno al expirar', () {
    const codec = ScenarioCodec();
    final map = codec.toMap(sampleDocument());
    map['barriers'] = [
      {'cell': 'D4', 'team': 'team-1'},
    ];
    final s = codec.decode(codec.encode(codec.fromMap(map))).session;
    expect(s.terrain.at(vc('D4')).type, TerrainType.blocking);
    expect(
      Attacks.startTurn(s, 'team-1').terrain.at(vc('D4')).type,
      TerrainType.hindering,
    );
  });
  testWidgets('Mastermind transfiere a Toughness y aplica su reducción', (
    t,
  ) async {
    await start(
      t,
      board([
        vf(1, 'A1'),
        unit(2, 'B1', DefensePower.mastermind, points: 50),
        unit(3, 'C1', DefensePower.toughness, points: 40),
      ]),
    );
    await steps(t, [
      'basic-attack',
      'pac-option-0',
      'pac-option-hit',
      'pac-option-figure-3',
      'pac-option-3',
    ]);
    expect(find.textContaining('C · Daño 3 → 2'), findsOneWidget);
  });
  testWidgets('Impervious evita el daño de un ataque sin anular un impacto', (
    t,
  ) async {
    await start(
      t,
      board([vf(1, 'A1'), unit(2, 'B1', DefensePower.impervious)]),
    );
    await steps(t, [
      'basic-attack',
      'pac-option-0',
      'pac-option-hit',
      'pac-option-4',
      'pac-option-5',
    ]);
    expect(find.textContaining('4 → 0'), findsOneWidget);
  });
  testWidgets('Defend muestra el valor sustituido con Combat Reflexes', (
    t,
  ) async {
    await start(
      t,
      board([
        vf(1, 'A1'),
        unit(2, 'B1', DefensePower.combatReflexes, printed: 16),
        unit(3, 'C1', DefensePower.defend, printed: 18),
      ]),
    );
    await press(t, 'basic-attack');
    expect(find.textContaining('DEF 18'), findsOneWidget);
    expect(find.textContaining('Defend C · 20'), findsOneWidget);
  });
  testWidgets('Poison contra Toughness reduce sin tirada', (t) async {
    await start(
      t,
      board([hero(AttackPower.poison), unit(2, 'B1', DefensePower.toughness)]),
    );
    await steps(t, ['pac-attack-action', 'pac-option-area', 'attack-apply']);
    expect(find.textContaining('1 → 0'), findsOneWidget);
  });
}
