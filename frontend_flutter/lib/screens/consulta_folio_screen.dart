import 'package:flutter/material.dart';
import '../models/renta.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/imagen_herramienta.dart';
import '../widgets/ui.dart';

class ConsultaFolioScreen extends StatefulWidget {
  const ConsultaFolioScreen({super.key});

  @override
  State<ConsultaFolioScreen> createState() => _ConsultaFolioScreenState();
}

class _ConsultaFolioScreenState extends State<ConsultaFolioScreen> {
  final TextEditingController _folioController = TextEditingController();
  bool _cargando = false;
  Renta? _renta;
  String _error = '';
  String _aviso = '';

  Future<void> _buscarFolio() async {
    final folioText = _folioController.text.trim();
    if (folioText.isEmpty) {
      setState(() => _error =
          'Por favor ingresa un número de folio o código para buscar.');
      return;
    }

    setState(() {
      _cargando = true;
      _error = '';
      _aviso = '';
      _renta = null;
    });

    try {
      final res = await ApiService.consultarFolio(folioText);
      if (!mounted) return;
      setState(() {
        _renta = res;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _cargando = false;
      });
    }
  }

  Future<void> _registrarDevolucion() async {
    if (_renta == null || _cargando) return;
    setState(() {
      _cargando = true;
      _error = '';
      _aviso = '';
    });
    try {
      final actualizada = await ApiService.devolverRenta(_renta!.codigoFolio);
      if (!mounted) return;
      setState(() {
        _renta = actualizada;
        _aviso =
            'Devolución registrada. El inventario de "${actualizada.herramienta}" aumentó +1.';
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _cargando = false;
      });
    }
  }

  @override
  void dispose() {
    _folioController.dispose();
    super.dispose();
  }

  bool get _devuelta => _renta?.estado == 'Devuelto';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tarjetaBusqueda(),
                if (_cargando && _renta == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_error.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Aviso.error(_error.replaceFirst('Exception: ', '')),
                ],
                if (_aviso.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Aviso.exito(_aviso),
                ],
                if (_renta != null) ...[
                  const SizedBox(height: 16),
                  _tarjetaRenta(_renta!),
                ],
                if (_renta == null && !_cargando && _error.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: EstadoVacio(
                      titulo: 'Aún no has buscado ningún folio',
                      mensaje:
                          'Escribe el folio que te dimos al apartar para ver su estado o registrar la devolución.',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tarjetaBusqueda() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TituloSeccion(
              titulo: 'Buscar folio',
              subtitulo: 'Usa el código completo o el número de registro.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _folioController,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _cargando ? null : _buscarFolio(),
              decoration: const InputDecoration(
                labelText: 'Código de folio',
                hintText: 'Ej. PER-202612-0001',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _cargando ? null : _buscarFolio,
              child: const Text('Buscar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaRenta(Renta r) {
    final devuelta = _devuelta;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.codigoFolio,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5),
                      ),
                      Text(
                        'Registro #${r.folio}${r.fechaCreacion.isNotEmpty ? ' · ${_fecha(r.fechaCreacion)}' : ''}',
                        style: const TextStyle(
                            fontSize: 14, color: AppColores.textoSecundario),
                      ),
                    ],
                  ),
                ),
                Estado(r.estado,
                    color: devuelta ? AppColores.info : AppColores.exito),
              ],
            ),
            const SizedBox(height: 16),
            _LineaTiempo(devuelta: devuelta),
            const SizedBox(height: 16),
            if (r.herramientaId > 0)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    ImagenHerramienta(
                      assetPath: r.assetImagen,
                      size: 56,
                      borderRadius: 4,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.herramienta,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 16)),
                          Text(
                            [
                              r.marca,
                              _bonito(r.categoria),
                              _bonito(r.subcategoria)
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: const TextStyle(
                                color: AppColores.textoSecundario,
                                fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            FilaDato('Cliente', r.cliente),
            FilaDato('Duración', '${r.duracionDias} día(s)'),
            FilaDato(
                'Costo de renta', '${dinero(r.costoTotal, decimales: 2)} MXN'),
            FilaDato('Depósito reembolsable',
                '${dinero(r.depositoGarantia, decimales: 2)} MXN'),
            if (r.eppRequerido.isNotEmpty)
              FilaDato('EPP requerido', r.eppRequerido),
            const Divider(height: 24),
            FilaDato('Confianza del modelo',
                '${(r.confianzaModelo * 100).toInt()} %'),
            FilaDato(
              'Ajustado por reglas',
              r.corregidoPorReglas ? 'Sí' : 'No',
              colorValor: r.corregidoPorReglas ? AppColores.alerta : null,
            ),
            if (r.motivoRegla.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(r.motivoRegla,
                  style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.4,
                      color: AppColores.textoSecundario)),
            ],
            if (!devuelta) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _cargando ? null : _registrarDevolucion,
                child: Text(_cargando
                    ? 'Registrando…'
                    : 'Registrar devolución en sucursal'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _bonito(String slug) {
    if (slug.isEmpty) return slug;
    final t = slug.replaceAll('_', ' ');
    return t[0].toUpperCase() + t.substring(1);
  }

  String _fecha(String iso) {
    final f = DateTime.tryParse(iso);
    if (f == null) return iso;
    const meses = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic'
    ];
    final local = f.toLocal();
    return '${local.day} ${meses[local.month - 1]} ${local.year}';
  }
}

class _LineaTiempo extends StatelessWidget {
  final bool devuelta;
  const _LineaTiempo({required this.devuelta});

  @override
  Widget build(BuildContext context) {
    Widget paso(String texto, bool hecho, bool actual) {
      final color = hecho ? AppColores.texto : const Color(0xFFB5B0A8);
      return Expanded(
        child: Column(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: hecho ? color : AppColores.superficie,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: actual ? FontWeight.w700 : FontWeight.w400,
                color: hecho ? AppColores.texto : AppColores.textoSecundario,
              ),
            ),
          ],
        ),
      );
    }

    Widget linea(bool hecha) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 22),
            height: 1.5,
            color: hecha ? AppColores.texto : AppColores.borde,
          ),
        );

    return Row(
      children: [
        paso('Apartado', true, false),
        linea(true),
        paso('Rentada', true, !devuelta),
        linea(devuelta),
        paso('Devuelta', devuelta, devuelta),
      ],
    );
  }
}
