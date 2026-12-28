/// IDs persistentes. No se interpreta texto libre de cartas.
enum VisionAbility {
  elevated('Elevación', '27.6a', true),
  hindering('Obstaculizado', '27.6b', true),
  blocking('Bloqueado y muros', '27.6c', true),
  characters('Personajes', '27.6e', true),
  destroyBlocking('Destruir bloqueado · sin soporte', '27.6d', false),
  adjacent('Ataque adyacente', '27.6f', true),
  other('Otra excepción · sin soporte', '19.3', false);

  const VisionAbility(this.label, this.section, this.supported);
  final String label, section;
  final bool supported;
}

enum FigureSize {
  normal,
  tiny,
  giant,
  colossal;

  int get rank => switch (this) {
    tiny => 0,
    normal => 1,
    giant => 2,
    colossal => 3,
  };
  bool get great => rank >= 2;
  String get label => switch (this) {
    normal => 'Normal',
    tiny => 'Pequeño',
    giant => 'Gigante',
    colossal => 'Colosal',
  };
}
