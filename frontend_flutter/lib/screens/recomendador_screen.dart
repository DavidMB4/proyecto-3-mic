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
              titulo: '1. ¿Qué trabajo vas a hacer?',
              subtitulo:
                  'Con estos datos el modelo elige qué herramienta rentarte.',
            ),
            const SizedBox(height: 20),
            const EtiquetaCampo('Categoría'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categorias.map((c) {
                final slug = c['slug'] as String;
                return ChoiceChip(
                  label: Text(c['nombre'] as String),
                  selected: slug == _categoria,
                  showCheckmark: false,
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
                ('ligero', 'Ligero', 'un arreglo puntual en casa'),
                ('medio', 'Medio', 'remodelación o uso moderado'),
                ('pesado', 'Pesado', 'obra ruda o uso continuo'),
              ],
            ),
            const SizedBox(height: 12),
            const EtiquetaCampo('Lugar de trabajo'),
            ..._opciones(
              valor: _areaTrabajo,
              alCambiar: (v) => _areaTrabajo = v,
              opciones: const [
                (
                  'interior_cerrado',
                  'Interior cerrado',
                  'con enchufe y poca ventilación'
                ),
                (
                  'exterior_abierto',
                  'Exterior abierto',
                  'con enchufe y buena ventilación'
                ),
                (
                  'sin_corriente',
                  'Sin toma de corriente',
                  'en altura o terreno abierto'
                ),
              ],
            ),
            const SizedBox(height: 12),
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
            FilledButton(
              onPressed: _cargando || subcategorias.isEmpty
                  ? null
                  : _pedirRecomendacion,
              child: const Text('Consultar recomendación'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _opciones({
    required String valor,
    required void Function(String) alCambiar,
    required List<(String, String, String)> opciones,
  }) {
    return [
      for (final (clave, titulo, descripcion) in opciones)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: TarjetaOpcion(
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
    Widget boton(IconData icono, int delta, String tip) => IconButton.outlined(
          tooltip: tip,
          onPressed: _cargando ? null : () => _cambiarDias(delta),
          icon: Icon(icono, size: 18),
          style: IconButton.styleFrom(
            foregroundColor: AppColores.texto,
            side: const BorderSide(color: AppColores.borde),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            minimumSize: const Size(48, 50),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const EtiquetaCampo('Días de renta'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            boton(Icons.remove, -1, 'Un día menos'),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _diasController,
                enabled: !_cargando,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
            boton(Icons.add, 1, 'Un día más'),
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
    final confianza = '${(rec.confianza * 100).toInt()} %';

    final detalles = <String>[
      rec.marca,
      rec.gama,
      rec.potencia,
      rec.alimentacion
    ].where((s) => s.isNotEmpty).toList();

    return Card(
      key: _claveResultado,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sinStock ? 'No hay stock en este tipo' : 'Recomendación',
              style: const TextStyle(
                  fontSize: 15, color: AppColores.textoSecundario),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!sinStock) ...[
                  ImagenHerramienta(
                      assetPath: rec.assetImagen, size: 104, borderRadius: 6),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rec.eleccion,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            height: 1.15),
                      ),
                      if (!sinStock && detalles.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          detalles.join(' · '),
                          style: const TextStyle(
                              fontSize: 14.5,
                              color: AppColores.textoSecundario),
                        ),
                      ],
                      if (!sinStock) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 16,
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
            if (!sinStock) ...[
              const SizedBox(height: 16),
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
            const Divider(height: 28),
            FilaDato('Confianza del modelo', confianza),
            if (rec.corregidoPorReglas)
              FilaDato(
                'Ajustado por reglas',
                rec.preferidoPorModelo.isNotEmpty
                    ? 'Sí (prefería ${rec.preferidoPorModelo})'
                    : 'Sí',
                colorValor: AppColores.alerta,
              ),
            if (rec.eppRequerido.isNotEmpty)
              FilaDato('Equipo de protección', rec.eppRequerido),
            if (rec.motivo.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                rec.motivo,
                style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.4,
                    color: AppColores.textoSecundario),
              ),
            ],
            if (rec.ranking.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Otras opciones que evaluó',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
              ),
              const SizedBox(height: 4),
              ...rec.ranking.map(_filaRanking),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filaRanking(ElementoRanking item) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColores.borde)),
      ),
      child: Row(
        children: [
          if (item.herramientaId > 0) ...[
            ImagenHerramienta(
                assetPath: item.assetImagen, size: 40, borderRadius: 4),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.opcion,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w500),
                ),
                Text(
                  '${item.stock <= 0 ? 'Agotada' : '${item.stock} en stock'} · ${dinero(item.precioDia)}/día',
                  style: const TextStyle(
                      fontSize: 13.5, color: AppColores.textoSecundario),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${(item.confianza * 100).toInt()} %',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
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
              titulo: '2. Aparta y recoge en sucursal',
              subtitulo:
                  'Pagas al recoger. El depósito se te devuelve al regresar el equipo.',
            ),
            const SizedBox(height: 12),
            FilaDato(
              '${dinero(rec.precioDia, decimales: 2)} × $_duracionDias día(s)',
              '${dinero(totalEstimado, decimales: 2)} MXN',
            ),
            FilaDato('Depósito reembolsable',
                '${dinero(rec.depositoGarantia, decimales: 2)} MXN'),
            const Divider(height: 14),
            FilaDato(
              'Pagas en sucursal',
              '${dinero(totalEstimado + rec.depositoGarantia, decimales: 2)} MXN',
              resaltado: true,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _clienteController,
              enabled: !_cargando,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Tu nombre completo',
                errorText: _errorCliente,
              ),
              onChanged: (_) {
                if (_errorCliente != null) {
                  setState(() => _errorCliente = null);
                }
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (_cargando || _rentaRegistrada != null)
                  ? null
                  : _confirmarRenta,
              child: Text(_cargando
                  ? 'Apartando herramienta...'
                  : 'Confirmar apartado'),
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
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.check, color: AppColores.exito, size: 22),
                    SizedBox(width: 6),
                    Text(
                      '¡Apartado Confirmado!',
                      style:
                          TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Presenta este folio en sucursal para pagar y recoger tu equipo.',
                  style: TextStyle(
                      fontSize: 15, color: AppColores.textoSecundario),
                ),
                const LineaPunteada(),
                const Text('Folio',
                    style: TextStyle(
                        fontSize: 14, color: AppColores.textoSecundario)),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          renta.codigoFolio,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copiar folio',
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: renta.codigoFolio));
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          const SnackBar(content: Text('Folio copiado')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                    ),
                  ],
                ),
                Text('Registro #${renta.folio} · ${renta.estado}',
                    style: const TextStyle(
                        fontSize: 14, color: AppColores.textoSecundario)),
                const LineaPunteada(),
                Row(
                  children: [
                    ImagenHerramienta(
                        assetPath: renta.assetImagen,
                        size: 56,
                        borderRadius: 4),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        renta.marca.isEmpty
                            ? renta.herramienta
                            : '${renta.herramienta} (${renta.marca})',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilaDato('Cliente', renta.cliente),
                FilaDato('Duración', '${renta.duracionDias} día(s)'),
                if (renta.eppRequerido.isNotEmpty)
                  FilaDato('EPP incluido', renta.eppRequerido),
                FilaDato('Depósito en sucursal',
                    '${dinero(renta.depositoGarantia, decimales: 2)} MXN'),
                const LineaPunteada(),
                FilaDato(
                  'Total renta',
                  '${dinero(renta.costoTotal, decimales: 2)} MXN',
                  resaltado: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'En sucursal: muestra el folio y una identificación oficial, paga la renta y deja el depósito. '
            'Te lo regresamos cuando devuelvas el equipo.',
            style: TextStyle(
                fontSize: 14.5, height: 1.4, color: AppColores.textoSecundario),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () {
            setState(() {
              _rentaRegistrada = null;
              _recomendacion = null;
              _clienteController.clear();
              _error = '';
            });
          },
          child: const Text('Hacer otra consulta / apartado'),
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
                  fontSize: 13.5, color: AppColores.textoSecundario)),
          Text(valor,
              style:
                  const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _TarjetaCargando extends StatelessWidget {
  const _TarjetaCargando();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4)),
      ),
    );
  }
}
