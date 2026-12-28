import '../board/board_dimensions.dart';
import '../board/cell_coordinate.dart';
import 'vision_ability.dart';
import 'movement_ability.dart';

final class Footprint {
  factory Footprint.rectangle({required int width, required int height}) {
    RangeError.checkValueInInterval(width, 1, BoardDimensions.maximum, 'width');
    RangeError.checkValueInInterval(
      height,
      1,
      BoardDimensions.maximum,
      'height',
    );
    return Footprint._(width, height);
  }
  const Footprint._(this.width, this.height);
  static const single = Footprint._(1, 1);
  static const square2 = Footprint._(2, 2);
  static const supported = [
    single,
    square2,
    Footprint._(1, 2),
    Footprint._(2, 1),
    Footprint._(2, 4),
    Footprint._(4, 2),
    Footprint._(3, 6),
    Footprint._(6, 3),
  ];
  bool get isSupported => supported.contains(this);
  final int width;
  final int height;
  String get label => '$width × $height';
  Iterable<CellCoordinate> cellsAt(CellCoordinate position) sync* {
    for (var row = 0; row < height; row++) {
      for (var column = 0; column < width; column++) {
        yield CellCoordinate(
          column: position.column + column,
          row: position.row + row,
        );
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Footprint && width == other.width && height == other.height;
  @override
  int get hashCode => Object.hash(width, height);
}

/// PAC speed slot. The identifier is persisted independently of movement abilities.
enum SpeedPower {
  flurry,
  leapClimb,
  phasingTeleport,
  earthboundNeutralized,
  charge,
  mindControl,
  plasticity,
  forceBlast,
  sidestep,
  hypersonicSpeed,
  stealth,
  runningShot,
}

enum AttackPower {
  bladesClawsFangs,
  energyExplosion,
  pulseWave,
  quake,
  superStrength,
  incapacitate,
  psychicBlast,
  smokeCloud,
  precisionStrike,
  poison,
  stealEnergy,
  telekinesis,
}

/// PAC §27.4. Reference only, never used to evaluate an action.
enum DamagePower {
  rangedCombatExpert,
  battleFury,
  support,
  exploitWeakness,
  enhancement,
  probabilityControl,
  shapeChange,
  closeCombatExpert,
  empower,
  perplex,
  outwit,
  leadership,
}

enum SpeedSymbol { standard, flight, dolphin, vehicle }

enum VehicleMode { unpiloted, pilot, autopilot }

enum DefensePower {
  superSenses,
  toughness,
  defend,
  combatReflexes,
  energyShieldDeflection,
  barrier,
  mastermind,
  willpower,
  invincible,
  impervious,
  regeneration,
  invulnerability,
}

typedef DefenseStats = ({int? printed, int? points, String keywords});
const DefenseStats unknownStats = (printed: null, points: null, keywords: '');
typedef CombatState = ({int tokens, bool moved, bool holding});
const freshCombat = (tokens: 0, moved: false, holding: false);

/// Valores impresos. Los modificadores de una acción nunca se guardan aquí.
final class CharacterDraft {
  factory CharacterDraft({
    required String name,
    required String teamId,
    required CellCoordinate position,
    Footprint footprint = Footprint.single,
    SpeedPower? speedPower,
    AttackPower? attackPower,
    DefensePower? defensePower,
    DamagePower? damagePower,
    SpeedSymbol speedSymbol = SpeedSymbol.standard,
    VehicleMode vehicleMode = VehicleMode.unpiloted,
    DefenseStats stats = unknownStats,
    CombatState combat = freshCombat,
    int speed = 6,
    int range = 4,
    Iterable<VisionAbility> abilities = const [],
    FigureSize size = FigureSize.normal,
    Iterable<MovementAbility> movementAbilities = const [],
  }) {
    final cleaned = name.trim();
    if (cleaned.isEmpty || cleaned.length > 80) {
      throw ArgumentError('El nombre debe tener de 1 a 80 caracteres.');
    }
    if (teamId.isEmpty) throw ArgumentError('Selecciona un equipo.');
    RangeError.checkValueInInterval(speed, 0, 99, 'speed');
    RangeError.checkValueInInterval(range, 0, 99, 'range');
    return CharacterDraft._(
      cleaned,
      teamId,
      position,
      footprint,
      speed,
      range,
      Set.unmodifiable(abilities),
      size,
      Set.unmodifiable(movementAbilities),
      speedPower,
      attackPower,
      defensePower,
      damagePower,
      speedSymbol,
      vehicleMode,
      stats,
      combat,
    );
  }
  const CharacterDraft._(
    this.name,
    this.teamId,
    this.position,
    this.footprint,
    this.speed,
    this.range,
    this.abilities,
    this.size,
    this.movementAbilities,
    this.speedPower,
    this.attackPower,
    this.defensePower,
    this.damagePower,
    this.speedSymbol,
    this.vehicleMode,
    this.stats,
    this.combat,
  );
  final String name;
  final String teamId;
  final CellCoordinate position;
  final Footprint footprint;
  final SpeedPower? speedPower;
  final AttackPower? attackPower;
  final DefensePower? defensePower;
  final DamagePower? damagePower;
  final SpeedSymbol speedSymbol;
  final VehicleMode vehicleMode;
  bool get mixedLevels => speedSymbol == SpeedSymbol.flight || size.great;
  final DefenseStats stats;
  final CombatState combat;
  CharacterDraft status({int? tokens, bool? moved, bool? holding}) =>
      CharacterDraft._(
        name,
        teamId,
        position,
        footprint,
        speed,
        range,
        abilities,
        size,
        movementAbilities,
        speedPower,
        attackPower,
        defensePower,
        damagePower,
        speedSymbol,
        vehicleMode,
        stats,
        (
          tokens: tokens ?? combat.tokens,
          moved: moved ?? combat.moved,
          holding: holding ?? combat.holding,
        ),
      );
  final int speed;
  final int range;
  final Set<VisionAbility> abilities;
  final FigureSize size;
  final Set<MovementAbility> movementAbilities;
  CharacterDraft withTeam(String teamId) => CharacterDraft(
    name: name,
    teamId: teamId,
    position: position,
    footprint: footprint,
    speedPower: speedPower,
    attackPower: attackPower,
    defensePower: defensePower,
    damagePower: damagePower,
    speedSymbol: speedSymbol,
    vehicleMode: vehicleMode,
    stats: stats,
    combat: combat,
    speed: speed,
    range: range,
    abilities: abilities,
    size: size,
    movementAbilities: movementAbilities,
  );
  CharacterDraft at(CellCoordinate position) => CharacterDraft(
    name: name,
    teamId: teamId,
    position: position,
    footprint: footprint,
    speedPower: speedPower,
    attackPower: attackPower,
    defensePower: defensePower,
    damagePower: damagePower,
    speedSymbol: speedSymbol,
    vehicleMode: vehicleMode,
    stats: stats,
    combat: combat,
    speed: speed,
    range: range,
    abilities: abilities,
    size: size,
    movementAbilities: movementAbilities,
  );
}

final class Character {
  Character({required this.id, required this.label, required this.data}) {
    if (id.isEmpty || label.isEmpty) {
      throw ArgumentError('Figura sin identidad.');
    }
  }
  final String id;
  final String label;
  final CharacterDraft data;
  String get name => data.name;
  String get teamId => data.teamId;
  CellCoordinate get position => data.position;
  Footprint get footprint => data.footprint;
  SpeedPower? get speedPower => data.speedPower;
  DamagePower? get damagePower => data.damagePower;
  SpeedSymbol get speedSymbol => data.speedSymbol;
  VehicleMode get vehicleMode => data.vehicleMode;
  bool get vehicle => speedSymbol == SpeedSymbol.vehicle;
  bool get needsPilot => vehicle && data.vehicleMode == VehicleMode.unpiloted;
  DefensePower? get defensePower => data.defensePower;
  DefenseStats get stats => data.stats;
  AttackPower? get attackPower => data.attackPower;
  CombatState get combat => data.combat;
  int get speed => data.speed;
  int get range => data.range;
  Set<VisionAbility> get abilities => data.abilities;
  FigureSize get size => data.size;
  Set<MovementAbility> get movementAbilities => data.movementAbilities;
  Iterable<CellCoordinate> get occupiedCells => footprint.cellsAt(position);
  Character forAction({
    int? speed,
    int? range,
    String? team,
    Iterable<MovementAbility>? movement,
    Iterable<VisionAbility>? targeting,
  }) => revised(
    CharacterDraft(
      name: name,
      teamId: team ?? teamId,
      position: position,
      footprint: footprint,
      size: size,
      speedPower: speedPower,
      attackPower: attackPower,
      defensePower: defensePower,
      damagePower: damagePower,
      speedSymbol: speedSymbol,
      vehicleMode: vehicleMode,
      stats: stats,
      combat: combat,
      speed: speed ?? this.speed,
      range: range ?? this.range,
      movementAbilities: movement ?? movementAbilities,
      abilities: targeting ?? abilities,
    ),
  );
  Character revised(CharacterDraft data) =>
      Character(id: id, label: label, data: data);
}
