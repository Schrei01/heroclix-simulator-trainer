part of 'movement_controls.dart';

extension _AttackFlow on _SpeedFlow {
  VisionSnapshot get world => c.movement.snapshot(c.value);
  String tr(String es, String english) => en ? english : es;
  String label(Character t) => '${t.label} · ${t.name} · ${t.position.label}';
  void apply(BoardSession next) {
    final error = c.attempt((_) => next);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> notice(String message) => choose<bool>(message, {true: 'OK'});
  Future<void> tokens(Character t) async {
    final number = await choose<int>(tr('Fichas de acción', 'Action tokens'), {
      for (int i = 0; i <= 2; i++) i: '◉ $i',
    });
    if (number != null && context.mounted) {
      apply(c.value.editCharacter(t.id, t.data.status(tokens: number)));
    }
  }

  Future<void> attackMenu(Character f) async {
    final p = f.attackPower!;
    final choice = await choose<String>(p.details.$1, {
      if (Attacks.rangeActions.contains(p) ||
          Attacks.closeActions.contains(p) ||
          p == AttackPower.poison)
        'area': (en ? p.details.$4 : p.details.$3),
      if (p == AttackPower.smokeCloud) 'smoke': 'POWER · Smoke Cloud',
      if (p == AttackPower.telekinesis) 'tk': 'POWER · Telekinesis',
      if (p == AttackPower.superStrength || p == AttackPower.telekinesis)
        'marker': tr('Preparar marcador de terreno', 'Set up terrain marker'),
      if (p == AttackPower.superStrength)
        'hold': f.combat.holding
            ? tr('Soltar marcador', 'Put down marker')
            : tr('Recoger marcador', 'Pick up marker'),
      if (f.combat.holding || p == AttackPower.telekinesis)
        'throw': tr('Lanzar marcador · RANGE', 'Throw marker · RANGE'),
      'close': 'CLOSE · ${tr("Ataque", "Attack")}',
      'range': 'RANGE · ${tr("Ataque", "Attack")}',
      if (p == AttackPower.smokeCloud || p == AttackPower.poison)
        'turn': tr('Inicio de turno · ${f.teamId}', 'Start turn · ${f.teamId}'),
    });
    if (!context.mounted || choice == null) return;
    switch (choice) {
      case 'area':
        await area(f);
      case 'smoke':
        await smoke(f);
      case 'turn':
        await startTurn(f);
      case 'tk':
        await telekinesis(f);
      case 'marker':
      case 'hold':
      case 'throw':
        await marker(f, choice);
      default:
        await attack(
          f,
          choice == 'close' ? AttackMode.close : AttackMode.ranged,
          p.details.$1,
        );
    }
  }

  Future<bool> resolveAttack(Character f, Character t, AttackMode mode) async {
    final p = f.attackPower, close = mode == AttackMode.close;
    final kb =
        f.speedPower == SpeedPower.forceBlast ||
        close && p == AttackPower.superStrength;
    final blade = close && p == AttackPower.bladesClawsFangs;
    final title = [
      label(t),
      defenseLabel(world, f, t, mode),
      if (Attacks.smokePenalty(world, f))
        tr('Humo · ataque −1', 'Smoke · attack −1'),
      if (p == AttackPower.precisionStrike)
        tr(
          'Super Senses −1 · reducción mínima a 1',
          'Super Senses −1 · damage floor 1',
        ),
      if (p == AttackPower.psychicBlast && !close)
        tr('Daño penetrante', 'Penetrating damage'),
    ].join('\n');
    final result = await choose<String>(title, {
      'miss': tr('Fallo', 'Miss'),
      if (p == AttackPower.incapacitate && t.combat.tokens < 2)
        'token': tr(
          'Impacto · dar ficha en lugar de daño',
          'Hit · give token instead of damage',
        ),
      if (blade) 'blade': 'Blades/Claws/Fangs · 1d6',
      if (p == AttackPower.precisionStrike &&
          !Defenses.reduces(t.defensePower) &&
          t.defensePower != DefensePower.mastermind)
        'precision': tr('Calcular daño reducido', 'Calculate reduced damage'),
      'hit': tr('Impacto con daño', 'Hit with damage'),
      'zero': tr('Impacto sin daño', 'Hit without damage'),
      if (!Defenses.reduces(t.defensePower) &&
          t.defensePower != DefensePower.mastermind)
        'ko': tr('KO · Retirar del mapa', 'KO · Remove from map'),
    });
    if (result == null || !context.mounted) return false;
    if (result == 'miss' || result == 'zero') return true;
    final actual = await wouldHit(world, f, t, {
      t.id,
    }, damaging: result != 'token');
    if (actual == null || !context.mounted) return true;
    final redirected = t.id != actual.id;
    t = actual;
    if (result == 'token') {
      apply(Attacks.incapacitate(c.value, t));
      return true;
    }
    int? dealt;
    if (result == 'blade' || result == 'precision') {
      final first = await number(
        result == 'blade'
            ? tr('Daño impreso', 'Printed damage')
            : tr('Daño inicial', 'Initial damage'),
      );
      if (first == null || !context.mounted) return false;
      final second = result == 'blade'
          ? await choose<int>('1d6', {for (var i = 1; i <= 6; i++) i: '$i'})
          : await number(tr('Reducción', 'Reduction'));
      if (second == null || !context.mounted) return false;
      dealt = result == 'blade'
          ? Attacks.blades(first, second)
          : Attacks.precision(first, second);
    } else if (Defenses.reduces(t.defensePower) || redirected) {
      dealt = await number(
        '${t.label} · ${tr('Daño antes de reducir', 'Damage before reduction')}',
      );
      if (dealt == null || !context.mounted) return false;
    }
    if (dealt != null) {
      final damage = await taken(f, t, mode, dealt);
      if (!context.mounted) return false;
      final ko = await choose<bool>(
        '${t.label} · ${tr("Daño", "Damage")} $dealt → $damage',
        {
          false: 'OK',
          if (damage > 0)
            true: tr('KO · Retirar del mapa', 'KO · Remove from map'),
        },
      );
      if (!context.mounted || damage == 0 || ko == null) return true;
      if (ko) c.deleteCharacter(t.id);
    }
    if (result == 'ko') c.deleteCharacter(t.id);
    if (close && p == AttackPower.stealEnergy && context.mounted) {
      await notice(
        tr('Steal Energy · Cura 1 clic', 'Steal Energy · Heal 1 click'),
      );
    }
    if (kb &&
        result != 'ko' &&
        c.value.characters.byId(t.id) != null &&
        context.mounted &&
        t.footprint == Footprint.single) {
      if (await choose<bool>('KNOCKBACK', {
                true: tr('Retroceso', 'Knock back'),
                false: tr('Sin retroceso', 'Skip'),
              }) ==
              true &&
          context.mounted) {
        await knock(f, t);
      }
    }
    return true;
  }

  Future<int?> number(String title) =>
      choose<int>(title, {for (var i = 0; i <= 99; i++) i: '$i'});

  Future<void> area(Character f) async {
    final p = f.attackPower!;
    if (p == AttackPower.poison && f.combat.moved) {
      await notice(
        tr(
          'La figura ya se movió o fue colocada este turno.',
          'Already moved or placed this turn.',
        ),
      );
      return;
    }
    Character? primary;
    if (p == AttackPower.energyExplosion) {
      primary = await target(f, AttackMode.ranged, p.details.$1);
      if (primary == null || !context.mounted) return;
    }
    final quake = p == AttackPower.quake;
    var next = quake ? Attacks.quake(c.value, f) : c.value;
    final w = c.movement.snapshot(next);
    final targets = Attacks.area(w, f, p, primary: primary);
    if (targets.isEmpty && !quake) {
      await notice(tr('Sin objetivos válidos', 'No eligible targets'));
      return;
    }
    final poison = p == AttackPower.poison;
    final pulse = p == AttackPower.pulseWave;
    final mode = quake ? AttackMode.close : AttackMode.ranged;
    final damage = poison || p == AttackPower.pulseWave ? 1 : 2;
    final hit = <Character>{if (poison) ...targets};
    final damaged = <Character>{};
    var push = false;
    final accept = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, refresh) => AlertDialog(
          scrollable: true,
          title: Text(p.details.$1),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (quake)
                Text(
                  tr(
                    'Primero se destruirán los muros, marcadores aptos y bloqueados a 1 casilla.',
                    'Walls, eligible markers and blocking within 1 square will be destroyed first.',
                  ),
                ),
              if (p == AttackPower.pulseWave)
                Text(
                  tr(
                    'Defensa impresa. Poderes y habilidades anulados en el área.',
                    'Printed defense. Powers and abilities suppressed in the area.',
                  ),
                ),
              if (!poison && Attacks.smokePenalty(w, f))
                Text(tr('Humo · ataque −1', 'Smoke · attack −1')),
              if (!poison && targets.isNotEmpty)
                Text(
                  tr(
                    'Marca los impactos de la tirada.',
                    'Select characters hit by the roll.',
                  ),
                ),
              for (final t in targets)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    poison
                        ? label(t)
                        : '${label(t)} ${defenseLabel(w, f, t, mode, pulse: pulse)}',
                  ),
                  subtitle: Text(
                    '${t.teamId == f.teamId ? tr("Aliado", "Ally") : tr("Rival", "Enemy")} · ${tr("Daño", "Damage")} $damage',
                  ),
                  value: hit.contains(t),
                  onChanged: poison
                      ? null
                      : (v) => refresh(() {
                          if (v == true) {
                            hit.add(t);
                            damaged.add(t);
                          } else {
                            hit.remove(t);
                            damaged.remove(t);
                          }
                        }),
                ),
              if ((quake || f.speedPower == SpeedPower.forceBlast && !poison) &&
                  hit.isNotEmpty) ...[
                SwitchListTile(
                  title: const Text('KNOCKBACK'),
                  value: push,
                  onChanged: (v) => refresh(() => push = v),
                ),
                if (push)
                  for (final t in hit.where(
                    (t) => t.footprint == Footprint.single,
                  ))
                    CheckboxListTile(
                      title: Text(
                        '${t.label} · ${tr("Recibió daño", "Took damage")}',
                      ),
                      value: damaged.contains(t),
                      onChanged: (v) => refresh(() {
                        if (v == true) {
                          damaged.add(t);
                        } else {
                          damaged.remove(t);
                        }
                      }),
                    ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(tr('Cancelar', 'Cancel')),
            ),
            FilledButton(
              key: const ValueKey('attack-apply'),
              onPressed: () => Navigator.pop(d, true),
              child: Text(tr('Aplicar', 'Apply')),
            ),
          ],
        ),
      ),
    );
    if (accept != true || !context.mounted) return;
    final lines = <String>[];
    final hits = hit.map((a) => a.id).toSet();
    final affected = <Character>{};
    for (final original in hit) {
      final recipient = poison || pulse
          ? original
          : await wouldHit(w, f, original, hits);
      if (!context.mounted) return;
      if (recipient?.id != original.id) hits.remove(original.id);
      if (recipient == null) {
        continue;
      }
      hits.add(recipient.id);
      final net = await taken(
        f,
        recipient,
        mode,
        damage,
        attack: !poison,
        pulse: pulse,
      );
      if (!context.mounted) return;
      lines.add('${recipient.label} · ${tr("Daño", "Damage")} $damage → $net');
      if (net > 0 && damaged.contains(original)) affected.add(recipient);
    }
    if (push) {
      final ordered = affected.toList()
        ..sort(
          (a, b) => Attacks.from(
            f,
            b.position,
          ).compareTo(Attacks.from(f, a.position)),
        );
      for (final t in ordered) {
        final result = SpeedActions.push(c.movement.snapshot(next), f, t);
        if (result == null) continue;
        next = Attacks.knock(next, f, t);
        lines.add(
          '${t.label} → ${result.end.label} · +${Defenses.damage(t.defensePower, result.damage, attack: false, suppressed: pulse)}',
        );
      }
    }
    if (next != c.value) apply(next);
    if (lines.isNotEmpty && context.mounted) await notice(lines.join('\n'));
  }

  Future<List<CellCoordinate>?> grid(
    String title,
    bool Function(List<CellCoordinate>, CellCoordinate) legal, {
    bool Function(List<CellCoordinate>)? valid,
    int limit = 6,
  }) async {
    final w = world;
    final cells = <CellCoordinate>[];
    final allowed = Attacks.squares(w).where((a) => legal([], a)).toSet();
    if (allowed.isEmpty) {
      await notice(tr('Sin casillas válidas', 'No legal squares'));
      return null;
    }
    final left = allowed.map((a) => a.column).reduce(math.min),
        right = allowed.map((a) => a.column).reduce(math.max);
    final top = allowed.map((a) => a.row).reduce(math.min),
        bottom = allowed.map((a) => a.row).reduce(math.max);
    return showDialog<List<CellCoordinate>>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, refresh) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (valid != null)
                Text(
                  '${cells.length}/$limit · ${cells.map((a) => a.label).join(" → ")}',
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  children: [
                    for (var y = top; y <= bottom; y++)
                      Row(
                        children: [
                          for (var x = left; x <= right; x++)
                            Builder(
                              builder: (d) {
                                final cell = CellCoordinate(column: x, row: y);
                                final selected = cells.contains(cell);
                                final occupant = c.value.characters.at(cell);
                                final enabled =
                                    selected ||
                                    allowed.contains(cell) &&
                                        (valid == null || legal(cells, cell));
                                return SizedBox(
                                  width: 54,
                                  height: 58,
                                  child: TextButton(
                                    key: ValueKey('attack-cell-${cell.label}'),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      backgroundColor: selected
                                          ? Colors.teal.shade700
                                          : null,
                                    ),
                                    onPressed: !enabled
                                        ? null
                                        : () {
                                            if (valid == null) {
                                              Navigator.pop(d, [cell]);
                                              return;
                                            }
                                            refresh(() {
                                              if (selected) {
                                                cells.removeRange(
                                                  cells.indexOf(cell),
                                                  cells.length,
                                                );
                                              } else {
                                                cells.add(cell);
                                              }
                                            });
                                          },
                                    child: FittedBox(
                                      child: Text(
                                        [
                                          cell.label,
                                          if (occupant != null) occupant.label,
                                        ].join('\n'),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              if (valid != null && cells.isNotEmpty && !valid(cells))
                Text(
                  tr(
                    'Incluye al menos una casilla con visión.',
                    'Include at least one visible square.',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(tr('Cancelar', 'Cancel')),
            ),
            if (valid != null)
              FilledButton(
                key: const ValueKey('attack-apply'),
                onPressed: valid(cells) ? () => Navigator.pop(d, cells) : null,
                child: Text(tr('Aplicar', 'Apply')),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> smoke(Character f) async {
    final w = world;
    final cells = await grid(
      'Smoke Cloud',
      (prior, a) => Attacks.smokeStep(w, f, prior, a),
      valid: (v) => Attacks.smokeValid(w, f, v),
    );
    if (cells != null && context.mounted) {
      apply(
        Attacks.markers(c.value, [
          ...w.terrain.markers,
          for (final a in cells) (cell: a, owner: f.teamId),
        ]),
      );
    }
  }

  Future<void> telekinesis(Character f) async {
    final w = world;
    final options = <(Character?, CellCoordinate)>[
      for (final t in w.characters)
        if (t.teamId == f.teamId &&
            t.footprint == Footprint.single &&
            Attacks.sees(w, f, t.position, math.max(4, f.range)))
          (t, t.position),
      for (final m in w.terrain.markers)
        if (m.owner == null && Attacks.sees(w, f, m.cell, math.max(4, f.range)))
          (null, m.cell),
    ];
    final pick = await choose<int>('Telekinesis', {
      for (final (i, (t, a)) in options.indexed)
        i: t == null ? '◼ ${a.label}' : label(t),
    });
    if (pick == null || !context.mounted) return;
    final (t, a) = options[pick];
    final cells = await grid(
      'Telekinesis · ${a.label}',
      (_, b) => Attacks.tkDestination(w, f, a, b, ally: t),
    );
    if (cells == null || !context.mounted) return;
    if (t != null) {
      c.moveCharacter(t.id, cells.single);
    } else {
      apply(
        Attacks.markers(c.value, [
          ...w.terrain.markers.where((m) => m.cell != a || m.owner != null),
          (cell: cells.single, owner: null),
        ]),
      );
    }
  }

  Future<void> marker(Character f, String action) async {
    final w = world;
    final markers = {...w.terrain.markers};
    final holding = f.combat.holding;
    bool loose(CellCoordinate a) => markers.contains((cell: a, owner: null));
    if (action == 'throw') {
      if (!holding) {
        final choices = markers
            .where(
              (m) => m.owner == null && Attacks.sees(w, f, m.cell, f.range),
            )
            .toList();
        final pick = await choose<int>('RANGE', {
          for (final (i, m) in choices.indexed) i: m.cell.label,
        });
        if (pick == null || !context.mounted) return;
        markers.remove(choices[pick]);
      }
      final t = await target(
        f.forAction(range: 4),
        AttackMode.ranged,
        'RANGE · 4',
      );
      if (t == null || !context.mounted) return;
      final hit = await choose<bool>(label(t), {
        true: tr('Impacto · 2 de daño', 'Hit · 2 damage'),
        false: tr('Fallo', 'Miss'),
      });
      if (hit == null || !context.mounted) return;
      if (hit) {
        final recipient = await wouldHit(w, f, t, {t.id});
        if (!context.mounted) return;
        if (recipient != null) {
          final net = await taken(f, recipient, AttackMode.ranged, 2);
          if (!context.mounted) return;
          await notice('${recipient.label} · ${tr("Daño", "Damage")} 2 → $net');
          if (!context.mounted) return;
        }
      }
      final next = Attacks.markers(c.value, markers);
      apply(next.editCharacter(f.id, f.data.status(holding: false)));
      return;
    }
    if (action == 'hold' &&
        Attacks.rules.breakMinimum(w, f) != null &&
        c.movement.result?.status != MovementStatus.valid) {
      await notice(
        tr(
          'Resuelve separación antes de mover 0 casillas.',
          'Break away before moving 0 squares.',
        ),
      );
      return;
    }
    final cells = await grid(
      tr('Marcador de terreno', 'Terrain marker'),
      (_, a) => action == 'marker'
          ? !loose(a)
          : loose(a) != holding &&
                f.occupiedCells.any(
                  (b) => a == b || Attacks.rules.adjacent(w, a, b),
                ),
    );
    if (cells == null || !context.mounted) return;
    final m = (cell: cells.single, owner: null);
    if (action == 'marker' || holding) {
      markers.add(m);
    } else {
      markers.remove(m);
    }
    final next = Attacks.markers(c.value, markers);
    apply(
      action == 'marker'
          ? next
          : next.editCharacter(
              f.id,
              f.data.status(moved: true, holding: !holding),
            ),
    );
  }
}
