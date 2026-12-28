import 'dart:math' as math;

import '../../domain/board/cell_coordinate.dart';
import '../../domain/characters/character.dart';
import '../../domain/characters/vision_ability.dart';
import '../../domain/movement/movement_rules_service.dart';
import '../../domain/movement/speed_actions.dart';
import '../../domain/rules/line_of_sight.dart';
import '../../domain/rules/line_of_sight_service.dart';
import '../../domain/terrain/terrain.dart';
import 'board_session.dart';
import 'movement_analysis.dart';

/// PAC §27.2. Work on immutable board snapshots until the player confirms.
abstract final class Attacks {
  static const rules = MovementRulesService();
  static const closeActions = {AttackPower.quake};
  static const rangeActions = {
    AttackPower.pulseWave,
    AttackPower.energyExplosion,
  };
  static int blades(int printed, int roll) =>
      math.max(printed - 1, RangeError.checkValueInInterval(roll, 1, 6));
  static int precision(int damage, int reduction) =>
      damage == 0 ? 0 : math.max(1, damage - reduction);
  static int distance(CellCoordinate a, CellCoordinate b) =>
      math.max((a.column - b.column).abs(), (a.row - b.row).abs());
  static int from(Character f, CellCoordinate c) =>
      f.occupiedCells.map((a) => distance(a, c)).reduce(math.min);
  static bool near(VisionSnapshot w, Character f, Character t) =>
      f.id != t.id &&
      f.occupiedCells.any(
        (a) => t.occupiedCells.any((b) => rules.adjacent(w, a, b)),
      );
  static bool smokePenalty(VisionSnapshot w, Character f) =>
      w.terrain.markers.any(
        (m) =>
            m.owner != null &&
            m.owner != f.teamId &&
            f.occupiedCells.contains(m.cell),
      );
  static bool sees(
    VisionSnapshot w,
    Character f,
    CellCoordinate c,
    int range,
  ) => f.occupiedCells.any(
    (a) =>
        distance(a, c) <= range &&
        (a == c ||
            const LineOfSightService()
                    .evaluate(
                      w,
                      VisionEndpoint(a, figureId: f.id),
                      VisionEndpoint(c),
                      VisionContext(),
                    )
                    .canSee ==
                true),
  );
  static Iterable<CellCoordinate> squares(VisionSnapshot w) sync* {
    for (int y = 0; y < w.dimensions.rows; y++) {
      for (int x = 0; x < w.dimensions.columns; x++) {
        final c = CellCoordinate(column: x, row: y);
        if (w.terrain.at(c).type != TerrainType.blocking) yield c;
      }
    }
  }

  static bool smokeStep(
    VisionSnapshot w,
    Character f,
    List<CellCoordinate> prior,
    CellCoordinate c,
  ) =>
      prior.length < 6 &&
      w.dimensions.contains(c) &&
      w.terrain.at(c).type != TerrainType.blocking &&
      from(f, c) <= math.max(4, f.range) &&
      !prior.contains(c) &&
      (prior.isEmpty || prior.any((a) => rules.adjacent(w, a, c)));
  static bool smokeValid(
    VisionSnapshot w,
    Character f,
    List<CellCoordinate> cells,
  ) {
    for (var i = 0; i < cells.length; i++) {
      if (!smokeStep(w, f, cells.sublist(0, i), cells[i])) return false;
    }
    return cells.any((c) => sees(w, f, c, math.max(4, f.range)));
  }

  static BoardSession markers(BoardSession s, Iterable<PacMarker> next) =>
      s.replaceLayers(
        terrain: s.terrain.withMarkers(next.toSet()),
        walls: s.walls,
        characters: s.characters,
      );
  static BoardSession startTurn(BoardSession s, String team) {
    var next = markers(s, s.terrain.markers.where((m) => m.owner != team));
    final expired = s.terrain.barriers.keys.where(
      (a) => s.terrain.barriers[a] == team,
    );
    next = next.replaceLayers(
      terrain: next.terrain.withoutBarriers(expired),
      walls: next.walls,
      characters: next.characters,
    );
    for (final t in s.characters.all.where((v) => v.combat.moved)) {
      next = next.editCharacter(t.id, t.data.status(moved: false));
    }
    return next;
  }

  static BoardSession incapacitate(BoardSession s, Character t) =>
      t.combat.tokens >= 2
      ? s
      : s.editCharacter(t.id, t.data.status(tokens: t.combat.tokens + 1));
  static BoardSession quake(BoardSession s, Character f) {
    final d = s.dimensions;
    bool inside(CellCoordinate c) => from(f, c) <= 1;
    final walls = s.walls.edges.values
        .where((e) => inside(e.firstCell) || inside(e.secondCell))
        .toList();
    final destroy = {
      ...s.terrain.cells.keys,
      ...s.terrain.barriers.keys,
    }.where(inside);
    final loose = s.terrain.markers
        .where((m) => m.owner == null && inside(m.cell))
        .toSet();
    var terrain = s.terrain
        .withMarkers(s.terrain.markers.difference(loose))
        .destroyBlocking(destroy, d);
    terrain = terrain.withDebris(
      {
        ...loose.map((m) => m.cell),
        for (final e in walls) ...[e.firstCell, e.secondCell],
      }.where((c) => terrain.at(c).type != TerrainType.blocking),
      d,
    );
    return s.replaceLayers(
      terrain: terrain,
      walls: s.walls.edit(walls, d, erase: true),
      characters: s.characters,
    );
  }

  static List<Character> area(
    VisionSnapshot w,
    Character f,
    AttackPower power, {
    Character? primary,
  }) {
    if (power == AttackPower.energyExplosion) {
      if (primary == null ||
          !SpeedActions.targets(
            w,
            f,
            AttackMode.ranged,
          ).any((r) => r.$1.id == primary.id)) {
        return [];
      }
      return [
        for (final t in w.characters)
          if (t.id != f.id &&
              (t.id == primary.id || near(w, primary, t)) &&
              !(w.protectedBySwim(f, t) &&
                  t.occupiedCells.every((a) => from(f, a) > 4)))
            t,
      ];
    }
    if (power == AttackPower.pulseWave) {
      final source = f.forAction(
        range: 4,
        targeting: {
          ...f.abilities,
          VisionAbility.characters,
          VisionAbility.adjacent,
        },
      );
      final pulse = VisionSnapshot(
        dimensions: w.dimensions,
        terrain: w.terrain,
        walls: w.walls,
        characters: [
          for (final t in w.characters)
            if (t.id == f.id)
              source
            else if (t.occupiedCells.any((a) => from(f, a) <= 4))
              t.revised(
                CharacterDraft(
                  name: t.name,
                  teamId: t.teamId,
                  position: t.position,
                  footprint: t.footprint,
                  size: t.size,
                ),
              )
            else
              t,
        ],
      );
      final all = [
        for (final t in w.characters)
          if (t.id != f.id &&
              t.occupiedCells.any((a) => sees(pulse, source, a, 4)))
            t,
      ];
      return all.any((t) => t.teamId != f.teamId) ? all : [];
    }
    if (power == AttackPower.poison && f.combat.moved) return [];
    if (power != AttackPower.poison && power != AttackPower.quake) return [];
    return [
      for (final t in w.characters)
        if (t.teamId != f.teamId && near(w, f, t)) t,
    ];
  }

  static bool tkDestination(
    VisionSnapshot w,
    Character f,
    CellCoordinate origin,
    CellCoordinate dest, {
    Character? ally,
  }) {
    if (!w.dimensions.contains(dest) ||
        origin == dest ||
        distance(origin, dest) > 4 ||
        w.terrain.at(dest).type == TerrainType.blocking) {
      return false;
    }
    if (ally != null &&
        (ally.footprint != Footprint.single ||
            ally.teamId != f.teamId ||
            ally.position != origin ||
            w.characters.any((t) => t.occupiedCells.contains(dest)))) {
      return false;
    }
    final limit = math.max(4, f.range);
    if (!sees(w, f, origin, limit) || !sees(w, f, dest, limit)) return false;
    if (ally != null) return sees(w, ally, dest, 4);
    if (!w.terrain.markers.contains((cell: origin, owner: null))) return false;
    final proxy = Character(
      id: 'marker',
      label: 'M',
      data: CharacterDraft(name: 'Marker', teamId: f.teamId, position: origin),
    );
    return sees(
      VisionSnapshot(
        dimensions: w.dimensions,
        terrain: w.terrain,
        walls: w.walls,
        characters: [
          for (final t in w.characters)
            if (!t.occupiedCells.contains(origin)) t,
          proxy,
        ],
      ),
      proxy,
      dest,
      4,
    );
  }

  static BoardSession knock(BoardSession s, Character f, Character t) {
    final result = SpeedActions.push(MovementAnalysis().snapshot(s), f, t);
    return result == null || result.end == t.position
        ? s
        : s.moveCharacter(t.id, result.end);
  }
}
