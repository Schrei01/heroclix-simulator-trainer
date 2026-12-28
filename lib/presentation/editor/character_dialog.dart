import '../../domain/characters/movement_ability.dart';

import 'package:material_ui/material_ui.dart';

import '../../domain/board/cell_coordinate.dart';
import '../../domain/characters/character.dart';
import '../../domain/characters/vision_ability.dart';
import '../../domain/characters/team.dart';
import 'editor_controller.dart';
import 'improvement_matrix.dart';
import 'speed_power_picker.dart';
import 'symbol_picker.dart';

String patternName(TeamPattern pattern) => switch (pattern) {
  TeamPattern.solid => 'Liso',
  TeamPattern.stripes => 'Rayas',
  TeamPattern.dots => 'Puntos',
};

/// Todo el formulario, incluidos título y acciones, puede desplazarse con texto grande.
class _ScrollableFormDialog extends StatelessWidget {
  const _ScrollableFormDialog({
    required this.title,
    required this.content,
    required this.actions,
  });
  final Widget title, content;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle(
              style: Theme.of(context).textTheme.headlineSmall!,
              child: title,
            ),
            const SizedBox(height: 16),
            content,
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: actions,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showCharacterDialog(
  BuildContext context,
  EditorController controller, {
  Character? character,
  CellCoordinate? position,
}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return showDialog<void>(
    context: context,
    builder: (_) => CharacterDialog(
      controller: controller,
      character: character,
      position: position,
    ),
  );
}

class CharacterDialog extends StatefulWidget {
  const CharacterDialog({
    required this.controller,
    this.character,
    this.position,
    super.key,
  });
  final EditorController controller;
  final Character? character;
  final CellCoordinate? position;
  @override
  State<CharacterDialog> createState() => _CharacterDialogState();
}

class _CharacterDialogState extends State<CharacterDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _position, _speed, _range;
  late String _team;
  late Footprint _footprint;
  late Set<VisionAbility> _abilities;
  late FigureSize _size;
  late Set<MovementAbility> _movementAbilities;
  SpeedPower? _power;
  AttackPower? _attack;
  DefensePower? _defense;
  DamagePower? _damage;
  late SpeedSymbol _symbol;
  late VehicleMode _vehicle;
  DefenseStats _stats = unknownStats;
  bool _duplicate = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final figure = widget.character;
    _name = TextEditingController(text: figure?.name ?? 'Figura');
    _position = TextEditingController(
      text: (figure?.position ?? widget.position)?.label ?? 'A1',
    );
    _speed = TextEditingController(text: '${figure?.speed ?? 6}');
    _range = TextEditingController(text: '${figure?.range ?? 4}');
    _team = figure?.teamId ?? widget.controller.value.teams.first.id;
    _footprint = figure?.footprint ?? Footprint.single;
    _abilities = {...?figure?.abilities};
    _size = figure?.size ?? FigureSize.normal;
    _movementAbilities = {...?figure?.movementAbilities};
    _power = figure?.speedPower;
    _attack = figure?.attackPower;
    _defense = figure?.defensePower;
    _damage = figure?.damagePower;
    _symbol = figure?.speedSymbol ?? SpeedSymbol.standard;
    _vehicle = figure?.data.vehicleMode ?? VehicleMode.unpiloted;
    _stats = figure?.stats ?? unknownStats;
  }

  @override
  void dispose() {
    for (final field in [_name, _position, _speed, _range]) {
      field.dispose();
    }
    super.dispose();
  }

  String? _number(String? value) {
    final number = int.tryParse(value?.trim() ?? '');
    return number == null || number < 0 || number > 99
        ? 'Entero de 0 a 99.'
        : null;
  }

  Future<void> _choose({required bool pac}) async {
    FocusScope.of(context).unfocus();
    final en = Localizations.localeOf(context).languageCode == 'en';
    final movement = {..._movementAbilities};
    final targeting = {..._abilities};
    var power = _power;
    var attack = _attack;
    var defense = _defense;
    var damage = _damage;
    var stats = _stats;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) {
          void toggle<T>(Set<T> set, T item) => update(() {
            if (!set.remove(item)) {
              set.add(item);
            }
          });
          final content = pac
              ? PacPicker(
                  defense: defense,
                  damage: damage,
                  onDamage: (p) => update(() => damage = p),
                  onDefense: (p) => update(() => defense = p),
                  stats: stats,
                  onStats: (v) => update(() => stats = v),
                  attack: attack,
                  onAttack: (p) => update(() => attack = p),
                  selected: power,
                  onChange: (p) => update(() => power = p),
                )
              : ImprovementMatrix(
                  movement: movement,
                  targeting: targeting,
                  onMove: (a) => toggle(movement, a),
                  onTarget: (a) => toggle(targeting, a),
                );
          final actions = [
            TextButton(
              key: const ValueKey('picker-cancel'),
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(en ? 'Cancel' : 'Cancelar'),
            ),
            FilledButton(
              key: const ValueKey('picker-accept'),
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(en ? 'Accept' : 'Aceptar'),
            ),
          ];
          if (MediaQuery.textScalerOf(context).scale(14) > 20 ||
              MediaQuery.sizeOf(context).height < 360) {
            return _ScrollableFormDialog(
              title: const SizedBox.shrink(),
              content: content,
              actions: actions,
            );
          }
          return Dialog(
            insetPadding: const EdgeInsets.all(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
                      child: content,
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Wrap(spacing: 12, children: actions),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() {
      if (pac) {
        _power = power;
        _attack = attack;
        _defense = defense;
        _damage = damage;
        _stats = stats;
      } else {
        _movementAbilities = movement;
        _abilities = targeting;
      }
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final data = CharacterDraft(
      name: _name.text,
      teamId: _team,
      position: CellCoordinate.parse(_position.text),
      footprint: _footprint,
      speedPower: _power,
      attackPower: _attack,
      defensePower: _defense,
      damagePower: _damage,
      speedSymbol: _symbol,
      vehicleMode: _vehicle,
      stats: _stats,
      combat: _duplicate
          ? freshCombat
          : widget.character?.combat ?? freshCombat,
      speed: int.parse(_speed.text.trim()),
      range: int.parse(_range.text.trim()),
      abilities: _abilities,
      size: _size,
      movementAbilities: _movementAbilities,
    );
    final error = widget.controller.saveCharacter(
      data,
      id: _duplicate ? null : widget.character?.id,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('¿Eliminar figura?'),
        content: const Text(
          'La figura se eliminará de esta sesión. Puedes recuperarla con Deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-character'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      widget.controller.deleteCharacter(widget.character!.id);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    String tr(String es, String english) => en ? english : es;
    return _ScrollableFormDialog(
      title: Text(
        widget.character == null
            ? tr('Nueva figura', 'New figure')
            : '${_duplicate ? tr('Duplicar', 'Duplicate') : tr('Ficha', 'Figure')} ${widget.character!.label}',
      ),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('jump-improvements'),
                    onPressed: () => _choose(pac: false),
                    icon: const Icon(Icons.tune, size: 18),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    label: Text(
                      '${tr("Mejoras", "Abilities")} · ${_movementAbilities.where((a) => a != MovementAbility.other).length + _abilities.where((a) => a != VisionAbility.other).length}',
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('open-pac'),
                    onPressed: () => _choose(pac: true),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: Icon(
                      Icons.bolt,
                      color: _power == null ? null : Color(_power!.details.$2),
                      size: 20,
                    ),
                    label: const Text('PAC'),
                  ),
                  IconButton.outlined(
                    key: const ValueKey('open-symbols'),
                    tooltip: tr(
                      'Símbolos de velocidad y daño',
                      'Speed and damage symbols',
                    ),
                    icon: const FootIcon(),
                    onPressed: () async {
                      final result = await pickSymbols(
                        context,
                        _symbol,
                        _vehicle,
                        _size,
                      );
                      if (mounted && result != null) {
                        setState(() {
                          _symbol = result.$1;
                          _vehicle = result.$2;
                          _size = result.$3;
                        });
                      }
                    },
                  ),
                ],
              ),
              if (_symbol != SpeedSymbol.standard || _size != FigureSize.normal)
                Text(
                  '${symbolName(_symbol, en)} · ${sizeName(_size, en)}',
                  key: const ValueKey('selected-symbols'),
                ),
              if (_damage != null)
                Text(
                  '${tr("Daño", "Damage")} · ${_damage!.details.$1}',
                  key: const ValueKey('selected-damage-power'),
                ),
              if (_power != null)
                Text(
                  '${tr("Velocidad", "Speed")} · ${_power!.details.$1}',
                  key: const ValueKey('selected-speed-power'),
                ),
              if (_attack != null)
                Text(
                  '${tr("Ataque", "Attack")} · ${_attack!.details.$1}',
                  key: const ValueKey('selected-attack-power'),
                ),
              if (_defense != null)
                Text(
                  '${tr("Defensa", "Defense")} · ${_defense!.details.$1}',
                  key: const ValueKey('selected-defense-power'),
                ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('character-name'),
                controller: _name,
                maxLength: 80,
                decoration: InputDecoration(labelText: tr('Nombre', 'Name')),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Introduce un nombre.'
                    : value.trim().length > 80
                    ? 'El nombre es demasiado largo.'
                    : null,
              ),
              DropdownButtonFormField<String>(
                key: ValueKey('character-team-$_team'),
                initialValue: _team,
                isExpanded: true,
                itemHeight: null,
                decoration: InputDecoration(labelText: tr('Equipo', 'Team')),
                items: [
                  for (final team in widget.controller.value.teams)
                    DropdownMenuItem(
                      value: team.id,
                      child: Text(
                        '${team.code} · ${team.name} · ${patternName(team.pattern)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _team = value!),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('new-team'),
                  onPressed: () async {
                    final id = await showDialog<String>(
                      context: context,
                      builder: (_) =>
                          _TeamDialog(controller: widget.controller),
                    );
                    if (id != null && mounted) {
                      setState(() => _team = id);
                    }
                  },
                  icon: const Icon(Icons.group_add_outlined),
                  label: Text(tr('Nuevo equipo', 'New team')),
                ),
              ),
              TextFormField(
                key: const ValueKey('character-position'),
                controller: _position,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: tr('Casilla de anclaje', 'Anchor square'),
                  hintText: 'A1',
                ),
                validator: (value) {
                  try {
                    CellCoordinate.parse(value ?? '');
                    return null;
                  } on FormatException {
                    return 'Usa una coordenada como A1.';
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Footprint>(
                isExpanded: true,
                itemHeight: null,
                key: const ValueKey('character-footprint'),
                initialValue: _footprint,
                decoration: const InputDecoration(labelText: 'Base'),
                items: [
                  for (final base in [
                    ...Footprint.supported,
                    if (!_footprint.isSupported) _footprint,
                  ])
                    DropdownMenuItem(value: base, child: Text(base.label)),
                ],
                onChanged: (value) => setState(() => _footprint = value!),
              ),
              if (_footprint != Footprint.single)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'El anclaje indica la esquina superior izquierda. La huella no concede un tamaño ni habilidades.',
                  ),
                ),
              Flex(
                direction: MediaQuery.textScalerOf(context).scale(14) > 20
                    ? Axis.vertical
                    : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    flex: MediaQuery.textScalerOf(context).scale(14) > 20
                        ? 0
                        : 1,
                    fit: FlexFit.loose,
                    child: TextFormField(
                      key: const ValueKey('character-speed'),
                      controller: _speed,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: tr('Velocidad', 'Speed'),
                      ),
                      validator: _number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: MediaQuery.textScalerOf(context).scale(14) > 20
                        ? 0
                        : 1,
                    fit: FlexFit.loose,
                    child: TextFormField(
                      key: const ValueKey('character-range'),
                      controller: _range,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: tr('Alcance', 'Range'),
                      ),
                      validator: _number,
                    ),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      '⚠ $_error',
                      key: const ValueKey('character-error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              const Divider(height: 24),
              if (widget.character != null && !_duplicate)
                Wrap(
                  children: [
                    TextButton.icon(
                      key: const ValueKey('duplicate-character'),
                      onPressed: () {
                        final cell = widget.controller.value.firstFreeCell(
                          _footprint,
                        );
                        setState(() {
                          _duplicate = true;
                          _error = cell == null
                              ? 'No hay espacio libre para esta base. Indica otro destino o cambia la base.'
                              : null;
                          if (cell != null) _position.text = cell.label;
                        });
                      },
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(tr('Duplicar', 'Duplicate')),
                    ),
                    TextButton.icon(
                      key: const ValueKey('delete-character'),
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline),
                      label: Text(tr('Eliminar figura', 'Delete figure')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancelar', 'Cancel')),
        ),
        FilledButton(
          key: const ValueKey('save-character'),
          onPressed: _save,
          child: Text(tr('Guardar', 'Save')),
        ),
      ],
    );
  }
}

class _TeamDialog extends StatefulWidget {
  const _TeamDialog({required this.controller});
  final EditorController controller;
  @override
  State<_TeamDialog> createState() => _TeamDialogState();
}

class _TeamDialogState extends State<_TeamDialog> {
  final _name = TextEditingController();
  int _color = 0xff81c784;
  TeamPattern _pattern = TeamPattern.dots;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ScrollableFormDialog(
    title: const Text('Nuevo equipo'),
    content: SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('team-name'),
            controller: _name,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Nombre del equipo'),
          ),
          DropdownButtonFormField<int>(
            isExpanded: true,
            itemHeight: null,
            initialValue: _color,
            decoration: const InputDecoration(labelText: 'Color'),
            items: [
              for (final entry in <int, String>{
                0xff81c784: 'Verde',
                0xffffd54f: 'Dorado',
                0xffce93d8: 'Violeta',
                0xff64b5f6: 'Azul',
                0xffff8a80: 'Rojo',
              }.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _color = value!,
          ),
          DropdownButtonFormField<TeamPattern>(
            isExpanded: true,
            itemHeight: null,
            initialValue: _pattern,
            decoration: const InputDecoration(labelText: 'Patrón'),
            items: [
              for (final pattern in TeamPattern.values)
                DropdownMenuItem(
                  value: pattern,
                  child: Text(
                    patternName(pattern),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => _pattern = value!,
          ),
          if (_error != null) Text(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const ValueKey('save-team'),
        onPressed: () {
          final error = widget.controller.addTeam(_name.text, _color, _pattern);
          if (error != null) {
            setState(() => _error = error);
          } else {
            Navigator.pop(context, widget.controller.value.teams.last.id);
          }
        },
        child: const Text('Crear equipo'),
      ),
    ],
  );
}
