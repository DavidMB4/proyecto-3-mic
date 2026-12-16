import 'package:flutter/material.dart';
import '../models/herramienta.dart';
import '../services/api_service.dart';
import '../widgets/imagen_herramienta.dart';

class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  List<Herramienta> _herramientas = [];
  List<Herramienta> _filtradas = [];
  bool _cargando = true;
  String _error = '';
  final TextEditingController _busquedaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _cargarCatalogo();
  }

  Future<void> _cargarCatalogo() async {
    setState(() {
      _cargando = true;
      _error = '';
    });
    try {
      final items = await ApiService.getCatalogo();
      setState(() {
        _herramientas = items;
        _filtrar(_busquedaController.text);
        _cargando = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  void _filtrar(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filtradas = _herramientas;
      } else {
        _filtradas = _herramientas
            .where((h) =>
                h.nombre.toLowerCase().contains(q) ||
                h.marca.toLowerCase().contains(q) ||
                h.categoriaNombre.toLowerCase().contains(q) ||
                h.subcategoriaNombre.toLowerCase().contains(q))
            .toList();
      }
    });
  }

  Color _colorRiesgo(String riesgo) {
    if (riesgo == 'alto') return Colors.red.shade700;
    if (riesgo == 'medio') return Colors.orange.shade800;
    return Colors.green.shade700;
  }

  void _mostrarDetalle(Herramienta h) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(h.nombre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: ImagenHerramienta(
                    assetPath: h.assetImagen,
                    size: 170,
                    borderRadius: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${h.categoriaNombre} · ${h.subcategoriaNombre}',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                const Divider(height: 20),
                _filaDetalle('Marca', h.marca),
                _filaDetalle('Gama', h.gamaLabel),
                _filaDetalle('Potencia', h.potencia),
                _filaDetalle('Alimentación', h.alimentacionLabel),
                _filaDetalle('Nivel de riesgo', h.nivelRiesgoLabel),
                _filaDetalle('Precio por día', '\$${h.precioDia.toStringAsFixed(2)} MXN'),
                _filaDetalle('Depósito sucursal', '\$${h.depositoGarantia.toStringAsFixed(2)} MXN'),
                _filaDetalle('Stock disponible', '${h.stock} unidad(es)'),
                _filaDetalle('EPP incluido', h.eppRequerido),
                if (h.descripcion.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(h.descripcion, style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _filaDetalle(String label, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text('$label:', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          Expanded(child: Text(valor, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _construirTarjeta(Herramienta h) {
    final sinStock = h.stock <= 0;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _mostrarDetalle(h),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ImagenHerramienta(
                assetPath: h.assetImagen,
                size: 68,
                borderRadius: 10,
                fallbackColor: sinStock ? Colors.red.shade700 : const Color(0xFFF96302),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${h.nombre} (${h.marca})',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${h.categoriaNombre} · ${h.subcategoriaNombre} | ${h.potencia}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      children: [
                        Text(
                          sinStock ? 'AGOTADA' : 'Stock: ${h.stock} uds',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: sinStock ? Colors.red.shade700 : Colors.green.shade700,
                          ),
                        ),
                        Text(
                          'Riesgo: ${h.nivelRiesgoLabel}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _colorRiesgo(h.nivelRiesgo),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '\$${h.precioDia.toStringAsFixed(0)}/día',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                  Text(
                    'Dep. \$${h.depositoGarantia.toStringAsFixed(0)}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SelectionArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _busquedaController,
                          onChanged: _filtrar,
                          decoration: InputDecoration(
                            hintText: 'Buscar herramienta, marca o subcategoría...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Recargar catálogo',
                        onPressed: _cargarCatalogo,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _cargando
                      ? const Center(child: CircularProgressIndicator())
                      : _error.isNotEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.wifi_off, size: 56, color: Colors.grey.shade600),
                                    const SizedBox(height: 16),
                                    Text(
                                      _error.replaceFirst('Exception: ', ''),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 15, color: Colors.grey.shade800),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton.icon(
                                      onPressed: _cargarCatalogo,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Reintentar'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _filtradas.isEmpty
                              ? const Center(child: Text('No se encontraron herramientas.'))
                              : LayoutBuilder(
                                  builder: (context, constraints) {
                                    final esAncho = constraints.maxWidth >= 720;
                                    if (!esAncho) {
                                      return ListView.separated(
                                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                                        itemCount: _filtradas.length,
                                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                                        itemBuilder: (_, i) => _construirTarjeta(_filtradas[i]),
                                      );
                                    }
                                    return GridView.builder(
                                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 12,
                                        mainAxisSpacing: 12,
                                        mainAxisExtent: 112,
                                      ),
                                      itemCount: _filtradas.length,
                                      itemBuilder: (_, i) => _construirTarjeta(_filtradas[i]),
                                    );
                                  },
                                ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
