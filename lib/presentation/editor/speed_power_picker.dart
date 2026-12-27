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

typedef PowerInfo = (String, int, String, String);

extension AttackDisplay on AttackPower {
  PowerInfo get details => switch (this) {
    AttackPower.bladesClawsFangs => (
      'Blades/Claws/Fangs',
      0xffed4343,
      'Un impacto CLOSE individual permite sustituir el daño por 1d6, mínimo daño impreso menos 1.',
      'On a single close hit, optionally use 1d6 damage, minimum printed damage minus 1.',
    ),
    AttackPower.energyExplosion => (
      'Energy Explosion',
      0xffff922f,
      'RANGE incluye a todos los adyacentes al objetivo. 2 de daño por impacto.',
      'RANGE also targets everyone adjacent to the target. 2 damage per hit.',
    ),
    AttackPower.pulseWave => (
      'Pulse Wave',
      0xffffdf43,
      'RANGE 4. Anula poderes y habilidades en el área. Usa defensa impresa. 1 de daño por impacto.',
      'RANGE 4. Suppress powers and abilities in the area. Use printed defense. 1 damage per hit.',
    ),
    AttackPower.quake => (
      'Quake',
      0xff9bd65c,
      'CLOSE destruye bloqueado a una casilla. Ataca a todos los rivales adyacentes por 2 con retroceso opcional.',
      'CLOSE destroys blocking within one square. Attack all adjacent enemies for 2 with optional knockback.',
    ),
    AttackPower.superStrength => (
      'Super Strength',
      0xff22884a,
      'Retroceso opcional en CLOSE. Permite manipular marcadores de terreno aptos.',
      'Optional close knockback. Handle eligible terrain markers.',
    ),
    AttackPower.incapacitate => (
      'Incapacitate',
      0xff73c9f5,
      'Puedes dar una ficha de acción a cada impactado en lugar del daño normal.',
      'Optionally give each hit character an action token instead of normal damage.',
    ),
    AttackPower.psychicBlast => (
      'Penetrating/Psychic Blast',
      0xff356cd5,
      'El daño de ataques a distancia es penetrante.',
      'Range attacks deal penetrating damage.',
    ),
    AttackPower.smokeCloud => (
      'Smoke Cloud',
      0xff9851ce,
      'POWER coloca hasta 6 humos conectados. Alcance mínimo 4. Ataque −1 a rivales en humo hasta tu próximo turno.',
      'POWER places up to 6 connected smoke markers. Minimum range 4. Enemies in smoke get −1 attack until your next turn.',
    ),
    AttackPower.precisionStrike => (
      'Precision Strike',
      0xffed9bc7,
      'El daño no puede reducirse por debajo de 1. Super Senses rival −1.',
      'Damage cannot be reduced below 1. Opposing Super Senses −1.',
    ),
    AttackPower.poison => (
      'Poison',
      0xff9299a4,
      'FREE inflige 1 a cada rival adyacente si no te moviste ni fuiste colocado este turno.',
      'FREE deals 1 to each adjacent enemy if you have not moved or been placed this turn.',
    ),
    AttackPower.stealEnergy => (
      'Steal Energy',
      0xff16191d,
      'Cura 1 clic tras impactar y causar daño con un ataque CLOSE.',
      'Heal 1 click after a close attack hits and deals damage.',
    ),
    AttackPower.telekinesis => (
      'Telekinesis',
      0xffffffff,
      'POWER coloca un aliado de base individual o un marcador. Alcance mínimo 4 y desplazamiento máximo 4 con visión.',
      'POWER places a single-base ally or marker. Minimum range 4 and maximum displacement 4 with line of fire.',
    ),
  };
}

class PacPicker extends StatefulWidget {
  const PacPicker({
    super.key,
    required this.selected,
    required this.attack,
    required this.onChange,
    required this.onAttack,
  });
  final SpeedPower? selected;
  final AttackPower? attack;
  final ValueChanged<SpeedPower?> onChange;
  final ValueChanged<AttackPower?> onAttack;
  @override
  State<PacPicker> createState() => _PacPickerState();
}

class _PacPickerState extends State<PacPicker> {
  String? open;
  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    Widget section<T extends Enum>(
      String id,
      String name,
      IconData icon,
      List<T> values,
      T? selected,
      PowerInfo Function(T) info,
      ValueChanged<T?> onChange,
    ) {
      final expanded = open == id;
      return Column(
        children: [
          ListTile(
            key: ValueKey('pac-$id'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              icon,
              color: selected == null
                  ? AppTheme.muted
                  : Color(info(selected).$2),
            ),
            title: Text(name),
            subtitle: Text(
              selected == null
                  ? (en ? 'No power' : 'Sin poder')
                  : info(selected).$1,
            ),
            trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            onTap: () => setState(() => open = expanded ? null : id),
          ),
          if (expanded)
            for (final p in <T?>[null, ...values])
              ListTile(
                key: ValueKey(
                  'pac-${p?.name ?? (id == "speed" ? "none" : "attack-none")}',
                ),
                selected: p == selected,
                selectedTileColor: const Color(0xff234842),
                selectedColor: AppTheme.accent,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                minLeadingWidth: 18,
                leading: p == null
                    ? const Icon(Icons.block)
                    : Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Color(info(p).$2),
                          border: Border.all(color: Colors.white54),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                title: Text(
                  p == null ? (en ? 'No power' : 'Sin poder') : info(p).$1,
                ),
                subtitle: p != null && p == selected
                    ? Text(en ? info(p).$4 : info(p).$3)
                    : null,
                trailing: p == selected ? const Icon(Icons.check) : null,
                onTap: () => onChange(p),
              ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('PAC', style: Theme.of(context).textTheme.titleLarge),
        section<SpeedPower>(
          'speed',
          en ? 'Speed' : 'Velocidad',
          Icons.speed,
          SpeedPower.values,
          widget.selected,
          (p) => p.details,
          widget.onChange,
        ),
        const Divider(height: 1),
        section<AttackPower>(
          'attack',
          en ? 'Attack' : 'Ataque',
          Icons.gps_fixed,
          AttackPower.values,
          widget.attack,
          (p) => p.details,
          widget.onAttack,
        ),
      ],
    );
  }
}
