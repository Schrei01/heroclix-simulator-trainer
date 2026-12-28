import 'package:material_ui/material_ui.dart';

import '../../domain/characters/character.dart';
import '../../domain/characters/vision_ability.dart';

class FootIcon extends StatelessWidget {
  const FootIcon({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(24),
    painter: _Sole(IconTheme.of(context).color ?? Colors.white),
  );
}

class _Sole extends CustomPainter {
  const _Sole(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color;
    canvas.drawPath(
      Path()
        ..moveTo(6, 10)
        ..cubicTo(6, 5, 19, 6, 18, 11)
        ..cubicTo(18, 14, 15, 14, 15, 19)
        ..cubicTo(15, 24, 7, 24, 8, 19)
        ..cubicTo(9, 14, 6, 14, 6, 10),
      ink,
    );
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(6 + i * 3.35, 3.2 + i * i * .19),
        1.8 - i * .21,
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Sole old) => old.color != color;
}

String symbolName(SpeedSymbol s, bool en) => switch (s) {
  SpeedSymbol.standard => en ? 'Standard' : 'Estándar',
  SpeedSymbol.flight => en ? 'Flight' : 'Volar',
  SpeedSymbol.dolphin => en ? 'Dolphin' : 'Delfín',
  SpeedSymbol.vehicle => en ? 'Vehicle' : 'Vehículo',
};
String sizeName(FigureSize s, bool en) => switch (s) {
  FigureSize.normal => en ? 'Standard' : 'Estándar',
  FigureSize.tiny => en ? 'Tiny' : 'Pequeño',
  FigureSize.giant => en ? 'Giant' : 'Gigante',
  FigureSize.colossal => en ? 'Colossal' : 'Colosal',
};

Future<(SpeedSymbol, VehicleMode, FigureSize)?> pickSymbols(
  BuildContext context,
  SpeedSymbol symbol,
  VehicleMode vehicle,
  FigureSize size,
) {
  final en = Localizations.localeOf(context).languageCode == 'en';
  return showDialog<(SpeedSymbol, VehicleMode, FigureSize)>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        Widget choices<T extends Enum>(
          String prefix,
          List<T> values,
          T selected,
          String Function(T) label,
          ValueChanged<T> change,
        ) => Wrap(
          spacing: 6,
          children: [
            for (final v in values)
              ChoiceChip(
                key: ValueKey('$prefix-${v.name}'),
                label: Text(label(v)),
                selected: selected == v,
                onSelected: (_) => update(() => change(v)),
              ),
          ],
        );
        Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(text, style: Theme.of(context).textTheme.titleSmall),
        );
        return AlertDialog(
          scrollable: true,
          title: Text(en ? 'Combat symbols' : 'Símbolos de combate'),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              heading(en ? 'Speed' : 'Velocidad'),
              choices(
                'symbol',
                SpeedSymbol.values,
                symbol,
                (v) => symbolName(v, en),
                (v) => symbol = v,
              ),
              if (symbol == SpeedSymbol.vehicle) ...[
                choices(
                  'vehicle',
                  VehicleMode.values,
                  vehicle,
                  (v) => switch (v) {
                    VehicleMode.unpiloted => en ? 'No pilot' : 'Sin piloto',
                    VehicleMode.pilot => en ? 'Piloted' : 'Con piloto',
                    VehicleMode.autopilot =>
                      en ? 'Autopilot' : 'Piloto automático',
                  },
                  (v) => vehicle = v,
                ),
                Text(
                  en
                      ? 'Automatic breakaway. A pilot or autopilot is required to act.'
                      : 'Separación automática. Necesita piloto o piloto automático para actuar.',
                ),
                if (vehicle == VehicleMode.autopilot)
                  Text(
                    en
                        ? 'Apply 1 unavoidable damage manually after the action.'
                        : 'Aplica manualmente 1 daño inevitable tras la acción.',
                  ),
              ],
              if (symbol == SpeedSymbol.flight)
                Text(
                  en
                      ? 'Crosses elevations, characters and outdoor blocking terrain.'
                      : 'Atraviesa elevaciones, personajes y terreno bloqueado exterior.',
                ),
              if (symbol == SpeedSymbol.dolphin)
                Text(
                  en
                      ? 'In water, enemies can only target this figure within 4 squares.'
                      : 'En agua, los rivales solo pueden elegirlo como objetivo a 4 casillas o menos.',
                ),
              heading(en ? 'Damage · Size' : 'Daño · Tamaño'),
              choices(
                'size',
                FigureSize.values,
                size,
                (v) => sizeName(v, en),
                (v) => size = v,
              ),
              if (size.great)
                Text(
                  en
                      ? 'Great Size ignores elevation and outdoor blocking for lines of fire in both directions.'
                      : 'Gran tamaño ignora elevación y bloqueado exterior en líneas de visión hacia y desde la figura.',
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(en ? 'Cancel' : 'Cancelar'),
            ),
            FilledButton(
              key: const ValueKey('symbols-accept'),
              onPressed: () => Navigator.pop(context, (
                symbol,
                symbol == SpeedSymbol.vehicle ? vehicle : VehicleMode.unpiloted,
                size,
              )),
              child: Text(en ? 'Accept' : 'Aceptar'),
            ),
          ],
        );
      },
    ),
  );
}
