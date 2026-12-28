import 'package:material_ui/material_ui.dart';

import '../../domain/characters/character.dart';
import '../../infrastructure/local/android_scenario_files.dart';
import '../editor/speed_power_picker.dart';

class ManualScreen extends StatelessWidget {
  const ManualScreen({super.key});
  static const documents = {
    'rules': 'https://wizkids.com/wp-content/uploads/2026/07/HeroClix%20Comprehensive%20Rules%2007.01.26.pdf',
    'pac': 'https://wizkids.com/posters/repository/heroclix/WK-HEROCLIX-MV50%20HeroClix%20Miniatures%20Game%20PAC-10.3.22-FOR%20PRINT.pdf',
  };

  @override
  Widget build(BuildContext context) {
    final en = Localizations.localeOf(context).languageCode == 'en';
    String tr(String es, String english) => en ? english : es;
    Widget document(String id, String name, String description) => Card(
      child: ListTile(
        key: ValueKey('manual-$id'),
        leading: const Icon(Icons.picture_as_pdf_outlined),
        title: Text(name),
        subtitle: Text(description),
        trailing: const Icon(Icons.open_in_new),
        onTap: () async {
          final url = documents[id]!;
          try {
            await AndroidScenarioFiles.channel.invokeMethod<void>(
              'openManual',
              url,
            );
          } on Exception {
            if (!context.mounted) return;
            await showDialog<void>(
              context: context,
              builder: (d) => AlertDialog(
                scrollable: true,
                title: Text(
                  tr(
                    'Abre este enlace en tu navegador',
                    'Open this link in your browser',
                  ),
                ),
                content: SelectableText(url),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(d),
                    child: Text(tr('Cerrar', 'Close')),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Manual de HeroClix', 'HeroClix manual'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              tr('Documentos oficiales', 'Official documents'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              tr(
                'PDF en inglés · Se abren en el navegador con conexión a Internet.',
                'English PDFs · Open online in your browser.',
              ),
            ),
            const SizedBox(height: 10),
            document(
              'rules',
              tr('Reglamento completo', 'Comprehensive rulebook'),
              tr('WizKids · 1 de julio de 2026', 'WizKids · July 1, 2026'),
            ),
            document(
              'pac',
              tr('PAC · Poderes y habilidades', 'PAC · Powers and abilities'),
              tr(
                'Poderes en la página 1 y mejoras en la 2.',
                'Powers on page 1 and improved abilities on page 2.',
              ),
            ),
            const SizedBox(height: 24),
            Text(
              tr('Consulta sin conexión', 'Offline reference'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ExpansionTile(
              title: Text(
                tr(
                  'Destruir bloqueado en diagonal',
                  'Destroying blocking on a diagonal',
                ),
              ),
              subtitle: const Text('§10.4 · §16.8a · §27.5d'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    tr(
                      'Con la mejora de destrucción, el bloqueado atravesado se convierte en escombros. En una esquina se usa el lado menos restrictivo. Si los dos lados bloqueados empatan, la app te deja elegir.\n\nEjemplo de A1 a D4 con un bloque de 2 × 2. Se destruyen B2 y C3 y eliges entre B3 y C2. La otra casilla queda intacta.',
                      'With Destroy Blocking, crossed blocking terrain becomes debris. Use the less restrictive side at a corner. When two blocking sides tie, the app lets you choose.\n\nExample from A1 to D4 through a 2 × 2 block. Destroy B2 and C3, then choose B3 or C2. The other square stays intact.',
                    ),
                  ),
                ),
              ],
            ),
            ExpansionTile(
              key: const ValueKey('manual-damage'),
              title: Text(tr('PAC · Daño', 'PAC · Damage')),
              children: [
                for (final p in DamagePower.values)
                  ListTile(
                    leading: Icon(
                      Icons.square_rounded,
                      color: Color(p.details.$2),
                    ),
                    title: Text(p.details.$1),
                  ),
              ],
            ),
            ExpansionTile(
              key: const ValueKey('manual-defense'),
              title: Text(tr('PAC · Defensa', 'PAC · Defense')),
              children: [
                for (final p in DefensePower.values)
                  ListTile(
                    leading: Icon(
                      Icons.square_rounded,
                      color: Color(p.details.$2),
                    ),
                    title: Text(p.details.$1),
                    subtitle: Text(en ? p.details.$4 : p.details.$3),
                  ),
              ],
            ),
            ExpansionTile(
              key: const ValueKey('manual-attack'),
              title: Text(tr('PAC · Ataque', 'PAC · Attack')),
              children: [
                for (final p in AttackPower.values)
                  ListTile(
                    leading: Icon(
                      Icons.square_rounded,
                      color: Color(p.details.$2),
                    ),
                    title: Text(p.details.$1),
                    subtitle: Text(en ? p.details.$4 : p.details.$3),
                  ),
              ],
            ),
            ExpansionTile(
              key: const ValueKey('manual-speed'),
              title: Text(tr('PAC · Velocidad', 'PAC · Speed')),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    tr(
                      'Elige la figura en Movimiento. Pulsa el nombre del poder para alternar con MOVE o iniciar una acción. Si debes separarte, indica el resultado de 1d6. La app comprueba la ruta y ofrece objetivos para un ataque individual. Resuelve los dados y el daño en el dial. En Visión puedes indicar si es el turno de la figura con Stealth.',
                      'Pick a figure in Movement. Tap the power name to switch to MOVE or start an action. Enter the d6 result if you must break away. The app checks paths and offers single attack targets. Resolve rolls and dial damage at the table. In Vision you can specify whether it is the Stealth figure’s turn.',
                    ),
                  ),
                ),
                for (final p in SpeedPower.values)
                  ListTile(
                    leading: Icon(
                      Icons.square_rounded,
                      color: Color(p.details.$2),
                    ),
                    title: Text(p.details.$1),
                    subtitle: Text(en ? p.details.$4 : p.details.$3),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
