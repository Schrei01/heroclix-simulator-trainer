part of 'movement_controls.dart';

class _PowerBar extends StatelessWidget {
  const _PowerBar(this.c);
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    final m = c.movement, action = m.context, world = m.snapshot(c.value);
    final f = MovementAnalysis.rules.figure(world, m.sourceId!, action)!;
    final p = f.speedPower;
    final minimum = MovementAnalysis.rules.breakMinimum(world, f);
    final controlled = action.controlTeam != null;
    final flow = _SpeedFlow(context, c);
    final en = flow.en;
    final failed = minimum != null && (action.breakRoll ?? 6) < minimum;
    final canAttack =
        SpeedActions.followUp(f, action) != null &&
        m.route.length == 1 &&
        (m.result?.status == MovementStatus.valid ||
            (controlled &&
                minimum != null &&
                action.breakRoll == null &&
                !action.specialEffects));
    if (p == null && minimum == null && !controlled) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (minimum != null)
            TextButton(
              key: const ValueKey('pac-break'),
              onPressed: failed
                  ? () => c.updateMovement((m) => m.clear())
                  : () async {
                      final roll = await flow.choose<int>(
                        en
                            ? 'Break away · $minimum+'
                            : 'Separación · $minimum+',
                        {for (int i = 1; i <= 6; i++) i: '$i'},
                      );
                      if (roll != null && context.mounted) {
                        c.updateMovement(
                          (m) => m.configure(action.adjust(roll: roll)),
                        );
                      }
                    },
              child: Text(
                failed
                    ? (en ? 'Failed · End' : 'Falló · Terminar')
                    : '${en ? "Break away" : "Separación"} $minimum+ · ${action.breakRoll ?? "1d6"}',
              ),
            ),
          if (controlled) Text('Mind Control · ${action.controlTeam} · ½'),
          if (!controlled && p != null)
            if (SpeedActions.moves.contains(p) && !action.afterAttack)
              TextButton(
                key: const ValueKey('pac-mode'),
                onPressed: failed
                    ? null
                    : () => c.updateMovement(
                        (m) => m.configure(
                          action.adjust(usePower: !action.usePower),
                        ),
                      ),
                child: Text(
                  action.usePower
                      ? '✓ ${p.details.$1} ⇄ MOVE'
                      : 'MOVE ⇄ ${p.details.$1}',
                ),
              )
            else if ({
              SpeedPower.flurry,
              SpeedPower.mindControl,
              SpeedPower.forceBlast,
            }.contains(p))
              FilledButton(
                key: const ValueKey('pac-action'),
                onPressed: failed || m.route.length > 1 || action.specialEffects
                    ? null
                    : () => flow.activate(f),
                child: Text(p.details.$1),
              )
            else
              Text(action.afterAttack ? 'Hypersonic · 2/2' : p.details.$1),
          if (canAttack)
            TextButton(
              key: const ValueKey('pac-zero'),
              onPressed: () =>
                  flow.follow(f, action, f.speed, beforeMove: controlled),
              child: Text(en ? 'Attack' : 'Atacar'),
            ),
          if (controlled || action.afterAttack)
            TextButton(
              onPressed: () => c.updateMovement((m) => m.clear()),
              child: Text(en ? 'End' : 'Terminar'),
            ),
        ],
      ),
    );
  }
}

class _SpeedFlow {
  _SpeedFlow(this.context, this.c)
    : en = Localizations.localeOf(context).languageCode == 'en';
  final BuildContext context;
  final EditorController c;
  final bool en;

  Future<T?> choose<T>(String title, Map<T, String> options) => showDialog<T>(
    context: context,
    builder: (d) => SimpleDialog(
      title: Text(title),
      children: [
        if (options.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(en ? 'No eligible targets' : 'Sin objetivos válidos'),
          ),
        for (final entry in options.entries)
          SimpleDialogOption(
            key: ValueKey('pac-option-${entry.key}'),
            onPressed: () => Navigator.pop(d, entry.key),
            child: Text(entry.value),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(d),
          child: Text(en ? 'Close' : 'Cerrar'),
        ),
      ],
    ),
  );

  Future<Character?> target(
    Character f,
    AttackMode mode,
    String title, {
    bool minimum = false,
  }) async {
    final candidates = SpeedActions.targets(
      c.movement.snapshot(c.value),
      f,
      mode,
      minimumFour: minimum,
    ).toList();
    final index = await choose<int>(title, {
      for (final (i, (t, kind)) in candidates.indexed)
        i:
            '${t.label} · ${t.name} · ${t.position.label}  ${switch (kind) {
              AttackMode.close => "CLOSE",
              AttackMode.ranged => "RANGE",
              _ => "↗",
            }}',
    });
    return index == null ? null : candidates[index].$1;
  }

  Future<void> knock(Character f, Character t) async {
    final hit = SpeedActions.push(c.movement.snapshot(c.value), f, t);
    if (hit == null) {
      await choose<bool>(
        en
            ? 'Resolve special bases on the table'
            : 'Resuelve las bases especiales en mesa',
        {true: 'OK'},
      );
      return;
    }
    final ok = await choose<bool>(
      '${t.label} · ${t.position.label} → ${hit.end.label}',
      {
        true: en
            ? 'Apply · ${hit.damage} knockback damage on dial'
            : 'Aplicar · ${hit.damage} de daño de retroceso en el dial',
      },
    );
    if (ok == true && context.mounted && t.position != hit.end) {
      final error = c.moveCharacter(t.id, hit.end);
      if (error != null && context.mounted) {
        await choose<bool>(error, {true: 'OK'});
      }
    }
  }

  Future<bool> attack(Character f, AttackMode mode, String title) async {
    final t = await target(f, mode, title);
    if (t == null || !context.mounted) return false;
    final answer = await choose<int>(
      '${t.label} · ${en ? "Resolve attack on the table" : "Resuelve el ataque en mesa"}',
      {
        1: en ? 'Attack resolved' : 'Ataque resuelto',
        3: en
            ? 'KO · Remove ${t.label} from map'
            : 'KO · Retirar a ${t.label} del mapa',
        if (f.speedPower == SpeedPower.forceBlast &&
            t.footprint == Footprint.single)
          2: en
              ? 'Hit with damage · Knock back'
              : 'Impacto con daño · Retroceso',
      },
    );
    if (answer == 3 && context.mounted) c.deleteCharacter(t.id);
    if (answer == 2 && context.mounted) await knock(f, t);
    return answer != null;
  }

  void resume(String id, MovementContext action) {
    c.beginMovement(id);
    c.updateMovement((m) => m.configure(action));
  }

  Future<void> follow(
    Character f,
    MovementContext action,
    int remaining, {
    bool beforeMove = false,
  }) async {
    final mode = SpeedActions.followUp(f, action)!;
    final title = action.controlTeam != null
        ? 'Mind Control'
        : f.speedPower!.details.$1;
    final done = await attack(f, mode, title);
    if (!context.mounted || !done) return;
    if (beforeMove) {
      resume(
        f.id,
        MovementContext(
          rulesVersion: c.rulesVersion,
          controlTeam: action.controlTeam,
          afterAttack: true,
        ),
      );
    } else if (action.controlTeam == null &&
        f.speedPower == SpeedPower.hypersonicSpeed &&
        remaining > 0) {
      resume(
        f.id,
        MovementContext(
          rulesVersion: c.rulesVersion,
          spent: f.speed - remaining,
          afterAttack: true,
        ),
      );
    } else {
      c.updateMovement((m) => m.clear());
    }
  }

  Future<void> activate(Character f) async {
    final power = f.speedPower!;
    if (power == SpeedPower.flurry) {
      if (await attack(f, AttackMode.close, 'Flurry · 1/2') &&
          context.mounted) {
        await attack(f, AttackMode.close, 'Flurry · 2/2');
      }
      return;
    }
    if (power == SpeedPower.forceBlast) {
      final choice = await choose<int>('Force Blast', {
        1: 'POWER · ↗ 3',
        2: 'CLOSE / RANGE · KNOCKBACK',
      });
      if (!context.mounted || choice == null) return;
      if (choice == 2) {
        await attack(f, AttackMode.either, 'KNOCKBACK');
        return;
      }
      final t = await target(f, AttackMode.push, 'Force Blast', minimum: true);
      if (t != null && context.mounted) await knock(f, t);
      return;
    }
    final t = await target(f, AttackMode.either, 'Mind Control', minimum: true);
    if (t == null || !context.mounted) return;
    final hit = await choose<bool>('${t.label} · Mind Control', {
      true: en
          ? 'Hit · control instead of damage'
          : 'Impacto · controlar en lugar de dañar',
      false: en ? 'Miss' : 'Fallo',
    });
    if (hit == true && context.mounted) {
      resume(
        t.id,
        MovementContext(rulesVersion: c.rulesVersion, controlTeam: f.teamId),
      );
    }
  }
}
