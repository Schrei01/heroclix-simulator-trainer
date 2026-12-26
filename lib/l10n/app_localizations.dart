import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);
  final Locale locale;
  bool get isEnglish => locale.languageCode == 'en';

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  String get offlinePractice =>
      isEnglish ? 'OFFLINE PRACTICE' : 'PRÁCTICA OFFLINE';
  String get tagline => isEnglish
      ? 'Your tactical practice space.'
      : 'Tu espacio de práctica táctica.';
  String get intro => isEnglish
      ? 'Build your scenario and practice movement, distances, range and line of sight with explanations and references. Practice exercises and manage turns in physical games with Priority.'
      : 'Construye tu escenario y ensaya movimiento, distancias, alcance y visión con explicaciones y referencias. Practica ejercicios y administra turnos de partidas físicas con Priority.';
  String get chooseTool =>
      isEnglish ? 'Choose a tool' : 'Elige una herramienta';
  String get offlineNote => isEnglish
      ? 'Play without an account or internet. The scenario is temporary while the app is open. Save it to the library to keep it.'
      : 'Puedes jugar sin cuenta y sin conexión. Escenario temporal mientras la app está abierta. Guarda en biblioteca para conservarlo.';
  String get localExamples => isEnglish ? 'Local examples' : 'Ejemplos locales';
  String get quickGuide => isEnglish ? 'Quick guide' : 'Guía rápida';
  String get about => isEnglish ? 'About' : 'Acerca de';
  String get language => isEnglish ? 'Español' : 'English';
  String get editorDescription => isEnglish
      ? 'Build scenarios, inspect line of sight and range, try routes and compare positions.'
      : 'Construye escenarios, consulta visión y alcance, ensaya rutas y compara posiciones.';
  String get trainerDescription => isEnglish
      ? 'Practice with exercises and explanations.'
      : 'Practica con ejercicios y explicaciones.';
  String get priorityDescription => isEnglish
      ? 'Manage turns, priority, actions, time and points in physical games for 2 to 6 players.'
      : 'Gestiona turnos, prioridad, acciones, tiempos y puntos en partidas físicas de 2 a 6 jugadores.';
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();
  @override
  bool isSupported(Locale locale) => ['es', 'en'].contains(locale.languageCode);
  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  @override
  bool shouldReload(covariant AppLocalizationsDelegate old) => false;
}
