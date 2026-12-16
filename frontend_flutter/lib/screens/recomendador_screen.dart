import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/recomendacion.dart';
import '../models/renta.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/imagen_herramienta.dart';
import '../widgets/ui.dart';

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

  final TextEditingController _diasController =
      TextEditingController(text: '2');
  final TextEditingController _clienteController = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _claveResultado = GlobalKey();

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
    _scroll.dispose();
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
      _mostrarResultado();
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
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  // Lleva la vista a la tarjeta de resultado para que no quede debajo del formulario.
  void _mostrarResultado() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _claveResultado.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _cambiarDias(int delta) {
    final actual = int.tryParse(_diasController.text.trim()) ?? _duracionDias;
    final nuevo = (actual + delta).clamp(1, 30);
    setState(() {
      _diasController.text = '$nuevo';
      _errorDias = null;
      _recomendacion = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: _rentaRegistrada != null
                ? _construirVistaExitoRenta()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _construirFormularioTrabajo(),
                      const SizedBox(height: 16),
                      if (_cargando && _recomendacion == null)
                        const _TarjetaCargando(),
                      if (_error.isNotEmpty) ...[
                        Aviso.error(_error.replaceFirst('Exception: ', '')),
                        const SizedBox(height: 16),
                      ],
                      if (_recomendacion != null) ...[
                        _construirTarjetaRecomendacion(),
                        const SizedBox(height: 16),
                        if (_recomendacion!.herramientaId != null &&
                            _recomendacion!.stock > 0)
                          _construirFormularioConfirmacion(),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _construirFormularioTrabajo() {
    final subcategorias = _subcategoriasActuales();
    final bloqueado = _cargando;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TituloSeccion(
              paso: 'Paso 1 de 2',
              titulo: '¿Qué trabajo vas a hacer?',
              subtitulo:
                  'Cuéntanos del trabajo y la IA elige la herramienta adecuada.',
            ),
            const SizedBox(height: 20),
            const EtiquetaCampo('Categoría'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categorias.map((c) {
                final slug = c['slug'] as String;
                final activa = slug == _categoria;
                return ChoiceChip(
                  label: Text(c['nombre'] as String),
                  selected: activa,
                  showCheckmark: false,
                  avatar: Icon(
                    iconoCategoria(slug),
                    size: 17,
                    color: activa ? Colors.white : AppColores.textoSecundario,
                  ),
                  onSelected: bloqueado
                      ? null
                      : (_) => setState(() {
                            _categoria = slug;
                            final nuevasSubs = _subcategoriasActuales();
                            if (nuevasSubs.isNotEmpty) {
                              _subcategoria =
                                  nuevasSubs.first['slug'] as String;
                            }
                            _recomendacion = null;
                          }),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            const EtiquetaCampo('Tipo de herramienta'),
            if (subcategorias.isEmpty)
              const Text('No hay subcategorías para esta categoría.',
                  style: TextStyle(color: AppColores.textoSecundario))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: subcategorias.map((s) {
                  final slug = s['slug'] as String;
                  return ChoiceChip(
                    label: Text(s['nombre'] as String),
                    selected: slug == _subcategoria,
                    showCheckmark: false,
                    onSelected: bloqueado
                        ? null
                        : (_) => setState(() {
                              _subcategoria = slug;
                              _recomendacion = null;
                            }),
                  );
                }).toList(),
              ),
            const SizedBox(height: 18),
            const EtiquetaCampo('Intensidad del trabajo'),
            ..._opciones(
              valor: _intensidad,
              alCambiar: (v) => _intensidad = v,
              opciones: const [
                (
                  'ligero',
                  Icons.home_repair_service_outlined,
                  'Ligero',
                  'Arreglo puntual en casa'
                ),
                (
                  'medio',
                  Icons.handyman_outlined,
                  'Medio',
                  'Remodelación o uso moderado'
                ),
                (
                  'pesado',
                  Icons.construction,
                  'Pesado',
                  'Obra ruda o uso continuo'
                ),
              ],
            ),
            const SizedBox(height: 10),
            const EtiquetaCampo('¿Dónde vas a trabajar?'),
            ..._opciones(
              valor: _areaTrabajo,
              alCambiar: (v) => _areaTrabajo = v,
              opciones: const [
                (
                  'interior_cerrado',
                  Icons.meeting_room_outlined,
                  'Interior cerrado',
                  'Con enchufe y poca ventilación'
                ),
                (
                  'exterior_abierto',
                  Icons.wb_sunny_outlined,
                  'Exterior abierto',
                  'Con enchufe y buena ventilación'
                ),
                (
                  'sin_corriente',
                  Icons.power_off_outlined,
                  'Sin toma de corriente',
                  'En altura o terreno abierto'
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final dias = _campoDias();
                final experiencia = _campoExperiencia();
                if (constraints.maxWidth < 520) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [dias, const SizedBox(height: 18), experiencia],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 200, child: dias),
                    const SizedBox(width: 20),
                    Expanded(child: experiencia),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Consultar recomendación'),
              onPressed: _cargando || subcategorias.isEmpty
                  ? null
                  : _pedirRecomendacion,
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _opciones({
    required String valor,
    required void Function(String) alCambiar,
    required List<(String, IconData, String, String)> opciones,
  }) {
    return [
      for (final (clave, icono, titulo, descripcion) in opciones)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TarjetaOpcion(
            icono: icono,
            titulo: titulo,
            descripcion: descripcion,
            seleccionada: valor == clave,
            onTap: _cargando
                ? null
                : () => setState(() {
                      alCambiar(clave);
                      _recomendacion = null;
                    }),
          ),
        ),
    ];
  }

  Widget _campoDias() {
    Widget boton(IconData icono, int delta, String tip) =>
        IconButton.filledTonal(
          tooltip: tip,
          onPressed: _cargando ? null : () => _cambiarDias(delta),
          icon: Icon(icono, size: 18),
          style: IconButton.styleFrom(
            backgroundColor: AppColores.fondo,
            foregroundColor: AppColores.texto,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EtiquetaCampo('Días de renta'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: boton(Icons.remove, -1, 'Un día menos')),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _diasController,
                enabled: !_cargando,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  hintText: '1-30',
                  errorText: _errorDias,
                  errorMaxLines: 2,
                ),
                onChanged: (_) => setState(() {
                  _errorDias = null;
                  _recomendacion = null;
                }),
              ),
            ),
            const SizedBox(width: 6),
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: boton(Icons.add, 1, 'Un día más')),
          ],
        ),
      ],
    );
  }

  Widget _campoExperiencia() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EtiquetaCampo('Tu experiencia'),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppColores.texto,
              selectedForegroundColor: Colors.white,
              side: const BorderSide(color: AppColores.borde),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            segments: const [
              ButtonSegment(value: 'principiante', label: Text('Principiante')),
              ButtonSegment(value: 'intermedio', label: Text('Intermedio')),
              ButtonSegment(value: 'profesional', label: Text('Profesional')),
            ],
            selected: {_experiencia},
            onSelectionChanged: _cargando
                ? null
                : (s) => setState(() {
                      _experiencia = s.first;
                      _recomendacion = null;
                    }),
          ),
        ),
      ],
    );
  }

  Widget _construirTarjetaRecomendacion() {
    final rec = _recomendacion!;
    final sinStock = rec.herramientaId == null || rec.stock <= 0;

    final (String etiqueta, IconData icono, Color color, Color fondo) = sinStock
        ? (
            'Sin stock en esta subcategoría',
            Icons.block,
            AppColores.peligro,
            AppColores.peligroSuave
          )
        : rec.corregidoPorReglas
            ? (
                'Ajustado por seguridad / stock',
                Icons.shield_outlined,
                AppColores.alerta,
                AppColores.alertaSuave
              )
            : (
                'Sugerencia directa de la IA',
                Icons.auto_awesome,
                AppColores.exito,
                AppColores.exitoSuave
              );

    final detalles = <String>[
      rec.marca,
      rec.gama,
      rec.potencia,
      rec.alimentacion
    ].where((s) => s.isNotEmpty).toList();

    return Card(
      key: _claveResultado,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: fondo,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Icon(icono, size: 18, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(etiqueta,
                      style:
                          TextStyle(fontWeight: FontWeight.w800, color: color)),
                ),
                Text(
                  '${(rec.confianza * 100).toInt()}% confianza',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: color),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!sinStock) ...[
                      ImagenHerramienta(
                          assetPath: rec.assetImagen,
                          size: 112,
                          borderRadius: 16),
                      const SizedBox(width: 16),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TE RECOMENDAMOS',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: AppColores.textoSecundario,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rec.eleccion,
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                height: 1.15),
                          ),
                          if (!sinStock && detalles.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              detalles.join(' · '),
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColores.textoSecundario),
                            ),
                          ],
                          if (!sinStock) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                InsigniaStock(stock: rec.stock),
                                if (rec.nivelRiesgo.isNotEmpty)
                                  InsigniaRiesgo(nivel: rec.nivelRiesgo),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: rec.confianza.clamp(0.0, 1.0),
                    minHeight: 6,
                    color: color,
                    backgroundColor: AppColores.fondo,
                  ),
                ),
                if (!sinStock) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Cifra(etiqueta: 'Por día', valor: dinero(rec.precioDia)),
                      _Cifra(
                          etiqueta: 'Depósito',
                          valor: dinero(rec.depositoGarantia)),
                      _Cifra(
                          etiqueta: 'Por $_duracionDias día(s)',
                          valor: dinero(rec.precioDia * _duracionDias)),
                    ],
                  ),
                ],
                if (rec.eppRequerido.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Aviso(
                    texto: 'EPP requerido / incluido: ${rec.eppRequerido}',
                    color: AppColores.alerta,
                    fondo: AppColores.alertaSuave,
                    icono: Icons.health_and_safety_outlined,
                  ),
                ],
                if (rec.motivo.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Aviso.info(rec.motivo),
                ],
                if (rec.corregidoPorReglas &&
                    rec.preferidoPorModelo.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'El modelo prefería originalmente: ${rec.preferidoPorModelo}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColores.textoSecundario,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (rec.ranking.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Otras opciones que consideró la IA',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ...rec.ranking.map(_filaRanking),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaRanking(ElementoRanking item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          if (item.herramientaId > 0) ...[
            ImagenHerramienta(
                assetPath: item.assetImagen, size: 40, borderRadius: 10),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.opcion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${(item.confianza * 100).toInt()}%',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: item.confianza.clamp(0.0, 1.0),
                    minHeight: 4,
                    color: AppColores.naranja,
                    backgroundColor: AppColores.fondo,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.stock <= 0 ? 'Agotada' : '${item.stock} en stock'} · ${dinero(item.precioDia)}/día',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColores.textoSecundario),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFormularioConfirmacion() {
    final rec = _recomendacion!;
    final totalEstimado = rec.precioDia * _duracionDias;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloSeccion(
              paso: 'Paso 2 de 2',
              titulo: 'Aparta y recoge en sucursal',
              subtitulo:
                  'Pagas al recoger. El depósito se te devuelve al regresar el equipo.',
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColores.fondo,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  FilaDato(
                    '${dinero(rec.precioDia, decimales: 2)} × $_duracionDias día(s)',
                    '${dinero(totalEstimado, decimales: 2)} MXN',
                  ),
                  FilaDato('Depósito reembolsable',
                      '${dinero(rec.depositoGarantia, decimales: 2)} MXN'),
                  const Divider(height: 12),
                  FilaDato(
                    'Pagas en sucursal',
                    '${dinero(totalEstimado + rec.depositoGarantia, decimales: 2)} MXN',
                    resaltado: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _clienteController,
              enabled: !_cargando,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Tu nombre completo',
                prefixIcon: const Icon(Icons.person_outline),
                errorText: _errorCliente,
              ),
              onChanged: (_) {
                if (_errorCliente != null) setState(() => _errorCliente = null);
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: _cargando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.shopping_bag_outlined),
              label: Text(_cargando
                  ? 'Apartando herramienta...'
                  : 'Confirmar apartado'),
              onPressed: (_cargando || _rentaRegistrada != null)
                  ? null
                  : _confirmarRenta,
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirVistaExitoRenta() {
    final renta = _rentaRegistrada!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
                color: AppColores.exitoSuave, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded,
                size: 44, color: AppColores.exito),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '¡Apartado Confirmado!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          'Presenta este folio en sucursal para pagar y recoger tu equipo.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColores.textoSecundario),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColores.naranjaSuave,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'FOLIO DE APARTADO',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w700,
                                color: AppColores.textoSecundario,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              renta.codigoFolio,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                color: AppColores.naranja,
                              ),
                            ),
                            Text(
                              'Registro #${renta.folio}',
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColores.textoSecundario),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar folio',
                        icon: const Icon(Icons.copy_rounded),
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: renta.codigoFolio));
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(content: Text('Folio copiado')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    ImagenHerramienta(
                        assetPath: renta.assetImagen,
                        size: 64,
                        borderRadius: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            renta.herramienta,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          if (renta.marca.isNotEmpty)
                            Text(renta.marca,
                                style: const TextStyle(
                                    color: AppColores.textoSecundario)),
                        ],
                      ),
                    ),
                    Insignia(
                      texto: renta.estado,
                      color: AppColores.exito,
                      fondo: AppColores.exitoSuave,
                    ),
                  ],
                ),
                const Divider(height: 28),
                FilaDato('Cliente', renta.cliente),
                FilaDato('Duración', '${renta.duracionDias} día(s)'),
                if (renta.eppRequerido.isNotEmpty)
                  FilaDato('EPP incluido', renta.eppRequerido),
                FilaDato('Depósito en sucursal',
                    '${dinero(renta.depositoGarantia, decimales: 2)} MXN'),
                const Divider(height: 20),
                FilaDato(
                  'Total renta',
                  '${dinero(renta.costoTotal, decimales: 2)} MXN',
                  resaltado: true,
                  colorValor: AppColores.naranja,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Próximos pasos',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                SizedBox(height: 10),
                _Paso(
                    numero: 1,
                    texto:
                        'Ve a sucursal con tu folio y una identificación oficial.'),
                _Paso(
                    numero: 2,
                    texto: 'Paga la renta y deja el depósito reembolsable.'),
                _Paso(
                    numero: 3,
                    texto: 'Al devolver el equipo te regresamos el depósito.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('Hacer otra consulta / apartado'),
          onPressed: () {
            setState(() {
              _rentaRegistrada = null;
              _recomendacion = null;
              _clienteController.clear();
              _error = '';
            });
          },
        ),
      ],
    );
  }
}

class _Cifra extends StatelessWidget {
  final String etiqueta;
  final String valor;
  const _Cifra({required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(etiqueta,
              style: const TextStyle(
                  fontSize: 11.5, color: AppColores.textoSecundario)),
          const SizedBox(height: 2),
          Text(valor,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final int numero;
  final String texto;
  const _Paso({required this.numero, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColores.texto, shape: BoxShape.circle),
            child: Text(
              '$numero',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
              child: Text(texto,
                  style: const TextStyle(fontSize: 13.5, height: 1.4))),
        ],
      ),
    );
  }
}

class _TarjetaCargando extends StatelessWidget {
  const _TarjetaCargando();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Row(
          children: [
            SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4)),
            SizedBox(width: 14),
            Expanded(
              child: Text(
                'Analizando tu trabajo y revisando inventario…',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
