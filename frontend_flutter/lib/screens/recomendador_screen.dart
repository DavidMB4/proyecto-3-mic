import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import '../models/recomendacion.dart';
import '../models/renta.dart';
import '../services/api_service.dart';
import '../widgets/imagen_herramienta.dart';

class RecomendadorScreen extends StatefulWidget {
  const RecomendadorScreen({super.key});

  @override
  State<RecomendadorScreen> createState() => _RecomendadorScreenState();
}

class _RecomendadorScreenState extends State<RecomendadorScreen> {
  static const List<Map<String, dynamic>> _categoriasFallback = [
    {
      'slug': 'construccion',
      'nombre': 'Construcción y Demolición',
      'subcategorias': [
        {'slug': 'perforacion', 'nombre': 'Taladros y Rotomartillos'},
        {'slug': 'demolicion', 'nombre': 'Demoledores'},
      ],
    },
    {
      'slug': 'carpinteria',
      'nombre': 'Carpintería',
      'subcategorias': [
        {'slug': 'corte', 'nombre': 'Sierras y Corte'},
        {'slug': 'lijado', 'nombre': 'Lijadoras'},
      ],
    },
    {
      'slug': 'jardineria',
      'nombre': 'Jardinería',
      'subcategorias': [
        {'slug': 'poda', 'nombre': 'Cortasetos y Poda'},
        {'slug': 'cesped', 'nombre': 'Podadoras y Desbrozadoras'},
      ],
    },
    {
      'slug': 'pintura',
      'nombre': 'Pintura y Acabados',
      'subcategorias': [
        {'slug': 'aplicacion', 'nombre': 'Pistolas y Compresores'},
        {'slug': 'preparacion', 'nombre': 'Preparación de Superficie'},
      ],
    },
  ];

  List<Map<String, dynamic>> _categorias = _categoriasFallback;
  String _categoria = 'construccion';
  String _subcategoria = 'perforacion';
  String _intensidad = 'medio';
  String _areaTrabajo = 'sin_corriente';
  int _duracionDias = 2;
  String _experiencia = 'intermedio';

  final TextEditingController _diasController = TextEditingController(text: '2');
  final TextEditingController _clienteController = TextEditingController();

  bool _cargando = false;
  Recomendacion? _recomendacion;
  Renta? _rentaRegistrada;
  ({Map<String, dynamic> datos, String clave})? _intento;
  String _error = '';
  String? _errorDias;
  String? _errorCliente;

  @override
  void initState() {
    super.initState();
    _cargarCategorias();
  }

  @override
  void dispose() {
    _diasController.dispose();
    _clienteController.dispose();
    super.dispose();
  }

  // Si se pierde la respuesta, confirmar los mismos datos reutiliza la clave.
  String _clavePara(Map<String, dynamic> datos) {
    final previo = _intento;
    if (previo != null && mapEquals(previo.datos, datos)) return previo.clave;
    final random = Random.secure();
    final clave = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    _intento = (datos: datos, clave: clave);
    return clave;
  }

  Future<void> _cargarCategorias() async {
    try {
      final cats = await ApiService.getCategorias();
      if (cats.isNotEmpty && mounted) {
        setState(() {
          _categorias = cats;
          if (!cats.any((cat) => cat['slug'] == _categoria)) {
            _categoria = cats.first['slug'] as String;
          }
          final subs = _subcategoriasActuales();
          if (subs.isNotEmpty && !subs.any((s) => s['slug'] == _subcategoria)) {
            _subcategoria = subs.first['slug'] as String;
            _recomendacion = null;
          }
        });
      }
    } catch (_) {
      // si aun no responde el server usa la lista de respaldo
    }
  }

  List<Map<String, dynamic>> _subcategoriasActuales() {
    final cat = _categorias.firstWhere(
      (c) => c['slug'] == _categoria,
      orElse: () => _categorias.first,
    );
    final subs = (cat['subcategorias'] as List?) ?? [];
    return subs.map((s) => Map<String, dynamic>.from(s as Map)).toList();
  }

  Future<void> _pedirRecomendacion() async {
    final textoDias = _diasController.text.trim();
    if (textoDias.isEmpty) {
      setState(() {
        _errorDias = 'Ingresa la cantidad de días';
        _cargando = false;
      });
      return;
    }

    final dias = int.tryParse(textoDias);
    if (dias == null || dias <= 0 || dias > 30) {
      setState(() {
        _errorDias = (dias != null && dias > 30)
            ? 'El máximo permitido son 30 días'
            : 'Debe ser al menos 1 día';
        _cargando = false;
      });
      return;
    }

    setState(() {
      _errorDias = null;
      _duracionDias = dias;
      _recomendacion = null;
      _cargando = true;
      _error = '';
      _rentaRegistrada = null;
    });

    try {
      final res = await ApiService.pedirRecomendacion({
        'categoria': _categoria,
        'subcategoria': _subcategoria,
        'intensidad': _intensidad,
        'area_trabajo': _areaTrabajo,
        'duracion_dias': _duracionDias,
        'experiencia_usuario': _experiencia,
      });
      if (!mounted) return;
      setState(() {
        _recomendacion = res;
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

  Future<void> _confirmarRenta() async {
    if (_cargando || _rentaRegistrada != null) return;
    if (_recomendacion == null || _recomendacion!.herramientaId == null) return;

    final nombre = _clienteController.text.trim();
    if (nombre.isEmpty) {
      setState(() => _errorCliente = 'Por favor escribe tu nombre completo');
      return;
    }

    setState(() {
      _errorCliente = null;
      _cargando = true;
      _error = '';
    });

    try {
      final datos = {
        'cliente_nombre': nombre,
        'herramienta_id': _recomendacion!.herramientaId,
        'duracion_dias': _duracionDias,
        'confianza_modelo': _recomendacion!.confianza,
        'corregido_por_reglas': _recomendacion!.corregidoPorReglas,
        'motivo_regla': _recomendacion!.motivo,
      };
      final renta = await ApiService.registrarRenta(
        datos,
        claveIdempotencia: _clavePara(datos),
      );

      if (!mounted) return;
      setState(() {
        _intento = null;
        _rentaRegistrada = renta;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SelectionArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: _rentaRegistrada != null
                  ? _construirVistaExitoRenta()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _construirFormularioTrabajo(),
                        const SizedBox(height: 16),
                        if (_cargando)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(16.0),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                        if (_error.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Text(
                              _error.replaceFirst('Exception: ', ''),
                              style: TextStyle(color: Colors.red.shade800),
                            ),
                          ),
                        if (_recomendacion != null) ...[
                          _construirTarjetaRecomendacion(),
                          const SizedBox(height: 16),
                          if (_recomendacion!.herramientaId != null && _recomendacion!.stock > 0)
                            _construirFormularioConfirmacion(),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirFormularioTrabajo() {
    final subcategorias = _subcategoriasActuales();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '1. Describe tu trabajo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _categoria,
              decoration: const InputDecoration(
                labelText: 'Categoría',
                border: OutlineInputBorder(),
              ),
              items: _categorias
                  .map((c) => DropdownMenuItem<String>(
                        value: c['slug'] as String,
                        child: Text(c['nombre'] as String),
                      ))
                  .toList(),
              onChanged: _cargando ? null : (val) {
                if (val == null) return;
                setState(() {
                  _categoria = val;
                  final nuevasSubs = _subcategoriasActuales();
                  if (nuevasSubs.isNotEmpty) {
                    _subcategoria = nuevasSubs.first['slug'] as String;
                  }
                  _recomendacion = null;
                });
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: subcategorias.isEmpty ? null : _subcategoria,
              decoration: const InputDecoration(
                labelText: 'Subcategoría (tipo de herramienta)',
                border: OutlineInputBorder(),
              ),
              items: subcategorias
                  .map((s) => DropdownMenuItem<String>(
                        value: s['slug'] as String,
                        child: Text(s['nombre'] as String),
                      ))
                  .toList(),
              onChanged: _cargando ? null : (val) {
                if (val != null) {
                  setState(() {
                    _subcategoria = val;
                    _recomendacion = null;
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _intensidad,
              decoration: const InputDecoration(
                labelText: 'Intensidad / carga del trabajo',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'ligero', child: Text('Ligero (arreglo puntual en casa)')),
                DropdownMenuItem(value: 'medio', child: Text('Medio (remodelación / uso moderado)')),
                DropdownMenuItem(value: 'pesado', child: Text('Pesado (obra ruda / uso continuo)')),
              ],
              onChanged: _cargando ? null : (val) => setState(() {
                _intensidad = val!;
                _recomendacion = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _areaTrabajo,
              decoration: const InputDecoration(
                labelText: 'Condición del lugar',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'interior_cerrado', child: Text('Interior cerrado (con enchufe, poca ventilación)')),
                DropdownMenuItem(value: 'exterior_abierto', child: Text('Exterior abierto (con enchufe y ventilación)')),
                DropdownMenuItem(value: 'sin_corriente', child: Text('Sin toma de corriente (altura / terreno abierto)')),
              ],
              onChanged: _cargando ? null : (val) => setState(() {
                _areaTrabajo = val!;
                _recomendacion = null;
              }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _diasController,
                    enabled: !_cargando,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Días de renta (1-30)',
                      border: const OutlineInputBorder(),
                      errorText: _errorDias,
                    ),
                    onChanged: (_) => setState(() {
                      _errorDias = null;
                      _recomendacion = null;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _experiencia,
                    decoration: const InputDecoration(
                      labelText: 'Tu experiencia',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'principiante', child: Text('Principiante')),
                      DropdownMenuItem(value: 'intermedio', child: Text('Intermedio')),
                      DropdownMenuItem(value: 'profesional', child: Text('Profesional')),
                    ],
                    onChanged: _cargando ? null : (val) => setState(() {
                      _experiencia = val!;
                      _recomendacion = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Consultar recomendación'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: const Color(0xFFF96302),
                  foregroundColor: Colors.white,
                ),
                onPressed: _cargando || subcategorias.isEmpty ? null : _pedirRecomendacion,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirTarjetaRecomendacion() {
    final rec = _recomendacion!;
    final sinStock = rec.herramientaId == null || rec.stock <= 0;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: sinStock
          ? Colors.red.shade50
          : (rec.corregidoPorReglas ? Colors.amber.shade50 : Colors.green.shade50),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sinStock
                      ? 'Sin stock en esta subcategoría'
                      : (rec.corregidoPorReglas
                          ? 'Ajustado por Seguridad / Stock'
                          : 'Sugerencia Directa de IA'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: sinStock
                        ? Colors.red.shade900
                        : (rec.corregidoPorReglas ? Colors.amber.shade900 : Colors.green.shade900),
                  ),
                ),
                Chip(
                  label: Text('${(rec.confianza * 100).toInt()}% confianza'),
                  backgroundColor: Colors.white,
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final infoPrincipal = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rec.eleccion,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    if (!sinStock) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${rec.marca} · ${rec.gama} · ${rec.potencia} · ${rec.alimentacion}',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade800, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Riesgo: ${rec.nivelRiesgo} | Stock: ${rec.stock} ud(s) | \$${rec.precioDia.toStringAsFixed(0)}/día | Depósito: \$${rec.depositoGarantia.toStringAsFixed(0)}',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'EPP requerido/incluido: ${rec.eppRequerido}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                );

                if (sinStock) return infoPrincipal;

                if (constraints.maxWidth >= 500) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ImagenHerramienta(assetPath: rec.assetImagen, size: 124, borderRadius: 12),
                      const SizedBox(width: 16),
                      Expanded(child: infoPrincipal),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: ImagenHerramienta(assetPath: rec.assetImagen, size: 140, borderRadius: 12),
                    ),
                    const SizedBox(height: 12),
                    infoPrincipal,
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(rec.motivo, style: const TextStyle(fontSize: 14)),
            if (rec.corregidoPorReglas && rec.preferidoPorModelo.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '(El modelo originalmente prefirió: ${rec.preferidoPorModelo})',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontStyle: FontStyle.italic),
              ),
            ],
            const Divider(height: 24),
            const Text(
              'Ranking de alternativas en esta subcategoría:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 6),
            ...rec.ranking.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      if (item.herramientaId > 0) ...[
                        ImagenHerramienta(assetPath: item.assetImagen, size: 34, borderRadius: 6),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Text(
                          '${item.opcion} (Stock: ${item.stock}, \$${item.precioDia.toStringAsFixed(0)}/d)',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        '${(item.confianza * 100).toInt()}%',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _construirFormularioConfirmacion() {
    final rec = _recomendacion!;
    final totalEstimado = rec.precioDia * _duracionDias;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '2. Confirmar apartado para recoger en sucursal',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Total $_duracionDias día(s): \$${totalEstimado.toStringAsFixed(2)} MXN + Depósito reembolsable en sucursal: \$${rec.depositoGarantia.toStringAsFixed(2)} MXN',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _clienteController,
              enabled: !_cargando,
              decoration: InputDecoration(
                labelText: 'Tu nombre completo',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person),
                errorText: _errorCliente,
              ),
              onChanged: (_) {
                if (_errorCliente != null) setState(() => _errorCliente = null);
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _cargando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.shopping_bag_outlined),
                label: Text(_cargando ? 'Apartando herramienta...' : 'Confirmar apartado'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: const Color(0xFFF96302),
                  foregroundColor: Colors.white,
                ),
                onPressed: (_cargando || _rentaRegistrada != null) ? null : _confirmarRenta,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirVistaExitoRenta() {
    final renta = _rentaRegistrada!;
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.green.shade700),
            const SizedBox(height: 12),
            const Text(
              '¡Apartado Confirmado!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Presenta este folio en sucursal para pagar y recoger tu equipo:',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: Column(
                children: [
                  const Text('FOLIO DE APARTADO', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 4),
                  SelectableText(
                    renta.codigoFolio,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFF96302),
                    ),
                  ),
                  Text('Registro #${renta.folio}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  const SizedBox(height: 12),
                  ImagenHerramienta(assetPath: renta.assetImagen, size: 96, borderRadius: 10),
                  const Divider(height: 24),
                  _filaDetalleTicket('Cliente:', renta.cliente),
                  const SizedBox(height: 8),
                  _filaDetalleTicket('Herramienta:', '${renta.herramienta} (${renta.marca})'),
                  const SizedBox(height: 8),
                  _filaDetalleTicket('EPP incluido:', renta.eppRequerido),
                  const SizedBox(height: 8),
                  _filaDetalleTicket('Duración:', '${renta.duracionDias} día(s)'),
                  const SizedBox(height: 8),
                  _filaDetalleTicket('Depósito sucursal:', '\$${renta.depositoGarantia.toStringAsFixed(2)} MXN'),
                  const SizedBox(height: 8),
                  _filaDetalleTicket('Estado:', renta.estado, esEstado: true),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total renta:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(
                        '\$${renta.costoTotal.toStringAsFixed(2)} MXN',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.blue),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Hacer otra consulta / apartado'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: const Color(0xFFF96302),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  setState(() {
                    _rentaRegistrada = null;
                    _recomendacion = null;
                    _clienteController.clear();
                    _error = '';
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filaDetalleTicket(String label, String valor, {bool esEstado = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w500)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            valor,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: esEstado ? Colors.green.shade700 : Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}
