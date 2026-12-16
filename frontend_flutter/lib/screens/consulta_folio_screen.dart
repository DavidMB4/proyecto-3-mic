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
                      icono: Icons.receipt_long_outlined,
                      titulo: 'Consulta tu apartado',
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
                prefixIcon: Icon(Icons.confirmation_number_outlined),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.search),
              label: const Text('Buscar'),
              onPressed: _cargando ? null : _buscarFolio,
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
                      const Text(
                        'FOLIO',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                          color: AppColores.textoSecundario,
                        ),
                      ),
                      Text(
                        r.codigoFolio,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        'Registro #${r.folio}${r.fechaCreacion.isNotEmpty ? ' · ${_fecha(r.fechaCreacion)}' : ''}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColores.textoSecundario),
                      ),
                    ],
                  ),
                ),
                Insignia(
                  texto: r.estado,
                  icono: devuelta
                      ? Icons.assignment_turned_in_outlined
                      : Icons.schedule,
                  color: devuelta ? AppColores.info : AppColores.exito,
                  fondo:
                      devuelta ? AppColores.infoSuave : AppColores.exitoSuave,
                ),
              ],
            ),
            const SizedBox(height: 16),
            _LineaTiempo(devuelta: devuelta),
            const SizedBox(height: 16),
            if (r.herramientaId > 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColores.fondo,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    ImagenHerramienta(
                      assetPath: r.assetImagen,
                      size: 64,
                      borderRadius: 12,
                      fondo: Colors.white,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.herramienta,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15)),
                          Text(
                            [r.marca, r.categoria, r.subcategoria]
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                            style: const TextStyle(
                                color: AppColores.textoSecundario,
                                fontSize: 12.5),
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
            const Text('Decisión de la IA',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 4),
            FilaDato('Confianza del modelo',
                '${(r.confianzaModelo * 100).toInt()}%'),
            FilaDato(
              '¿Intervino una regla?',
              r.corregidoPorReglas ? 'Sí' : 'No',
              colorValor:
                  r.corregidoPorReglas ? AppColores.alerta : AppColores.exito,
            ),
            if (r.motivoRegla.isNotEmpty) ...[
              const SizedBox(height: 6),
              Aviso.info(r.motivoRegla),
            ],
            if (!devuelta) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _cargando ? null : _registrarDevolucion,
                icon: _cargando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.assignment_return_outlined),
                label: const Text('Registrar devolución en sucursal'),
              ),
            ],
          ],
        ),
      ),
    );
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
      final color = hecho ? AppColores.exito : const Color(0xFFC4BEB5);
      return Expanded(
        child: Column(
          children: [
            Icon(hecho ? Icons.check_circle : Icons.radio_button_unchecked,
                color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: actual ? FontWeight.w800 : FontWeight.w500,
                color: hecho ? AppColores.texto : AppColores.textoSecundario,
              ),
            ),
          ],
        ),
      );
    }

    Widget linea(bool hecha) => Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 18),
            height: 2,
            color: hecha ? AppColores.exito : AppColores.borde,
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
