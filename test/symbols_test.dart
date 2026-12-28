import 'package:flutter_test/flutter_test.dart';
import 'package:heroclix_simulator_trainer/application/scenarios/scenario_codec.dart';
import 'package:heroclix_simulator_trainer/domain/characters/character.dart';
import 'package:heroclix_simulator_trainer/domain/characters/vision_ability.dart';
import 'package:heroclix_simulator_trainer/domain/movement/movement.dart';
import 'package:heroclix_simulator_trainer/domain/movement/speed_actions.dart';
import 'package:heroclix_simulator_trainer/domain/rules/line_of_sight.dart';
import 'package:heroclix_simulator_trainer/domain/rules/target_analysis_service.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/edge_wall.dart';
import 'package:heroclix_simulator_trainer/domain/terrain/terrain.dart';

import 'support/vision_contract.dart';
import 'support/movement_contract.dart';
import 'character_editor_test.dart' show openEditor, startFigure, press, keyed;
import 'scenario_codec_test.dart' show sampleDocument;

Character fig({
  int id = 1,
  Footprint footprint = Footprint.single,
  String cell = 'A1',
  SpeedSymbol symbol = SpeedSymbol.standard,
  VehicleMode pilot = VehicleMode.unpiloted,
  FigureSize size = FigureSize.normal,
  DamagePower? power,
  SpeedPower? speed,
}) => vf(id, cell).revised(
  CharacterDraft(
    name: 'Test',
    footprint: footprint,
    teamId: id == 1 ? 'team-1' : 'team-2',
    position: vc(cell),
    speed: 6,
    range: 8,
    size: size,
    speedSymbol: symbol,
    vehicleMode: pilot,
    damagePower: power,
    speedPower: speed,
  ),
);
VisionSnapshot board(
  Character f, {
  Character? enemy,
  bool indoor = false,
  bool wall = false,
  Map<String, TerrainType> tiles = const {},
  Map<String, int> levels = const {},
  List<Character> others = const [],
}) {
  final w = vs(
    columns: 8,
    source: false,
    destination: false,
    extras: [f, ?enemy, ...others],
    terrain: tiles,
    elevations: levels,
    walls: [if (wall) EdgeWall.between(vc('B1'), vc('C1'))],
  );
  return indoor
      ? VisionSnapshot(
          dimensions: w.dimensions,
          terrain: w.terrain.setEnvironment(MapEnvironment.indoor),
          walls: w.walls,
          characters: w.characters,
        )
      : w;
}

void main() {
  test(
    'Base 2×2 entre niveles permite vuelo o gran tamaño y mantiene el anclaje',
    () {
      for (final f in [
        fig(footprint: Footprint.square2),
        fig(footprint: Footprint.square2, symbol: SpeedSymbol.flight),
        fig(footprint: Footprint.square2, size: FigureSize.giant),
        fig(footprint: Footprint.square2, size: FigureSize.colossal),
      ]) {
        final w = board(
          f,
          levels: {'B2': 2},
          enemy: fig(id: 2, cell: 'D1'),
        );
        final allowed =
            f.speedSymbol == SpeedSymbol.flight || f.size != FigureSize.normal;
        status(ve(w), allowed ? VisionStatus.clear : VisionStatus.notEvaluated);
        ms(
          me(w, 'A1 B1'),
          allowed ? MovementStatus.valid : MovementStatus.notEvaluated,
        );
      }
    },
  );
  test('Volar atraviesa figuras sin aterrizar en ellas y no concede separación automática', () {
    final f = fig(symbol: SpeedSymbol.flight);
    final w = board(f, enemy: fig(id: 2, cell: 'C1'));
    ms(me(w, 'A1 B1 C1 D1'), MovementStatus.valid);
    ms(me(w, 'A1 B1 C1'), MovementStatus.invalid);
    expect(
      SpeedActions.movement.breakMinimum(
        board(f, enemy: fig(id: 2, cell: 'B1')),
        f,
      ),
      4,
    );
  });
  test('Gigante puede disparar con un rival adyacente y resiste retroceso de figuras menores', () {
    final f = fig(size: FigureSize.giant);
    final t = fig(id: 2, cell: 'B1');
    final w = board(f, enemy: t);
    expect(SpeedActions.targets(w, f, AttackMode.ranged), hasLength(1));
    expect(SpeedActions.push(w, t, f), isNull);
  });

  const block = {'B1': TerrainType.blocking};
  final fly = fig(symbol: SpeedSymbol.flight),
      giant = fig(size: FigureSize.giant),
      big = fig(size: FigureSize.colossal),
      enemy = fig(id: 2, cell: 'D1');
  for (final f in [fly, giant, big]) {
    test(
      '${f.speedSymbol} ${f.size} atraviesa bloqueado y muro exterior, respeta interior y destino',
      () {
        for (final wall in [false, true]) {
          for (final indoor in [false, true]) {
            final w = board(
              f,
              wall: wall,
              indoor: indoor,
              tiles: wall ? {} : block,
              enemy: enemy,
            );
            ms(
              me(w, 'A1 B1 C1'),
              indoor ? MovementStatus.invalid : MovementStatus.valid,
            );
            if (!wall) ms(me(w, 'A1 B1'), MovementStatus.invalid);
            for (final reverse in [false, true]) {
              status(
                ve(
                  w,
                  origin: reverse ? 'D1' : 'A1',
                  target: reverse ? 'A1' : 'D1',
                ),
                indoor || !f.size.great
                    ? VisionStatus.blocked
                    : VisionStatus.clear,
              );
            }
          }
        }
        final w = board(f, levels: {'B1': 2}, enemy: enemy);
        ms(me(w, 'A1 B1 C1'), MovementStatus.valid);
        status(ve(w), f.size.great ? VisionStatus.clear : VisionStatus.blocked);
      },
    );
  }
  test('Gran tamaño, solo obstaculiza destino y solo bloquea figura de tamaño suficiente', () {
    status(
      ve(board(giant, enemy: enemy, tiles: {'B1': TerrainType.hindering})),
      VisionStatus.clear,
    );
    status(
      ve(board(giant, enemy: enemy, tiles: {'D1': TerrainType.hindering})),
      VisionStatus.hindered,
    );
    for (final s in FigureSize.values) {
      status(
        ve(
          board(
            giant,
            enemy: enemy,
            others: [vf(3, 'C1', size: s)],
          ),
        ),
        s.great ? VisionStatus.blocked : VisionStatus.clear,
      );
    }
  });
  test('Earthbound suprime las mejoras de vuelo', () {
    ms(
      me(
        board(
          fig(
            symbol: SpeedSymbol.flight,
            speed: SpeedPower.earthboundNeutralized,
          ),
          tiles: block,
        ),
        'A1 B1 C1',
      ),
      MovementStatus.invalid,
    );
  });
  test(
    'Delfín distingue objetivo y visión a cuatro y cinco en agua y tierra',
    () {
      final f = fig();
      for (final water in [false, true]) {
        for (final cell in ['E1', 'F1']) {
          final t = fig(id: 2, cell: cell, symbol: SpeedSymbol.dolphin);
          final w = board(
            f,
            enemy: t,
            tiles: {if (water) cell: TerrainType.water},
          );
          final check = const TargetAnalysisService().evaluateTarget(
            w,
            f,
            t,
            VisionContext(),
          );
          final limit = water && cell == 'F1';
          expect(
            check.status,
            limit ? TargetStatus.swimRestricted : TargetStatus.inRangeClear,
          );
          expect(check.vision.status, VisionStatus.clear);
          expect(check.vision.swimRestricted, limit);
          expect(SpeedActions.targets(w, f, AttackMode.ranged).isEmpty, limit);
        }
      }
    },
  );
  test('Vehículo requiere piloto y se separa automáticamente', () {
    for (final mode in VehicleMode.values) {
      final f = fig(symbol: SpeedSymbol.vehicle, pilot: mode);
      final w = board(f, enemy: fig(id: 2, cell: 'B1'));
      ms(
        me(w, 'A1 A2'),
        mode == VehicleMode.unpiloted
            ? MovementStatus.invalid
            : MovementStatus.valid,
      );
      expect(SpeedActions.movement.breakMinimum(w, f), isNull);
    }
  });
  test('Separación y alcance de gigante y colosal', () {
    for (final f in [giant, big]) {
      final w = board(f, enemy: fig(id: 2, cell: 'B1'));
      expect(SpeedActions.movement.breakMinimum(w, f), f == giant ? 3 : null);
      for (final cell in ['C1', 'D1', 'E1']) {
        final b = board(f, enemy: fig(id: 2, cell: cell));
        expect(
          SpeedActions.targets(b, f, AttackMode.close).isNotEmpty,
          cell == 'C1' || cell == 'D1' && f == big,
        );
      }
    }
  });
  test('Los 12 poderes de daño se guardan sin afectar movimiento, visión ni ataque', () {
    expect(DamagePower.values, hasLength(12));
    const codec = ScenarioCodec();
    for (final p in DamagePower.values) {
      final f = fig(power: p);
      final w = board(f, enemy: enemy);
      ms(me(w, 'A1 B1'), MovementStatus.valid);
      status(ve(w), VisionStatus.clear);
      expect(SpeedActions.targets(w, f, AttackMode.ranged), hasLength(1));
      final map = codec.toMap(sampleDocument());
      final raw = (map['characters'] as List).first as Map;
      raw['damagePower'] = p.name;
      raw['speedSymbol'] = 'vehicle';
      raw['vehicleMode'] = 'autopilot';
      raw['size'] = 'giant';
      final saved = codec
          .decode(codec.encode(codec.fromMap(map)))
          .session
          .characters
          .all
          .first;
      expect(saved.damagePower, p);
      expect(saved.vehicleMode, VehicleMode.autopilot);
      expect(saved.vehicle, isTrue);
      expect(saved.size, FigureSize.giant);
    }
  });
  testWidgets(
    'Editor guarda símbolos y daño por separado y permite cancelar PAC',
    (t) async {
      final c = await openEditor(t);
      await startFigure(t, c, 'A1');
      for (final k in [
        'open-symbols',
        'symbol-flight',
        'size-giant',
        'symbols-accept',
        'open-pac',
        'pac-damage',
        'pac-leadership',
        'picker-accept',
        'open-pac',
        'pac-damage',
        'pac-damage-none',
        'picker-cancel',
        'save-character',
      ]) {
        expect(keyed(k), findsOneWidget);
        await press(t, k);
      }
      final f = c.value.characters.all.single;
      expect(f.damagePower, DamagePower.leadership);
      expect(f.speedSymbol, SpeedSymbol.flight);
      expect(f.size, FigureSize.giant);
    },
  );
}
