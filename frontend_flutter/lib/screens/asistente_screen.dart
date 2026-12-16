import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key});

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _Mensaje {
  final String texto;
  final bool esUsuario;
  final bool esError;

  const _Mensaje(
      {required this.texto, required this.esUsuario, this.esError = false});
}

/// Preguntas de ejemplo: cubren las intenciones con que se entrenó el asistente
/// (catálogo, cómo rentar, rastreo de folio y recomendador).
const _sugerencias = [
  '¿Qué herramientas tienen en renta?',
  '¿Cómo funciona la renta en tienda?',
  '¿Cómo consulto mi folio?',
  '¿Qué me recomiendas para cortar madera?',
];

class _AsistenteScreenState extends State<AsistenteScreen> {
  final List<_Mensaje> _mensajes = [];
  final TextEditingController _controlador = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _cargando = false;

  Future<void> _enviar([String? sugerida]) async {
    final texto = (sugerida ?? _controlador.text).trim();
    if (texto.isEmpty || _cargando) return;

    setState(() {
      _mensajes.add(_Mensaje(texto: texto, esUsuario: true));
      _cargando = true;
    });
    _controlador.clear();
    _irAlFinal();

    try {
      final resultado = await ApiService.preguntarAsistente(texto);
      if (!mounted) return;
      setState(() {
        _mensajes.add(_Mensaje(
          texto: resultado['respuesta'] ?? 'Sin respuesta.',
          esUsuario: false,
        ));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mensajes.add(const _Mensaje(
          texto:
              'No pude conectarme con el servidor. Verifica que los servicios estén corriendo.',
          esUsuario: false,
          esError: true,
        ));
      });
    } finally {
      if (mounted) {
        setState(() => _cargando = false);
        _irAlFinal();
      }
    }
  }

  void _irAlFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controlador.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Expanded(
                child: _mensajes.isEmpty ? _bienvenida() : _conversacion(),
              ),
              _construirBarraTexto(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bienvenida() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        const Text(
          'Asistente de la tienda',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pregunta por el catálogo, cómo rentar, tu folio o qué herramienta '
          'te conviene. Contesta con lo que hay registrado en la tienda.',
          style: TextStyle(
              fontSize: 15.5, color: AppColores.textoSecundario, height: 1.4),
        ),
        const SizedBox(height: 22),
        const Text(
          'Preguntas frecuentes',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        for (final texto in _sugerencias)
          InkWell(
            onTap: () => _enviar(texto),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColores.borde)),
              ),
              child: Text(
                texto,
                style: const TextStyle(
                  fontSize: 15.5,
                  color: AppColores.naranja,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _conversacion() {
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      itemCount: _mensajes.length + (_cargando ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _mensajes.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: Text('Escribiendo…',
                style:
                    TextStyle(color: AppColores.textoSecundario, fontSize: 14)),
          );
        }
        return _construirBurbuja(_mensajes[index]);
      },
    );
  }

  Widget _construirBurbuja(_Mensaje m) {
    final esUsuario = m.esUsuario;
    final maxAncho =
        (MediaQuery.sizeOf(context).width * 0.8).clamp(220.0, 540.0);

    return Align(
      alignment: esUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: maxAncho),
        decoration: BoxDecoration(
          color: esUsuario
              ? AppColores.texto
              : (m.esError ? AppColores.peligroSuave : AppColores.superficie),
          border: esUsuario ? null : Border.all(color: AppColores.borde),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          m.texto,
          style: TextStyle(
            color: esUsuario
                ? Colors.white
                : (m.esError ? AppColores.peligro : AppColores.texto),
            fontSize: 15.5,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _construirBarraTexto() {
    final vacio = _controlador.text.trim().isEmpty;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: const BoxDecoration(
          color: AppColores.superficie,
          border: Border(top: BorderSide(color: AppColores.borde)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controlador,
                textInputAction: TextInputAction.send,
                minLines: 1,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _enviar(),
                decoration:
                    const InputDecoration(hintText: 'Escribe tu pregunta'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(84, 50)),
                onPressed: vacio || _cargando ? null : () => _enviar(),
                child: const Text('Enviar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
