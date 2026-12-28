import '../../domain/terrain/terrain.dart';
import '../../domain/characters/movement_ability.dart';

import 'dart:convert';

import '../board/board_session.dart';
import '../board/layer_codec.dart';
import '../../domain/board/board_dimensions.dart';
import '../../domain/board/cell_coordinate.dart';
import '../../domain/characters/character.dart';
import '../../domain/characters/vision_ability.dart';
import '../../domain/characters/character_repository.dart';
import '../../domain/characters/team.dart';
import 'scenario_document.dart';

final class ScenarioCodec {
  const ScenarioCodec();
  static const maxBytes = 2 * 1024 * 1024;
  Map<String, Object?> toMap(ScenarioDocument doc) {
    final state = doc.session, layers = const LayerCodec().encode(doc.session);
    final teams = state.teams.toList()..sort((a, b) => a.id.compareTo(b.id));
    final figures = state.characters.all.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return {
      'schemaVersion': ScenarioDocument.schemaVersion,
      'metadata': {
        'id': doc.id,
        'name': doc.name,
        'rulesVersion': doc.rulesVersion,
        'createdAt': doc.createdAt.toIso8601String(),
        'modifiedAt': doc.modifiedAt.toIso8601String(),
      },
      'board': {
        'rows': state.dimensions.rows,
        'columns': state.dimensions.columns,
      },
      'teams': [
        for (final team in teams)
          {
            'id': team.id,
            'code': team.code,
            'name': team.name,
            'color': team.color,
            'pattern': team.pattern.name,
          },
      ],
      'characters': [
        for (final figure in figures)
          {
            'id': figure.id,
            'label': figure.label,
            'name': figure.name,
            'teamId': figure.teamId,
            'position': figure.position.label,
            'footprint': {
              'width': figure.footprint.width,
              'height': figure.footprint.height,
            },
            'speed': figure.speed,
            if (figure.speedPower != null)
              'speedPower': figure.speedPower!.name,
            if (figure.damagePower != null)
              'damagePower': figure.damagePower!.name,
            if (figure.speedSymbol != SpeedSymbol.standard)
              'speedSymbol': figure.speedSymbol.name,
            if (figure.vehicle) 'vehicleMode': figure.data.vehicleMode.name,
            if (figure.defensePower != null)
              'defensePower': figure.defensePower!.name,
            if (figure.stats != unknownStats)
              'defenseStats': {
                'printed': figure.stats.printed,
                'points': figure.stats.points,
                'keywords': figure.stats.keywords,
              },
            if (figure.attackPower != null)
              'attackPower': figure.attackPower!.name,
            if (figure.combat != freshCombat)
              'combat': {
                'tokens': figure.combat.tokens,
                'moved': figure.combat.moved,
                'holding': figure.combat.holding,
              },
            'range': figure.range,
            'visionAbilities': [
              for (final a
                  in figure.abilities.toList()
                    ..sort((a, b) => a.index.compareTo(b.index)))
                a.name,
            ],
            'size': figure.size.name,
            'movementAbilities': [
              for (final a
                  in figure.movementAbilities.toList()
                    ..sort((a, b) => a.index.compareTo(b.index)))
                a.name,
            ],
          },
      ],
      'terrain': layers['terrain'],
      'walls': layers['walls'],
      'transitions': layers['transitions'],
      'environment': layers['environment'],
      'indoorCells': layers['indoorCells'],
      'debrisCells': layers['debrisCells'],
      if (state.terrain.barriers.isNotEmpty)
        'barriers': [
          for (final e in state.terrain.barriers.entries)
            {'cell': e.key.label, 'team': e.value},
        ],
      if (state.terrain.markers.isNotEmpty)
        'pacMarkers': [
          for (final m in state.terrain.markers)
            {'cell': m.cell.label, 'owner': m.owner},
        ],
      'counters': {
        'nextCharacter': state.nextCharacter,
        'nextTeam': state.nextTeam,
      },
    };
  }

  String encode(ScenarioDocument document) {
    final result = const JsonEncoder.withIndent('  ').convert(toMap(document));
    if (utf8.encode(result).length > maxBytes) {
      throw const FormatException('El escenario supera el límite de 2 MiB.');
    }
    return result;
  }

  static Object? parseBounded(String source, {int limit = maxBytes}) {
    if (source.length > limit || utf8.encode(source).length > limit) {
      throw const FormatException(
        'Archivo demasiado grande. Máximo 2 MiB por escenario.',
      );
    }
    var depth = 0, containers = 0;
    bool quoted = false, escaped = false;
    for (final unit in source.codeUnits) {
      if (quoted) {
        if (escaped) {
          escaped = false;
        } else if (unit == 92) {
          escaped = true;
        } else if (unit == 34) {
          quoted = false;
        }
      } else if (unit == 34) {
        quoted = true;
      } else if (unit == 123 || unit == 91) {
        depth++;
        containers++;
        if (depth > 16 || containers > 20000) {
          throw const FormatException('JSON demasiado anidado o complejo.');
        }
      } else if (unit == 125 || unit == 93) {
        depth--;
      }
    }
    return jsonDecode(source);
  }

  ScenarioDocument decode(String source) => fromMap(parseBounded(source));
  static Map<String, dynamic> object(Object? value, Set<String> keys) {
    if (value is! Map ||
        value.length != keys.length ||
        value.keys.any((key) => key is! String || !keys.contains(key))) {
      throw const FormatException('Campos desconocidos o incompletos.');
    }
    return Map<String, dynamic>.from(value);
  }

  static String text(Object? value, int max) {
    if (value is! String ||
        value.isEmpty ||
        value.length > max ||
        value.trim() != value) {
      throw const FormatException('Texto inválido o demasiado largo.');
    }
    return value;
  }

  static int integer(Object? value, int min, int max) {
    if (value is! int || value < min || value > max) {
      throw const FormatException('Número entero fuera de límites.');
    }
    return value;
  }

  ScenarioDocument fromMap(Object? source) {
    try {
      final version = source is Map ? source['schemaVersion'] : null;
      final root = object(source, {
        'schemaVersion',
        'metadata',
        'board',
        'teams',
        'characters',
        'terrain',
        'walls',
        'counters',
        if (version != 1) 'transitions',
        if (version == 4 || version == 5) ...{'environment', 'indoorCells'},
        if (version == 5) 'debrisCells',
        if (version == 5 && source is Map && source.containsKey('barriers'))
          'barriers',
        if (version == 5 && source is Map && source.containsKey('pacMarkers'))
          'pacMarkers',
      });
      if (root['schemaVersion'] is! int ||
          (version != 1 &&
              version != 2 &&
              version != 3 &&
              version != 4 &&
              version != 5)) {
        throw const FormatException(
          'Versión de escenario no compatible. El archivo se conserva sin modificar.',
        );
      }
      final meta = object(root['metadata'], {
        'id',
        'name',
        'rulesVersion',
        'createdAt',
        'modifiedAt',
      });
      DateTime date(Object? value) {
        final string = text(value, 32), date = DateTime.tryParse(string);
        if (date == null || !date.isUtc || date.toIso8601String() != string) {
          throw const FormatException('Fecha UTC inválida.');
        }
        return date;
      }

      final board = object(root['board'], {'rows', 'columns'});
      final dimensions = BoardDimensions(
        rows: integer(board['rows'], 2, 40),
        columns: integer(board['columns'], 2, 40),
      );
      final rawTeams = root['teams'], rawFigures = root['characters'];
      if (rawTeams is! List ||
          rawTeams.isEmpty ||
          rawTeams.length > 32 ||
          rawFigures is! List ||
          rawFigures.length > dimensions.cellCount) {
        throw const FormatException('Cantidad de equipos o figuras inválida.');
      }
      final teams = <Team>[], teamIds = <String>{}, teamNames = <String>{};
      var maxTeam = 0, maxFigure = 0;
      for (final value in rawTeams) {
        final data = object(value, {'id', 'code', 'name', 'color', 'pattern'});
        final id = text(data['id'], 32),
            match = RegExp(r'^team-([1-9][0-9]{0,8})$').firstMatch(id);
        if (match == null || !teamIds.add(id)) {
          throw const FormatException('ID de equipo inválido o duplicado.');
        }
        final number = int.parse(match.group(1)!);
        if (number > maxTeam) maxTeam = number;
        final name = text(data['name'], 40),
            pattern = TeamPattern.values
                .where((p) => p.name == data['pattern'])
                .firstOrNull;
        if (data['code'] != 'T$number' ||
            pattern == null ||
            !teamNames.add(name.toLowerCase())) {
          throw const FormatException(
            'Código, nombre o patrón de equipo inválido.',
          );
        }
        teams.add(
          Team(
            id: id,
            code: data['code'] as String,
            name: name,
            color: integer(data['color'], 0xff000000, 0xffffffff),
            pattern: pattern,
          ),
        );
      }
      var characters = const CharacterRepository.empty();
      for (final value in rawFigures) {
        final data = object(value, {
          'id',
          'label',
          'name',
          'teamId',
          'position',
          'footprint',
          'speed',
          if (version == 5 && value is Map && value.containsKey('speedPower'))
            'speedPower',
          for (final key in [
            'attackPower',
            'defensePower',
            'defenseStats',
            'damagePower',
            'speedSymbol',
            'vehicleMode',
            'combat',
          ])
            if (version == 5 && value is Map && value.containsKey(key)) key,
          'range',
          if (version != 1) ...['visionAbilities', 'size'],
          if (version == 3 || version == 4 || version == 5) 'movementAbilities',
        });
        final id = text(data['id'], 32),
            match = RegExp(r'^figure-([1-9][0-9]{0,8})$').firstMatch(id);
        if (match == null) {
          throw const FormatException('ID de figura inválido.');
        }
        final number = int.parse(match.group(1)!);
        if (number > maxFigure) maxFigure = number;
        if (data['label'] != CellCoordinate.columnLabel(number - 1) ||
            !teamIds.contains(data['teamId'])) {
          throw const FormatException('Etiqueta o equipo de figura inválido.');
        }
        final footprint = object(data['footprint'], {'width', 'height'});
        final abilityData = version != 1
            ? data['visionAbilities']
            : const <Object?>[];
        final size = version == 1
            ? FigureSize.normal
            : FigureSize.values
                  .where((s) => s.name == data['size'])
                  .firstOrNull;
        if (abilityData is! List ||
            size == null ||
            abilityData.length > VisionAbility.values.length) {
          throw const FormatException('Capacidades o tamaño inválidos.');
        }
        final abilities = <VisionAbility>{};
        for (final value in abilityData) {
          final ability = VisionAbility.values
              .where((a) => a.name == value)
              .firstOrNull;
          if (ability == null || !abilities.add(ability)) {
            throw const FormatException('Capacidad desconocida o duplicada.');
          }
        }
        final movementData = (version == 3 || version == 4 || version == 5)
            ? data['movementAbilities']
            : const <Object?>[];
        if (movementData is! List ||
            movementData.length > MovementAbility.values.length) {
          throw const FormatException('Capacidades de movimiento inválidas.');
        }
        final movementAbilities = <MovementAbility>{};
        for (final value in movementData) {
          final ability = MovementAbility.values
              .where((a) => a.name == value)
              .firstOrNull;
          if (ability == null || !movementAbilities.add(ability)) {
            throw const FormatException(
              'Capacidad de movimiento desconocida o duplicada.',
            );
          }
        }
        final power = SpeedPower.values
            .where((p) => p.name == data['speedPower'])
            .firstOrNull;
        if (data.containsKey('speedPower') && power == null) {
          throw const FormatException('Poder de velocidad desconocido.');
        }
        T? optionalEnum<T extends Enum>(String key, List<T> choices) {
          if (!data.containsKey(key)) return null;
          return choices.firstWhere(
            (v) => v.name == data[key],
            orElse: () => throw FormatException('Valor desconocido para $key.'),
          );
        }

        final symbol =
            optionalEnum('speedSymbol', SpeedSymbol.values) ??
            SpeedSymbol.standard;
        if (symbol != SpeedSymbol.vehicle && data.containsKey('vehicleMode')) {
          throw const FormatException('Solo un vehículo admite piloto.');
        }
        final defense = DefensePower.values
            .where((p) => p.name == data['defensePower'])
            .firstOrNull;
        if (data.containsKey('defensePower') && defense == null) {
          throw const FormatException('Poder de defensa desconocido.');
        }
        var stats = unknownStats;
        if (data.containsKey('defenseStats')) {
          final v = object(data['defenseStats'], {
            'printed',
            'points',
            'keywords',
          });
          final keys = v['keywords'];
          if (keys is! String || keys.length > 300) {
            throw const FormatException('Palabras clave inválidas.');
          }
          stats = (
            printed: v['printed'] == null ? null : integer(v['printed'], 0, 99),
            points: v['points'] == null ? null : integer(v['points'], 0, 99999),
            keywords: keys,
          );
        }
        final attack = AttackPower.values
            .where((p) => p.name == data['attackPower'])
            .firstOrNull;
        if (data.containsKey('attackPower') && attack == null) {
          throw const FormatException('Poder de ataque desconocido.');
        }
        var combat = freshCombat;
        if (data.containsKey('combat')) {
          final state = object(data['combat'], {'tokens', 'moved', 'holding'});
          if (state['moved'] is! bool || state['holding'] is! bool) {
            throw const FormatException('Estado de ataque inválido.');
          }
          combat = (
            tokens: integer(state['tokens'], 0, 2),
            moved: state['moved'] as bool,
            holding: state['holding'] as bool,
          );
        }
        final figure = Character(
          id: id,
          label: data['label'] as String,
          data: CharacterDraft(
            name: text(data['name'], 80),
            teamId: data['teamId'] as String,
            position: CellCoordinate.parse(text(data['position'], 12)),
            footprint: Footprint.rectangle(
              width: integer(footprint['width'], 1, 40),
              height: integer(footprint['height'], 1, 40),
            ),
            speedPower: power,
            attackPower: attack,
            defensePower: defense,
            damagePower: optionalEnum('damagePower', DamagePower.values),
            speedSymbol: symbol,
            vehicleMode:
                optionalEnum('vehicleMode', VehicleMode.values) ??
                VehicleMode.unpiloted,
            stats: stats,
            combat: combat,
            speed: integer(data['speed'], 0, 99),
            range: integer(data['range'], 0, 99),
            abilities: abilities,
            size: size,
            movementAbilities: movementAbilities,
          ),
        );
        characters = characters.add(figure, dimensions);
      }
      final layers = const LayerCodec().decode({
        'layerSchemaVersion': version == 5
            ? 4
            : version == 4
            ? 3
            : 2,
        if (version == 4 || version == 5) ...{
          'environment': root['environment'],
          'indoorCells': root['indoorCells'],
        },
        if (version == 5) 'debrisCells': root['debrisCells'],
        'rows': dimensions.rows,
        'columns': dimensions.columns,
        'terrain': root['terrain'],
        'walls': root['walls'],
        'transitions': version != 1 ? root['transitions'] : const <Object?>[],
      }, dimensions);
      final counters = object(root['counters'], {'nextCharacter', 'nextTeam'});
      final effects = <PacMarker>{};
      if (root.containsKey('pacMarkers')) {
        final items = root['pacMarkers'];
        if (items is! List ||
            items.length > dimensions.cellCount * (teams.length + 1)) {
          throw const FormatException('Marcadores inválidos.');
        }
        for (final item in items) {
          final marker = object(item, {'cell', 'owner'});
          final cell = CellCoordinate.parse(text(marker['cell'], 12));
          final owner = marker['owner'];
          if (!dimensions.contains(cell) ||
              layers.terrain.at(cell).type == TerrainType.blocking ||
              (owner != null && !teams.any((t) => t.id == owner)) ||
              effects.any((m) => m.cell == cell && m.owner == owner)) {
            throw const FormatException('Marcador PAC inválido.');
          }
          effects.add((cell: cell, owner: owner as String?));
        }
      }
      final barriers = <CellCoordinate, String>{};
      if (root.containsKey('barriers')) {
        final items = root['barriers'];
        if (items is! List || items.length > dimensions.cellCount) {
          throw const FormatException('Barreras inválidas.');
        }
        for (final item in items) {
          final b = object(item, {'cell', 'team'});
          final a = CellCoordinate.parse(text(b['cell'], 12)),
              team = text(b['team'], 32);
          if (!dimensions.contains(a) ||
              barriers.containsKey(a) ||
              characters.at(a) != null ||
              layers.terrain.at(a).type == TerrainType.blocking ||
              !teams.any((t) => t.id == team)) {
            throw const FormatException('Barrera inválida.');
          }
          barriers[a] = team;
        }
      }
      final session = BoardSession.restore(
        dimensions: dimensions,
        teams: teams,
        characters: characters,
        terrain: layers.terrain.withMarkers(effects).withBarriers(barriers),
        walls: layers.walls,
        nextCharacter: integer(
          counters['nextCharacter'],
          maxFigure + 1,
          1000000000,
        ),
        nextTeam: integer(counters['nextTeam'], maxTeam + 1, 1000000000),
      );
      return ScenarioDocument(
        id: text(meta['id'], 34),
        name: text(meta['name'], 80),
        rulesVersion: text(meta['rulesVersion'], 40),
        createdAt: date(meta['createdAt']),
        modifiedAt: date(meta['modifiedAt']),
        session: session,
      );
    } on ArgumentError catch (error) {
      throw FormatException('Escenario inválido: $error');
    } on PlacementException catch (error) {
      throw FormatException('Escenario inválido: ${error.message}');
    }
  }
}
