import 'package:flutter/material.dart';
import '../models/herramienta.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/imagen_herramienta.dart';
import '../widgets/ui.dart';

class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

enum _Orden { relevancia, precioMenor, precioMayor }

class _CatalogoScreenState extends State<CatalogoScreen> {
  List<Herramienta> _herramientas = [];
  bool _cargando = true;
  String _error = '';
  String? _categoria; // null = todas
  bool _soloDisponibles = false;
  _Orden _orden = _Orden.relevancia;
  final TextEditingController _busquedaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargarCatalogo();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  Future<void> _cargarCatalogo() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final items = await ApiService.getCatalogo();
      if (!mounted) return;
      setState(() {
        _herramientas = items;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  List<String> get _categorias {
    final vistas = <String>[];
    for (final h in _herramientas) {
      if (h.categoriaNombre.isNotEmpty && !vistas.contains(h.categoriaNombre)) {
        vistas.add(h.categoriaNombre);
      }
    }
    return vistas;
  }

  List<Herramienta> get _filtradas {
    final q = _busquedaController.text.trim().toLowerCase();
    final lista = _herramientas.where((h) {
      if (_categoria != null && h.categoriaNombre != _categoria) return false;
      if (_soloDisponibles && h.stock <= 0) return false;
      if (q.isEmpty) return true;
      return h.nombre.toLowerCase().contains(q) ||
          h.marca.toLowerCase().contains(q) ||
          h.categoriaNombre.toLowerCase().contains(q) ||
          h.subcategoriaNombre.toLowerCase().contains(q);
    }).toList();
    switch (_orden) {
      case _Orden.precioMenor:
        lista.sort((a, b) => a.precioDia.compareTo(b.precioDia));
        break;
      case _Orden.precioMayor:
        lista.sort((a, b) => b.precioDia.compareTo(a.precioDia));
        break;
      case _Orden.relevancia:
        break;
    }
    return lista;
  }

  void _mostrarDetalle(Herramienta h) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColores.superficie,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        builder: (ctx, scroll) =>
            _DetalleHerramienta(herramienta: h, scroll: scroll),
      ),
    );
  }

  Widget _barraBusqueda() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _busquedaController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, marca o tipo',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busquedaController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(_busquedaController.clear),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<_Orden>(
            tooltip: 'Ordenar',
            initialValue: _orden,
            onSelected: (o) => setState(() => _orden = o),
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: _Orden.relevancia, child: Text('Relevancia')),
              PopupMenuItem(
                  value: _Orden.precioMenor,
                  child: Text('Precio: menor a mayor')),
              PopupMenuItem(
                  value: _Orden.precioMayor,
                  child: Text('Precio: mayor a menor')),
            ],
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: AppColores.superficie,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColores.borde),
              ),
              child: const Icon(Icons.swap_vert),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Recargar catálogo',
            onPressed: _cargarCatalogo,
          ),
        ],
      ),
    );
  }

  Widget _filtros() {
    final categorias = _categorias;
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        children: [
          _chip('Todas', _categoria == null,
              () => setState(() => _categoria = null)),
          for (final c in categorias)
            _chip(c, _categoria == c, () => setState(() => _categoria = c)),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: FilterChip(
              label: const Text('Solo disponibles'),
              selected: _soloDisponibles,
              onSelected: (v) => setState(() => _soloDisponibles = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String texto, bool activo, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(texto),
        selected: activo,
        showCheckmark: false,
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _construirTarjeta(Herramienta h) {
    final sinStock = h.stock <= 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _mostrarDetalle(h),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Opacity(
                opacity: sinStock ? 0.45 : 1,
                child: ImagenHerramienta(
                  assetPath: h.assetImagen,
                  size: 92,
                  borderRadius: 4,
                  fallbackColor: AppColores.textoSecundario,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 17,
                          height: 1.15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [h.marca, h.potencia, h.subcategoriaNombre]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColores.textoSecundario, fontSize: 14),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 14,
                      runSpacing: 2,
                      children: [
                        InsigniaStock(stock: h.stock),
                        InsigniaRiesgo(
                            nivel: h.nivelRiesgo, etiqueta: h.nivelRiesgoLabel),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          dinero(h.precioDia),
                          style: const TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        const Text(
                          ' por día',
                          style: TextStyle(
                              fontSize: 14, color: AppColores.textoSecundario),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'depósito ${dinero(h.depositoGarantia)}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColores.textoSecundario),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contenido() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error.isNotEmpty) {
      return EstadoVacio(
        titulo: 'No se pudo cargar el catálogo',
        mensaje: _error.replaceFirst('Exception: ', ''),
        accion: 'Reintentar',
        onAccion: _cargarCatalogo,
      );
    }
    final lista = _filtradas;
    if (lista.isEmpty) {
      return const EstadoVacio(
        titulo: 'Sin resultados',
        mensaje: 'Prueba con otra palabra o quita los filtros.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnas = constraints.maxWidth >= 1000
            ? 3
            : constraints.maxWidth >= 640
                ? 2
                : 1;
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '${lista.length} herramienta${lista.length == 1 ? '' : 's'}'
                  '${_categoria != null ? ' en $_categoria' : ''}',
                  style: const TextStyle(
                      fontSize: 14, color: AppColores.textoSecundario),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: columnas == 1
                  ? SliverList.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _construirTarjeta(lista[i]),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columnas,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 160,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _construirTarjeta(lista[i]),
                        childCount: lista.length,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Column(
          children: [
            _barraBusqueda(),
            if (_herramientas.isNotEmpty)
              _filtros()
            else
              const SizedBox(height: 12),
            Expanded(child: _contenido()),
          ],
        ),
      ),
    );
  }
}

class _DetalleHerramienta extends StatelessWidget {
  final Herramienta herramienta;
  final ScrollController scroll;

  const _DetalleHerramienta({required this.herramienta, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final h = herramienta;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Center(
          child: ImagenHerramienta(
              assetPath: h.assetImagen, size: 200, borderRadius: 6),
        ),
        const SizedBox(height: 16),
        Text(
          '${h.categoriaNombre} / ${h.subcategoriaNombre}',
          style:
              const TextStyle(fontSize: 14, color: AppColores.textoSecundario),
        ),
        const SizedBox(height: 2),
        Text(h.nombre,
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w700, height: 1.15)),
        const SizedBox(height: 2),
        Text(h.marca,
            style: const TextStyle(
                fontSize: 16, color: AppColores.textoSecundario)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            InsigniaStock(stock: h.stock),
            InsigniaRiesgo(nivel: h.nivelRiesgo, etiqueta: h.nivelRiesgoLabel),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(dinero(h.precioDia, decimales: 2),
                style:
                    const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const Text(' MXN por día',
                style:
                    TextStyle(fontSize: 15, color: AppColores.textoSecundario)),
          ],
        ),
        const Divider(height: 28),
        FilaDato('Depósito en sucursal',
            '${dinero(h.depositoGarantia, decimales: 2)} MXN'),
        FilaDato('Potencia', h.potencia.isEmpty ? '—' : h.potencia),
        FilaDato('Alimentación',
            h.alimentacionLabel.isEmpty ? '—' : h.alimentacionLabel),
        FilaDato('Gama', h.gamaLabel.isEmpty ? '—' : h.gamaLabel),
        FilaDato('Stock', '${h.stock} unidad(es)'),
        if (h.eppRequerido.isNotEmpty)
          FilaDato('Equipo de protección', h.eppRequerido),
        if (h.descripcion.isNotEmpty) ...[
          const Divider(height: 28),
          Text(h.descripcion,
              style: const TextStyle(fontSize: 15.5, height: 1.45)),
        ],
        const SizedBox(height: 20),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
