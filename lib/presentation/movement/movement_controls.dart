import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../application/board/board_session.dart';
import '../../application/board/movement_analysis.dart';
import '../../domain/board/cell_coordinate.dart';
import '../../domain/movement/movement.dart';
import '../../domain/rules/target_analysis_service.dart' show RangeStatus;
import '../editor/editor_controller.dart';
import '../vision/vision_controls.dart' show visionLabel;
import 'movement_painter.dart';
import '../../domain/characters/character.dart';
import '../../domain/movement/speed_actions.dart';
import '../editor/speed_power_picker.dart';

import '../../application/board/attack_actions.dart';
import '../../domain/rules/line_of_sight.dart';
import '../../application/board/defense_actions.dart';
part 'defense_controls.dart';
part 'speed_controls.dart';
part 'attack_controls.dart';

Future<void> showMovementReport(
  BuildContext context,
  EditorController controller,
) => showDialog<void>(
  context: context,
  builder: (_) => MovementDialog(controller: controller),
);

Future<void> _confirm(
  BuildContext context,
  EditorController c, {
  bool report = false,
}) async {
  final m = c.movement;
  var evaluation = m.result!;
  final initial = evaluation;
  final choices = <CellCoordinate>[];
  final en = Localizations.localeOf(context).languageCode == 'en';
  while (evaluation.corner != null) {
    final corner = evaluation.corner!;
    final choice = await showDialog<CellCoordinate>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text(
          en
              ? 'Which square should be destroyed?'
              : '¿Qué casilla quieres destruir?',
        ),
        content: Text(
          '${corner.from.label} → ${corner.to.label}\n${en ? "Both sides are blocking. Choose one to turn into debris." : "Ambos lados están bloqueados. Elige cuál se convierte en escombros."}',
        ),
        actions: [
          TextButton(
            key: const ValueKey('corner-cancel'),
            onPressed: () => Navigator.pop(d),
            child: Text(en ? 'Cancel' : 'Cancelar'),
          ),
          for (final side in [corner.first, corner.second])
            FilledButton(
              key: ValueKey('corner-${side.label}'),
              onPressed: () => Navigator.pop(d, side),
              child: Text(side.label),
            ),
        ],
      ),
    );
    if (!context.mounted || choice == null || !identical(m.result, initial)) {
      return;
    }
    choices.add(choice);
    evaluation = MovementAnalysis.rules.evaluate(
      m.snapshot(c.value),
      m.sourceId!,
      m.route,
      context: m.context,
      choices: choices,
    );
  }
  final actor = MovementAnalysis.rules.figure(
    m.snapshot(c.value),
    m.sourceId!,
    m.context,
  )!;
  final action = m.context;
  final error = c.confirmMovement(choices: choices);
  if (error != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  } else if (context.mounted) {
    if (SpeedActions.followUp(actor, action) != null) {
      final moved = actor.revised(actor.data.at(evaluation.route.last));
      await _SpeedFlow(context, c).follow(moved, action, evaluation.remaining);
    }
    if (report && context.mounted) Navigator.pop(context);
  }
}

class MovementToolbar extends StatelessWidget {
  const MovementToolbar({required this.controller, super.key});
  final EditorController controller;
  @override
  Widget build(BuildContext context) {
    final m = controller.movement, r = m.result;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('movement-choose'),
              tooltip: 'Elegir otra figura',
              onPressed: () => controller.updateMovement((m) => m.clear()),
              icon: const Icon(Icons.person_search_outlined),
            ),
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('movement-report'),
                onPressed: () => showMovementReport(context, controller),
                icon: Icon(
                  Icons.route_outlined,
                  color: movementColor(r?.status),
                ),
                label: Text(
                  r == null
                      ? 'Movimiento · elegir figura'
                      : r.corner != null
                      ? '${r.corner!.first.label} o ${r.corner!.second.label} · elegir ✓'
                      : '${r.cost}/${r.budget} · ${movementLabel(r.status)}',
                  // La ruta sigue siendo un ensayo; la destrucción solo se confirma
                  // mediante el mismo comando que desplaza la figura.
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('movement-back'),
              tooltip: 'Quitar último paso',
              onPressed: m.route.length > 1
                  ? () => controller.updateMovement((m) => m.removeLast())
                  : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              key: const ValueKey('movement-apply'),
              tooltip: 'Confirmar movimiento',
              onPressed: r?.canConfirm == true || r?.corner != null
                  ? () => _confirm(context, controller)
                  : null,
              icon: const Icon(Icons.check),
            ),
            IconButton(
              key: const ValueKey('movement-cancel'),
              tooltip: 'Cancelar ensayo sin mover',
              onPressed: () => controller.updateMovement((m) => m.clear()),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        if (m.sourceId != null) _PowerBar(controller, context),
        if (r?.changes case final changes?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Al confirmar: ${changes.blocking.length} B y ${changes.destroyedWalls.length} muros destruidos · ${changes.debris.length} nuevas casillas con debris',
              key: const ValueKey('movement-effects-summary'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}

class MovementDialog extends StatefulWidget {
  const MovementDialog({required this.controller, super.key});
  final EditorController controller;
  @override
  State<MovementDialog> createState() => _MovementDialogState();
}

class _MovementDialogState extends State<MovementDialog> {
  final _step = TextEditingController(), _destination = TextEditingController();
  String? _error;
  @override
  void dispose() {
    _step.dispose();
    _destination.dispose();
    super.dispose();
  }

  void _coordinate(TextEditingController input, bool search) {
    try {
      final c = CellCoordinate.parse(input.text);
      widget.controller.updateMovement(
        (m) => search ? m.search(c) : m.append(c),
      );
      setState(() => _error = null);
    } on FormatException {
      setState(() => _error = 'Introduce una casilla como B3.');
    } on ArgumentError {
      setState(() => _error = 'Coordenada fuera de límites.');
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<BoardSession>(
    valueListenable: widget.controller,
    builder: (context, s, _) {
      final c = widget.controller, m = c.movement, r = m.result;
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: math.max(80, MediaQuery.sizeOf(context).height - 48),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ensayo de movimiento',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'La figura conserva su posición original. Primero elígela en el mapa; toca pasos vecinos o traza desde ella o desde el último paso. El trazo incluye las casillas intermedias; los saltos por toque o coordenada no se rellenan. Confirmar aplica la ruta válida como una operación de historial.',
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey('movement-source-${m.sourceId}'),
                  initialValue: m.sourceId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Figura que se mueve',
                  ),
                  items: [
                    for (final f in s.characters.all)
                      DropdownMenuItem(
                        value: f.id,
                        child: Text(
                          '${f.label} · ${f.name} · ${f.position.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) c.beginMovement(id);
                  },
                ),
                if (r != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    r.corner == null
                        ? movementLabel(r.status)
                        : 'ELIGE UN LADO',
                    key: const ValueKey('movement-result'),
                    style: TextStyle(
                      color: movementColor(r.status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Recorridas ${r.cost} · velocidad declarada ${r.budget} · restante ${r.remaining}',
                  ),
                  Text(
                    'Distancia directa: ${_direct(m.route)}. La ruta consume sus pasos reales.',
                  ),
                  Text(r.reason, key: const ValueKey('movement-reason')),
                  if (r.changes case final changes?)
                    Text(
                      'Al confirmar: destruir B en ${changes.blocking.map((c) => c.label).join(', ')}; '
                      'muros ${changes.destroyedWalls.map((w) => '${w.firstCell.label}–${w.secondCell.label}').join(', ')}; '
                      'debris obstaculizado en ${changes.debris.map((c) => c.label).join(', ')}.',
                      key: const ValueKey('movement-effects'),
                    ),
                  Text('Ruta: ${m.route.map((c) => c.label).join(' / ')}'),
                  const Text(
                    'ENSAYO: origen y destino se comparan sin mover ni guardar. La velocidad no incorpora modificadores, dados ni acciones.',
                  ),
                  TextField(
                    key: const ValueKey('movement-step'),
                    controller: _step,
                    decoration: const InputDecoration(
                      labelText: 'Siguiente casilla (un paso)',
                    ),
                    onSubmitted: (_) => _coordinate(_step, false),
                  ),
                  TextButton(
                    key: const ValueKey('movement-add-step'),
                    onPressed: () => _coordinate(_step, false),
                    child: const Text('Añadir paso'),
                  ),
                  TextField(
                    key: const ValueKey('movement-destination'),
                    controller: _destination,
                    decoration: const InputDecoration(
                      labelText: 'Destino para buscar rutas',
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('movement-search'),
                    onPressed: () => _coordinate(_destination, true),
                    child: const Text('Buscar alternativas verificadas'),
                  ),
                  if (m.alternatives case final search?) ...[
                    Text(
                      search.reason,
                      key: const ValueKey('movement-search-result'),
                    ),
                    for (var i = 0; i < search.routes.length; i++)
                      TextButton(
                        key: ValueKey('movement-route-$i'),
                        onPressed: () =>
                            c.updateMovement((m) => m.choose(search.routes[i])),
                        child: Text(
                          '${search.routes[i].cost} pasos · ${search.routes[i].route.map((c) => c.label).join(' / ')}',
                        ),
                      ),
                  ],
                  CheckboxListTile(
                    key: const ValueKey('movement-special'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Otro efecto de movimiento no modelado'),
                    value: m.specialEffects,
                    onChanged: (v) =>
                        c.updateMovement((m) => m.setEffects(v ?? false)),
                  ),
                  ExpansionTile(
                    key: const ValueKey('movement-log'),
                    title: const Text(
                      'Pasos y reglas aplicadas',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    children: [
                      for (final e in r.events)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            '${e.step}. ${e.cell.label} · ${e.citation}\n${e.reason}',
                          ),
                        ),
                    ],
                  ),
                  if (m.before != null && m.after != null)
                    ExpansionTile(
                      key: const ValueKey('movement-comparison'),
                      title: const Text(
                        'Visión y alcance antes / después',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      children: [
                        const Text(
                          'Se reutilizan los motores de visión y alcance de la ficha. No valida ataques.',
                        ),
                        for (final before in m.before!.targets)
                          Builder(
                            builder: (context) {
                              final after = m.after!.targets
                                  .where((t) => t.target.id == before.target.id)
                                  .first;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '${before.target.label} · ${before.target.position.label}\n'
                                  '${visionLabel(before.vision.status)} / ${visionLabel(after.vision.status)}\n'
                                  'Distancia ${before.distance.squares ?? '?'} / ${after.distance.squares ?? '?'} · '
                                  'alcance ${_range(before.range)} / ${_range(after.range)}',
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  TextButton(
                    key: const ValueKey('movement-reset'),
                    onPressed: () => c.updateMovement((m) => m.reset()),
                    child: const Text('Volver al inicio del ensayo'),
                  ),
                  FilledButton(
                    key: const ValueKey('movement-confirm'),
                    onPressed: r.canConfirm || r.corner != null
                        ? () => _confirm(context, c, report: true)
                        : null,
                    child: Text(
                      r.corner == null
                          ? 'Confirmar movimiento'
                          : 'Elegir casilla y confirmar',
                    ),
                  ),
                ],
                if (_error != null)
                  Text(_error!, key: const ValueKey('movement-error')),
                Wrap(
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('movement-cancel-dialog'),
                      onPressed: () {
                        c.updateMovement((m) => m.clear());
                        Navigator.pop(context);
                      },
                      child: const Text('Cancelar ensayo'),
                    ),
                    TextButton(
                      key: const ValueKey('movement-close'),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Volver al tablero'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  int _direct(List<CellCoordinate> route) => route.isEmpty
      ? 0
      : math.max(
          (route.last.column - route.first.column).abs(),
          (route.last.row - route.first.row).abs(),
        );
  String _range(RangeStatus r) => switch (r) {
    RangeStatus.within => 'dentro',
    RangeStatus.outside => 'fuera',
    RangeStatus.notEvaluated => 'no evaluado',
  };
}
