import 'dart:math' as math;

import '../../domain/board/cell_coordinate.dart';
import '../../domain/characters/character.dart';
import '../../domain/movement/speed_actions.dart';
import '../../domain/rules/line_of_sight.dart';
import '../../domain/rules/target_analysis_service.dart';
import 'attack_actions.dart';
import 'board_session.dart';
import 'movement_analysis.dart';

/// PAC §27.3 and damage sequence §12.5. Rolls come from the table.
abstract final class Defenses {
  static int die(int roll) => RangeError.checkValueInInterval(roll, 1, 6);
  static int healing(int roll) => (die(roll) + 1) ~/ 2;
  static bool evades(int roll, {bool precision = false}) =>
      die(roll) - (precision ? 1 : 0) >= 5;
  static bool reduces(DefensePower? p) => const {
    DefensePower.toughness,
    DefensePower.invincible,
    DefensePower.impervious,
    DefensePower.invulnerability,
  }.contains(p);
  static int damage(
    DefensePower? p,
    int dealt, {
    bool attack = true,
    bool penetrating = false,
    bool precision = false,
    bool suppressed = false,
    int? roll,
  }) {
    if (dealt < 0) {
      throw ArgumentError.value(dealt);
    }
    if (dealt == 0 ||
        suppressed ||
        (penetrating && p != DefensePower.invincible)) {
      return dealt;
    }
    final reduction = switch (p) {
      DefensePower.toughness => 1,
      DefensePower.invincible || DefensePower.invulnerability => 2,
      DefensePower.impervious =>
        attack && roll != null && die(roll) >= 5 ? dealt : 2,
      _ => 0,
    };
    return math.max(precision && attack ? 1 : 0, dealt - reduction);
  }

  static int modifier(
    DefensePower? p,
    AttackMode mode, {
    bool hindered = false,
  }) {
    if (mode == AttackMode.close) {
      return p == DefensePower.combatReflexes ? 2 : 0;
    }
    if (mode == AttackMode.ranged) {
      return (p == DefensePower.energyShieldDeflection ? 2 : 0) +
          (hindered ? 1 : 0);
    }
    return 0;
  }

  static bool hindered(VisionSnapshot w, Character f, Character t) =>
      const TargetAnalysisService()
          .evaluateTarget(w, f, t, VisionContext())
          .vision
          .status ==
      VisionStatus.hindered;
  static Iterable<Character> defenders(VisionSnapshot w, Character t) =>
      w.characters.where(
        (a) =>
            a.teamId == t.teamId &&
            a.defensePower == DefensePower.defend &&
            Attacks.near(w, t, a),
      );
  static Set<String> keywords(Character t) => t.stats.keywords
      .toLowerCase()
      .split(RegExp('[,;]'))
      .map((k) => k.trim())
      .where((k) => k.isNotEmpty)
      .toSet();
  static Iterable<Character> redirects(
    VisionSnapshot w,
    Character f,
    Character t,
    Set<String> hits,
  ) sync* {
    if (t.defensePower != DefensePower.mastermind || f.teamId == t.teamId) {
      return;
    }
    final keys = keywords(t);
    for (final a in w.characters) {
      if (a.vehicle ||
          a.teamId != t.teamId ||
          hits.contains(a.id) ||
          !Attacks.near(w, t, a)) {
        continue;
      }
      if ((a.stats.points != null &&
              t.stats.points != null &&
              a.stats.points! < t.stats.points!) ||
          keys.intersection(keywords(a)).isNotEmpty) {
        yield a;
      }
    }
  }

  static BoardSession willpower(BoardSession s, String id, int roll) {
    final t = s.characters.byId(id);
    if (t == null ||
        die(roll) < (t.size.great ? 3 : 5) ||
        (!t.size.great && t.defensePower != DefensePower.willpower) ||
        t.combat.tokens == 0) {
      return s;
    }
    return s.editCharacter(id, t.data.status(tokens: t.combat.tokens - 1));
  }

  static bool step(
    VisionSnapshot w,
    Character f,
    List<CellCoordinate> prior,
    CellCoordinate c,
  ) =>
      prior.length < 4 &&
      !w.characters.any((t) => t.occupiedCells.contains(c)) &&
      Attacks.smokeStep(w, f, prior, c);
  static bool valid(VisionSnapshot w, Character f, List<CellCoordinate> cells) {
    if (f.defensePower != DefensePower.barrier ||
        cells.isEmpty ||
        cells.length > 4) {
      return false;
    }
    var visible = false;
    final barriers = {...w.terrain.barriers};
    for (final (i, a) in cells.indexed) {
      if (!step(w, f, cells.sublist(0, i), a)) return false;
      final current = VisionSnapshot(
        dimensions: w.dimensions,
        characters: w.characters,
        walls: w.walls,
        terrain: w.terrain.withBarriers(barriers),
      );
      visible = visible || Attacks.sees(current, f, a, math.max(4, f.range));
      barriers[a] = f.teamId;
    }
    return visible;
  }

  static BoardSession barrier(
    BoardSession s,
    Character f,
    List<CellCoordinate> cells,
  ) {
    if (!valid(MovementAnalysis().snapshot(s), f, cells)) {
      throw ArgumentError('Barrier');
    }
    return s.replaceLayers(
      terrain: s.terrain.withBarriers({
        ...s.terrain.barriers,
        for (final a in cells) a: f.teamId,
      }),
      walls: s.walls,
      characters: s.characters,
    );
  }
}
