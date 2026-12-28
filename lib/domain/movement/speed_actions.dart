import 'dart:math' as math;

import '../board/cell_coordinate.dart';
import '../characters/character.dart';
import '../characters/vision_ability.dart';
import '../rules/line_of_sight.dart';
import '../rules/target_analysis_service.dart';
import '../terrain/edge_wall.dart';
import '../terrain/terrain.dart';
import 'movement.dart';
import 'movement_rules_service.dart';

enum AttackMode { close, ranged, either, push }

typedef PushResult = ({CellCoordinate end, int damage});

/// §27.1. Temporary action values never replace the printed character.
abstract final class SpeedActions {
  static const movement = MovementRulesService();
  static const moves = {
    SpeedPower.charge,
    SpeedPower.runningShot,
    SpeedPower.phasingTeleport,
    SpeedPower.hypersonicSpeed,
    SpeedPower.sidestep,
  };
  static AttackMode? followUp(Character f, MovementContext context) {
    if (context.afterAttack) return null;
    if (context.controlTeam != null) return AttackMode.either;
    if (!context.usePower) return null;
    return switch (f.speedPower) {
      SpeedPower.charge => AttackMode.close,
      SpeedPower.runningShot => AttackMode.ranged,
      SpeedPower.hypersonicSpeed => AttackMode.either,
      _ => null,
    };
  }

  static Iterable<(Character, AttackMode)> targets(
    VisionSnapshot w,
    Character source,
    AttackMode mode, {
    bool minimumFour = false,
    bool mindControl = false,
  }) sync* {
    if (source.needsPilot) return;
    final f = minimumFour
        ? source.forAction(range: math.max(4, source.range))
        : source;
    final adjacent = movement.neighbors(w, f);
    final canShoot =
        adjacent.isEmpty ||
        (f.speedPower != SpeedPower.earthboundNeutralized &&
            (f.size.great || f.abilities.contains(VisionAbility.adjacent)));
    for (final t in w.characters) {
      if (t.teamId == f.teamId || t.id == f.id) continue;
      if (mindControl && t.vehicle) continue;
      if (mode == AttackMode.push &&
          (t.footprint != Footprint.single || t.size.rank > f.size.rank)) {
        continue;
      }
      if (mode != AttackMode.push &&
          mode != AttackMode.ranged &&
          (adjacent.contains(t.id) || _inReach(w, f, t))) {
        yield (t, AttackMode.close);
      }
      if (mode == AttackMode.close || (!canShoot && mode != AttackMode.push)) {
        continue;
      }
      final check = const TargetAnalysisService().evaluateTarget(
        w,
        f,
        t,
        VisionContext(),
      );
      if (check.range == RangeStatus.within &&
          check.vision.canSee == true &&
          (mode == AttackMode.push || !check.swimRestricted)) {
        yield (t, mode == AttackMode.push ? mode : AttackMode.ranged);
      }
    }
  }

  static bool _inReach(VisionSnapshot w, Character f, Character t) {
    if (!f.size.great) return false;
    final reach = f.forAction(
      range: f.size.rank,
      targeting: {...f.abilities, VisionAbility.hindering},
    );
    final result = const TargetAnalysisService().evaluateTarget(
      w,
      reach,
      t,
      VisionContext(),
    );
    return result.range == RangeStatus.within && result.vision.canSee == true;
  }

  /// §12.6d–g. Non-aligned vectors follow the diagonal of the same quadrant.
  static PushResult? push(VisionSnapshot w, Character source, Character t) {
    if (t.footprint != Footprint.single ||
        source.footprint != Footprint.single ||
        t.size.rank > source.size.rank ||
        source.id == t.id) {
      return null;
    }
    var cell = t.position;
    final dx = (cell.column - source.position.column).sign,
        dy = (cell.row - source.position.row).sign;
    bool wall(CellCoordinate a, CellCoordinate b) =>
        w.walls.edges.containsKey(EdgeWall.between(a, b).id);
    for (var i = 0; i < 3; i++) {
      final x = cell.column + dx, y = cell.row + dy;
      if (x < 0 ||
          y < 0 ||
          x >= w.dimensions.columns ||
          y >= w.dimensions.rows) {
        return (end: cell, damage: 1);
      }
      final next = CellCoordinate(column: x, row: y);
      if (w.characters.any((o) => o.occupiedCells.contains(next))) {
        return (end: cell, damage: 0);
      }
      final delta = w.terrain.at(next).level - w.terrain.at(cell).level;
      final blocked = dx == 0 || dy == 0
          ? wall(cell, next)
          : [
              CellCoordinate(column: x, row: cell.row),
              CellCoordinate(column: cell.column, row: y),
            ].every((s) => wall(cell, s) || wall(s, next));
      if (delta > 0 ||
          blocked ||
          w.terrain.at(next).type == TerrainType.blocking) {
        return (end: cell, damage: 1);
      }
      cell = next;
      if (delta < 0) return (end: cell, damage: 1);
    }
    return (end: cell, damage: 0);
  }
}
