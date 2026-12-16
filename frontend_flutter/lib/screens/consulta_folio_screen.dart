import 'package:flutter/material.dart';
import '../models/renta.dart';
import '../services/api_service.dart';
import '../widgets/imagen_herramienta.dart';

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
      setState(() => _error = 'Por favor ingresa un número de folio o código para buscar.');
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
      setState(() {
        _renta = res;
        _cargando = false;
      });
    } catch (e) {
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
      setState(() {
        _renta = actualizada;
        _aviso = 'Devolución registrada. El inventario de "${actualizada.herramienta}" aumentó +1.';
        _cargando = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Búsqueda por folio',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _folioController,
                            decoration: const InputDecoration(
                              labelText: 'Código de Folio',
                              hintText: 'Ej. PER-202612-0001',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.search),
                          label: const Text('Buscar'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            backgroundColor: const Color(0xFFF96302),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _cargando ? null : _buscarFolio,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (_cargando)
              const Padding(
                padding: EdgeInsets.all(24.0),
                child: Center(child: CircularProgressIndicator()),
              ),

            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.red.shade700),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error.replaceFirst('Exception: ', ''),
                          style: TextStyle(color: Colors.red.shade900, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (_aviso.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: Text(_aviso, style: TextStyle(color: Colors.green.shade900)),
                ),
              ),

            if (_renta != null) ...[
              const SizedBox(height: 16),
              Card(
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _renta!.codigoFolio,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.blue,
                                ),
                              ),
                              Text(
                                'Registro #${_renta!.folio}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                          Chip(
                            label: Text(_renta!.estado),
                            backgroundColor: _renta!.estado == 'Devuelto'
                                ? Colors.blue.shade100
                                : Colors.green.shade100,
                            labelStyle: TextStyle(
                              color: _renta!.estado == 'Devuelto'
                                  ? Colors.blue.shade900
                                  : Colors.green.shade800,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      if (_renta!.herramientaId > 0) ...[
                        Row(
                          children: [
                            ImagenHerramienta(assetPath: _renta!.assetImagen, size: 72, borderRadius: 10),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_renta!.herramienta} (${_renta!.marca})',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Text(
                                    '${_renta!.categoria} / ${_renta!.subcategoria}',
                                    style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      _itemFila('Cliente:', _renta!.cliente),
                      _itemFila('Duración:', '${_renta!.duracionDias} día(s)'),
                      _itemFila('Costo de renta:', '\$${_renta!.costoTotal.toStringAsFixed(2)} MXN'),
                      _itemFila('Depósito (reembolsable):', '\$${_renta!.depositoGarantia.toStringAsFixed(2)} MXN'),
                      if (_renta!.eppRequerido.isNotEmpty)
                        _itemFila('EPP requerido:', _renta!.eppRequerido),
                      _itemFila('Confianza del modelo:', '${(_renta!.confianzaModelo * 100).toInt()}%'),
                      _itemFila('¿Regla intervino?:', _renta!.corregidoPorReglas ? 'Sí' : 'No'),
                      if (_renta!.motivoRegla.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Motivo registrado:',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          _renta!.motivoRegla,
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                        ),
                      ],
                      if (_renta!.estado != 'Devuelto') ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _cargando ? null : _registrarDevolucion,
                            icon: const Icon(Icons.assignment_return),
                            label: const Text('Registrar devolución en sucursal'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemFila(String label, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 155,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(child: Text(valor)),
        ],
      ),
    );
  }
}
