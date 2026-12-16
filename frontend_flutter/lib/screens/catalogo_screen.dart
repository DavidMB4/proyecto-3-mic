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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                hintText: 'Buscar herramienta, marca o tipo…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busquedaController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(_busquedaController.clear),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide: const BorderSide(color: AppColores.borde),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide: const BorderSide(color: AppColores.borde),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide:
                      const BorderSide(color: AppColores.naranja, width: 1.6),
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
                shape: BoxShape.circle,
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
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        children: [
          _chip('Todas', _categoria == null,
              () => setState(() => _categoria = null)),
          for (final c in categorias)
            _chip(c, _categoria == c, () => setState(() => _categoria = c),
                icono: iconoCategoria(c)),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: FilterChip(
              label: const Text('Solo disponibles'),
              selected: _soloDisponibles,
              showCheckmark: false,
              avatar: Icon(
                Icons.inventory_2_outlined,
                size: 16,
                color: _soloDisponibles ? Colors.white : AppColores.exito,
              ),
              onSelected: (v) => setState(() => _soloDisponibles = v),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String texto, bool activo, VoidCallback onTap,
      {IconData? icono}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(texto),
        selected: activo,
        showCheckmark: false,
        avatar: icono == null
            ? null
            : Icon(icono,
                size: 16,
                color: activo ? Colors.white : AppColores.textoSecundario),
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
                  size: 96,
                  borderRadius: 14,
                  fallbackColor:
                      sinStock ? AppColores.peligro : AppColores.naranja,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.subcategoriaNombre.isEmpty
                          ? h.categoriaNombre
                          : h.subcategoriaNombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColores.naranja,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      h.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          height: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [h.marca, h.potencia]
                          .where((s) => s.isNotEmpty)
                          .join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColores.textoSecundario, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        InsigniaStock(stock: h.stock),
                        InsigniaRiesgo(
                            nivel: h.nivelRiesgo, etiqueta: h.nivelRiesgoLabel),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          dinero(h.precioDia),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w900),
                        ),
                        const Text(
                          ' /día',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: AppColores.textoSecundario),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Depósito ${dinero(h.depositoGarantia)}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5,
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
        icono: Icons.wifi_off,
        titulo: 'No pudimos cargar el catálogo',
        mensaje: _error.replaceFirst('Exception: ', ''),
        accion: 'Reintentar',
        onAccion: _cargarCatalogo,
      );
    }
    final lista = _filtradas;
    if (lista.isEmpty) {
      return const EstadoVacio(
        icono: Icons.search_off,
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
                      fontSize: 13, color: AppColores.textoSecundario),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: columnas == 1
                  ? SliverList.separated(
                      itemCount: lista.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _construirTarjeta(lista[i]),
                    )
                  : SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columnas,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        mainAxisExtent: 176,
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
              assetPath: h.assetImagen, size: 200, borderRadius: 20),
        ),
        const SizedBox(height: 16),
        Text(
          '${h.categoriaNombre} · ${h.subcategoriaNombre}',
          style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColores.naranja),
        ),
        const SizedBox(height: 4),
        Text(h.nombre,
            style: const TextStyle(
                fontSize: 22, fontWeight: FontWeight.w900, height: 1.15)),
        const SizedBox(height: 4),
        Text(h.marca,
            style: const TextStyle(
                fontSize: 14, color: AppColores.textoSecundario)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            InsigniaStock(stock: h.stock),
            InsigniaRiesgo(nivel: h.nivelRiesgo, etiqueta: h.nivelRiesgoLabel),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColores.fondo,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Precio por día',
                        style: TextStyle(
                            fontSize: 12, color: AppColores.textoSecundario)),
                    Text(
                      '${dinero(h.precioDia, decimales: 2)} MXN',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Depósito en sucursal',
                        style: TextStyle(
                            fontSize: 12, color: AppColores.textoSecundario)),
                    Text(
                      '${dinero(h.depositoGarantia, decimales: 2)} MXN',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _Especificacion(Icons.bolt_outlined, 'Potencia', h.potencia),
            _Especificacion(
                Icons.power_outlined, 'Alimentación', h.alimentacionLabel),
            _Especificacion(
                Icons.workspace_premium_outlined, 'Gama', h.gamaLabel),
            _Especificacion(
                Icons.inventory_2_outlined, 'Stock', '${h.stock} unidad(es)'),
          ],
        ),
        if (h.eppRequerido.isNotEmpty) ...[
          const SizedBox(height: 16),
          Aviso(
            texto: 'Equipo de protección incluido: ${h.eppRequerido}',
            color: AppColores.alerta,
            fondo: AppColores.alertaSuave,
            icono: Icons.health_and_safety_outlined,
          ),
        ],
        if (h.descripcion.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Descripción',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Text(h.descripcion,
              style: const TextStyle(
                  fontSize: 14, height: 1.45, color: AppColores.texto)),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

class _Especificacion extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;
  const _Especificacion(this.icono, this.etiqueta, this.valor);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColores.borde),
      ),
      child: Row(
        children: [
          Icon(icono, size: 20, color: AppColores.textoSecundario),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(etiqueta,
                    style: const TextStyle(
                        fontSize: 11, color: AppColores.textoSecundario)),
                Text(
                  valor.isEmpty ? '—' : valor,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
