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
  final IconData icono;
  const _Destino(this.etiqueta, this.icono);
}

const _destinos = [
  _Destino('Recomendador', Icons.build_outlined),
  _Destino('Catálogo', Icons.view_list_outlined),
  _Destino('Buscar Folio', Icons.receipt_long_outlined),
  _Destino('Asistente', Icons.chat_bubble_outline),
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

    final cuerpo = SelectionArea(
      child: IndexedStack(index: _indice, children: _pantallas),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 20,
        title: const Text('Renta de Herramientas'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(3),
          child: ColoredBox(
            color: AppColores.naranja,
            child: SizedBox(height: 3, width: double.infinity),
          ),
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
                      label: d.etiqueta,
                    ),
                ],
              ),
            ),
    );
  }
}
