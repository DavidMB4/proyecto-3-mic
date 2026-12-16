import 'package:flutter/material.dart';
import 'screens/catalogo_screen.dart';
import 'screens/recomendador_screen.dart';
import 'screens/consulta_folio_screen.dart';
import 'screens/asistente_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const RentasApp());
}

class RentasApp extends StatelessWidget {
  const RentasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Renta de Herramientas',
      debugShowCheckedModeBanner: false,
      theme: AppTema.claro(),
      home: const MainNavigationScreen(),
    );
  }
}

class _Destino {
  final String etiqueta;
  final String subtitulo;
  final IconData icono;
  final IconData iconoActivo;
  const _Destino(this.etiqueta, this.subtitulo, this.icono, this.iconoActivo);
}

const _destinos = [
  _Destino('Recomendador', 'Te sugerimos la herramienta ideal',
      Icons.auto_awesome_outlined, Icons.auto_awesome),
  _Destino('Catálogo', 'Herramientas disponibles para renta',
      Icons.handyman_outlined, Icons.handyman),
  _Destino('Buscar Folio', 'Consulta o devuelve un apartado',
      Icons.receipt_long_outlined, Icons.receipt_long),
  _Destino('Asistente', 'Resuelve tus dudas al momento',
      Icons.chat_bubble_outline, Icons.chat_bubble),
];

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _indice = 0;

  // IndexedStack conserva el estado de cada pestaña al cambiar de una a otra.
  static const _pantallas = [
    RecomendadorScreen(),
    CatalogoScreen(),
    ConsultaFolioScreen(),
    AsistenteScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 900;
    final destino = _destinos[_indice];

    final cuerpo = SelectionArea(
      child: IndexedStack(index: _indice, children: _pantallas),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColores.naranja,
                borderRadius: BorderRadius.circular(11),
              ),
              child:
                  const Icon(Icons.construction, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Renta de Herramientas'),
                  Text(
                    destino.subtitulo,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColores.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ancho
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _indice,
                  onDestinationSelected: (i) => setState(() => _indice = i),
                  labelType: NavigationRailLabelType.all,
                  minWidth: 92,
                  destinations: [
                    for (final d in _destinos)
                      NavigationRailDestination(
                        icon: Icon(d.icono),
                        selectedIcon: Icon(d.iconoActivo),
                        label: Text(d.etiqueta),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: cuerpo),
              ],
            )
          : cuerpo,
      bottomNavigationBar: ancho
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColores.borde)),
              ),
              child: NavigationBar(
                selectedIndex: _indice,
                onDestinationSelected: (i) => setState(() => _indice = i),
                destinations: [
                  for (final d in _destinos)
                    NavigationDestination(
                      icon: Icon(d.icono),
                      selectedIcon: Icon(d.iconoActivo),
                      label: d.etiqueta,
                    ),
                ],
              ),
            ),
    );
  }
}
