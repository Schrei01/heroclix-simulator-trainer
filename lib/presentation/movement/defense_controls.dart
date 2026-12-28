part of 'movement_controls.dart';

extension _DefenseFlow on _SpeedFlow {
  Future<int?> roll(String title, {bool optional = true}) =>
      choose<int>(title, {
        if (optional) 0: tr('Omitir tirada', 'Skip roll'),
        for (int i = 1; i <= 6; i++) i: '$i',
      });

  Future<void> startTurn(Character f) async {
    var next = Attacks.startTurn(c.value, f.teamId);
    for (final t in next.characters.all.where(
      (a) =>
          a.teamId == f.teamId &&
          (a.size.great || a.defensePower == DefensePower.willpower) &&
          a.combat.tokens > 0,
    )) {
      final die = await roll(
        'Willpower · ${t.label} · ${t.size.great ? 3 : 5}+',
      );
      if (!context.mounted || die == null) return;
      if (die != 0) next = Defenses.willpower(next, t.id, die);
    }
    apply(next);
  }

  Future<void> defenseMenu(Character f) async {
    final p = f.defensePower;
    final option = await choose<String>(
      p?.details.$1 ?? tr('Defensa', 'Defense'),
      {
        if (p == DefensePower.barrier) 'barrier': 'POWER · Barrier',
        if (p == DefensePower.regeneration) 'regen': 'POWER · Regeneration',
        'turn': tr('Inicio de turno · ${f.teamId}', 'Start turn · ${f.teamId}'),
        'tokens': tr(
          'Fichas de acción · ${f.combat.tokens}',
          'Action tokens · ${f.combat.tokens}',
        ),
        if (p != null) 'info': en ? p.details.$4 : p.details.$3,
      },
    );
    if (option == null || !context.mounted) return;
    switch (option) {
      case 'turn':
        await startTurn(f);
      case 'tokens':
        await tokens(f);
      case 'regen':
        final die = await roll('Regeneration · 1d6', optional: false);
        if (die != null && context.mounted) {
          await notice(
            '${tr("Clics de curación", "Healing clicks")} · ${Defenses.healing(die)}',
          );
        }
      case 'barrier':
        final w = world;
        final cells = await grid(
          'Barrier',
          (prior, a) => Defenses.step(w, f, prior, a),
          limit: 4,
          valid: (v) => Defenses.valid(w, f, v),
        );
        if (cells != null && context.mounted) {
          apply(Defenses.barrier(c.value, f, cells));
        }
    }
  }

  String defenseLabel(
    VisionSnapshot w,
    Character f,
    Character t,
    AttackMode mode, {
    bool pulse = false,
  }) {
    if (mode == AttackMode.push) return '';
    final base = t.stats.printed;
    if (pulse) return base == null ? '' : 'DEF $base';
    final allies = Defenses.defenders(w, t).toList();
    final tiny = t.size.rank == 0 && mode == AttackMode.ranged;
    if (!tiny && t.defensePower == null && base == null && allies.isEmpty) {
      return '';
    }
    final bonus =
        (tiny ? 1 : 0) +
        Defenses.modifier(
          t.defensePower,
          mode,
          hindered: mode == AttackMode.ranged && Defenses.hindered(w, f, t),
        );
    final values = [
      if (base != null) 'DEF ${base + bonus}',
      if (bonus != 0) base == null ? 'DEF +$bonus' : '($base + $bonus)',
      for (final a in allies)
        'Defend ${a.label} · ${a.stats.printed == null ? tr("impresa", "printed") : a.stats.printed! + bonus}',
      if (t.defensePower != null) t.defensePower!.details.$1,
    ];
    return values.join(' · ');
  }

  Future<Character?> wouldHit(
    VisionSnapshot w,
    Character f,
    Character t,
    Set<String> hits, {
    bool damaging = true,
  }) async {
    if (t.defensePower == DefensePower.superSenses) {
      final precision =
          f.attackPower == AttackPower.precisionStrike && f.teamId != t.teamId;
      final die = await roll(
        'Super Senses · ${t.label} · ${precision ? "6" : "5+"}',
      );
      if (die == null || !context.mounted) return t;
      if (die != 0 && Defenses.evades(die, precision: precision)) {
        await notice('${t.label} · ${tr("Evasión", "Evaded")}');
        return null;
      }
    }
    if (damaging &&
        t.defensePower == DefensePower.mastermind &&
        f.teamId != t.teamId) {
      final options = Defenses.redirects(w, f, t, hits).toList();
      if (options.isEmpty) return t;
      final id = await choose<String>('Mastermind · ${t.label}', {
        t.id: tr('Mantener impacto en ${t.label}', 'Keep hit on ${t.label}'),
        for (final a in options) a.id: label(a),
      });
      if (id == null || !context.mounted) return t;
      if (id != t.id) return options.firstWhere((a) => a.id == id);
    }
    return t;
  }

  Future<int> taken(
    Character f,
    Character t,
    AttackMode mode,
    int dealt, {
    bool attack = true,
    bool pulse = false,
  }) async {
    final penetrating =
        attack &&
        mode == AttackMode.ranged &&
        f.attackPower == AttackPower.psychicBlast;
    int? die;
    if (!pulse &&
        !penetrating &&
        attack &&
        dealt > 0 &&
        t.defensePower == DefensePower.impervious) {
      final n = await roll('Impervious · ${t.label} · 5+');
      if (n != null && n != 0) die = n;
    }
    return Defenses.damage(
      t.defensePower,
      dealt,
      attack: attack,
      penetrating: penetrating,
      precision: f.attackPower == AttackPower.precisionStrike,
      suppressed: pulse,
      roll: die,
    );
  }
}
