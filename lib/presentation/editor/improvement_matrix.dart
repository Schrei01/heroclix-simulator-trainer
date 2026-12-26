import 'package:material_ui/material_ui.dart';

import '../../domain/characters/movement_ability.dart';
import '../../domain/characters/vision_ability.dart';
import '../theme/app_theme.dart';

class ImprovementMatrix extends StatelessWidget {
  const ImprovementMatrix({
    super.key,
    required this.movement,
    required this.targeting,
    required this.onMove,
    required this.onTarget,
  });
  final Set<MovementAbility> movement;
  final Set<VisionAbility> targeting;
  final ValueChanged<MovementAbility> onMove;
  final ValueChanged<VisionAbility> onTarget;

  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    String tr(String es, String english) => en ? english : es;
    final move = tr('Movimiento', 'Movement');
    final sight = tr('Visión', 'Targeting');
    final ignore = tr('Ignorar', 'Ignore');
    final cross = tr('Cruzar', 'Cross');
    final destroy = tr('Destruir', 'Destroy');
    final rows = [
      (
        Icons.stairs,
        0xffff8585,
        tr('Elevado', 'Elevated'),
        MovementAbility.elevated,
        cross,
        VisionAbility.elevated,
        ignore,
      ),
      (
        Icons.grass,
        0xff92da84,
        tr('Obstaculizado', 'Hindering'),
        null,
        '',
        VisionAbility.hindering,
        ignore,
      ),
      (
        Icons.grid_view,
        0xffeab77e,
        tr('Bloqueado y muros', 'Blocking and walls'),
        MovementAbility.blocking,
        cross,
        VisionAbility.blocking,
        ignore,
      ),
      (
        Icons.wb_sunny_outlined,
        0xffcb906f,
        tr('Bloqueado exterior', 'Outdoor blocking'),
        MovementAbility.outdoorBlocking,
        cross,
        null,
        '',
      ),
      (
        Icons.flash_on,
        0xffffbd68,
        tr('Destrucción', 'Destruction'),
        MovementAbility.destroyBlocking,
        destroy,
        VisionAbility.destroyBlocking,
        destroy,
      ),
      (
        Icons.people_alt,
        0xffb5c7da,
        tr('Personajes', 'Characters'),
        MovementAbility.characters,
        tr('Separación automática', 'Auto break away'),
        VisionAbility.characters,
        ignore,
      ),
      (
        Icons.compare_arrows,
        0xffe3e8ef,
        tr('Adyacencia', 'Adjacency'),
        MovementAbility.moveThrough,
        tr('Atravesar', 'Move through'),
        VisionAbility.adjacent,
        tr('Atacar', 'Attack'),
      ),
    ];
    final count =
        movement.where((a) => a != MovementAbility.other).length +
        targeting.where((a) => a != VisionAbility.other).length;
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 20;
    Widget header(IconData icon, String label, Color color) => Column(
      children: [
        Icon(icon, color: color, size: 22),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
    const blue = Color(0xff96ccff);
    Widget choice(Enum? ability, String row, String action, bool isMove) {
      if (ability == null) return const Center(child: Text('—'));
      final selected = isMove
          ? movement.contains(ability)
          : targeting.contains(ability);
      final pending = ability is VisionAbility && !ability.supported;
      final color = pending
          ? const Color(0xffffce7c)
          : isMove
          ? AppTheme.accent
          : blue;
      final label = isMove ? move : sight;
      final key = isMove ? 'movement-ability-' : 'ability-';
      void toggle() {
        FocusScope.of(context).unfocus();
        if (ability is MovementAbility) {
          onMove(ability);
        } else {
          onTarget(ability as VisionAbility);
        }
      }

      return Semantics(
        label:
            '$label · $row · $action${pending ? tr(' · sin evaluar', ' · not evaluated') : ''}',
        button: true,
        selected: selected,
        onTap: toggle,
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            color: selected ? color : AppTheme.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(
                color: selected ? color : const Color(0xff41566d),
              ),
            ),
            child: InkWell(
              key: ValueKey('$key${ability.name}'),
              onTap: toggle,
              borderRadius: BorderRadius.circular(9),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 5,
                  ),
                  child: Center(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (selected)
                            const WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(
                                Icons.check_rounded,
                                color: AppTheme.background,
                                size: 16,
                              ),
                            ),
                          TextSpan(
                            text:
                                '${stacked ? "$label · " : ""}$action${pending ? " *" : ""}',
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: selected ? AppTheme.background : color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('Mejoras · $count', 'Improved abilities · $count'),
          key: const ValueKey('improvements'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          tr(
            'Toca para activar o quitar. Puedes combinar mejoras.',
            'Tap to toggle. You can combine abilities.',
          ),
        ),
        const SizedBox(height: 12),
        if (!stacked)
          Row(
            children: [
              const Spacer(flex: 10),
              Expanded(
                flex: 9,
                child: header(Icons.directions_walk, move, AppTheme.accent),
              ),
              Expanded(flex: 9, child: header(Icons.my_location, sight, blue)),
            ],
          ),
        for (final row in rows) ...[
          const Divider(height: 8, color: Color(0xff34475c)),
          Flex(
            direction: stacked ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: stacked
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              Flexible(
                fit: stacked ? FlexFit.loose : FlexFit.tight,
                flex: stacked ? 0 : 10,
                child: Column(
                  children: [
                    Icon(row.$1, size: 19, color: Color(row.$2)),
                    Text(
                      row.$3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (!stacked || row.$4 != null)
                Flexible(
                  fit: stacked ? FlexFit.loose : FlexFit.tight,
                  flex: stacked ? 0 : 9,
                  child: choice(row.$4, row.$3, row.$5, true),
                ),
              if (!stacked || row.$6 != null)
                Flexible(
                  fit: stacked ? FlexFit.loose : FlexFit.tight,
                  flex: stacked ? 0 : 9,
                  child: choice(row.$6, row.$3, row.$7, false),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          tr(
            'Atravesar personajes requiere separación.',
            'Moving through characters requires breaking away.',
          ),
          style: const TextStyle(fontSize: 12),
        ),
        Text(
          tr(
            '* Se guarda en la ficha, pero la visión queda sin evaluar.',
            '* Saved on the figure, but line of fire is not evaluated.',
          ),
          style: const TextStyle(fontSize: 12, color: Color(0xffffce7c)),
        ),
      ],
    );
  }
}
