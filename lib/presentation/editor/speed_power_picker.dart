import 'package:material_ui/material_ui.dart';

import '../../domain/characters/character.dart';
import '../theme/app_theme.dart';

extension SpeedPowerDisplay on SpeedPower {
  (String, int, String, String) get details => switch (this) {
    SpeedPower.flurry => (
      'Flurry',
      0xffed4343,
      'Hasta dos ataques cuerpo a cuerpo.',
      'Make up to two close attacks.',
    ),
    SpeedPower.leapClimb => (
      'Leap/Climb',
      0xffff922f,
      'Cambia de elevación y atraviesa bloqueado exterior y personajes. Requiere separación.',
      'Cross elevations, outdoor blocking and characters. Break away first.',
    ),
    SpeedPower.phasingTeleport => (
      'Phasing/Teleport',
      0xffffdf43,
      'Separación automática. Atraviesa personajes, elevación y bloqueado sin terminar en bloqueado.',
      'Automatically break away and pass characters, elevation and blocking. End outside blocking.',
    ),
    SpeedPower.earthboundNeutralized => (
      'Earthbound/Neutralized',
      0xff9bd65c,
      'Impide usar Volar y las habilidades mejoradas.',
      'Prevents use of Flight and improved abilities.',
    ),
    SpeedPower.charge => (
      'Charge',
      0xff22884a,
      'Mueve con la mitad de velocidad y luego usa CLOSE como FREE.',
      'Move at half speed, then use CLOSE as FREE.',
    ),
    SpeedPower.mindControl => (
      'Mind Control',
      0xff73c9f5,
      'Controla temporalmente a los objetivos impactados. Alcance mínimo 4.',
      'Temporarily control hit targets. Minimum range 4.',
    ),
    SpeedPower.plasticity => (
      'Plasticity',
      0xff356cd5,
      'Facilita tu separación y dificulta la de rivales adyacentes.',
      'Break away more easily and hinder adjacent enemies trying to leave.',
    ),
    SpeedPower.forceBlast => (
      'Force Blast',
      0xff9851ce,
      'POWER para empujar 3 casillas con visión y alcance mínimo 4. Retroceso opcional al impactar con daño.',
      'POWER to push 3 squares with line of fire and minimum range 4. Optional knockback on a damaging hit.',
    ),
    SpeedPower.sidestep => (
      'Sidestep',
      0xffed9bc7,
      'FREE para mover hasta 2 casillas.',
      'Use FREE to move up to 2 squares.',
    ),
    SpeedPower.hypersonicSpeed => (
      'Hypersonic Speed',
      0xff9299a4,
      'Mueve, ataca con alcance a la mitad y mueve con la velocidad restante. Passenger 0.',
      'Move, attack at half range and move with remaining speed. Passenger 0.',
    ),
    SpeedPower.stealth => (
      'Stealth',
      0xff16191d,
      'Fuera de tu turno, bloquea la visión obstaculizada de rivales no adyacentes.',
      'Outside your turn, block hindered lines of fire from nonadjacent opponents.',
    ),
    SpeedPower.runningShot => (
      'Running Shot',
      0xffffffff,
      'Mueve con la mitad de velocidad y luego usa RANGE como FREE.',
      'Move at half speed, then use RANGE as FREE.',
    ),
  };
}

class SpeedPowerPicker extends StatelessWidget {
  const SpeedPowerPicker({
    super.key,
    required this.selected,
    required this.onChange,
  });
  final SpeedPower? selected;
  final ValueChanged<SpeedPower?> onChange;
  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          en ? 'PAC · Speed' : 'PAC · Velocidad',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          en
              ? 'Passive effects apply automatically. Use Movement to activate actions.'
              : 'Los efectos pasivos se aplican automáticamente. Activa las acciones desde Movimiento.',
        ),
        const SizedBox(height: 12),
        for (final power in <SpeedPower?>[null, ...SpeedPower.values])
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Material(
              color: selected == power
                  ? const Color(0xff234842)
                  : AppTheme.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: selected == power
                      ? AppTheme.accent
                      : Colors.transparent,
                ),
              ),
              child: InkWell(
                key: ValueKey('pac-${power?.name ?? "none"}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChange(power),
                child: Semantics(
                  selected: selected == power,
                  button: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        if (power == null)
                          const Icon(Icons.block, size: 19)
                        else
                          Container(
                            width: 19,
                            height: 19,
                            decoration: BoxDecoration(
                              color: Color(power.details.$2),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: Colors.white54),
                            ),
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                power?.details.$1 ??
                                    (en ? 'No power' : 'Sin poder'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (power != null && power == selected)
                                Text(en ? power.details.$4 : power.details.$3),
                            ],
                          ),
                        ),
                        Icon(
                          selected == power
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: selected == power
                              ? AppTheme.accent
                              : AppTheme.muted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
