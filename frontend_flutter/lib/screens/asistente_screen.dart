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
  (Icons.handyman_outlined, '¿Qué herramientas tienen en renta?'),
  (Icons.storefront_outlined, '¿Cómo funciona la renta en tienda?'),
  (Icons.receipt_long_outlined, '¿Cómo consulto mi folio?'),
  (Icons.auto_awesome_outlined, '¿Qué me recomiendas para cortar madera?'),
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
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColores.naranja,
              borderRadius: BorderRadius.circular(20),
            ),
            child:
                const Icon(Icons.support_agent, color: Colors.white, size: 34),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          '¿En qué te ayudo hoy?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        const Text(
          'Soy el asistente de Renta de Herramientas. Puedo ayudarte a buscar tu folio, '
          'consultar el catálogo o explicarte cómo funciona el recomendador.',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 14, color: AppColores.textoSecundario, height: 1.4),
        ),
        const SizedBox(height: 24),
        const Text(
          'Prueba con',
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColores.textoSecundario),
        ),
        const SizedBox(height: 8),
        for (final (icono, texto) in _sugerencias)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColores.superficie,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _enviar(texto),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColores.borde),
                  ),
                  child: Row(
                    children: [
                      Icon(icono, size: 20, color: AppColores.naranja),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(texto,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      const Icon(Icons.north_east,
                          size: 16, color: AppColores.textoSecundario),
                    ],
                  ),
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
        if (index == _mensajes.length) return const _Escribiendo();
        return _construirBurbuja(_mensajes[index]);
      },
    );
  }

  Widget _construirBurbuja(_Mensaje m) {
    final esUsuario = m.esUsuario;
    final maxAncho =
        (MediaQuery.sizeOf(context).width * 0.78).clamp(220.0, 520.0);

    final burbuja = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: BoxConstraints(maxWidth: maxAncho),
      decoration: BoxDecoration(
        color: esUsuario
            ? AppColores.naranja
            : (m.esError ? AppColores.peligroSuave : AppColores.superficie),
        border: esUsuario ? null : Border.all(color: AppColores.borde),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(esUsuario ? 18 : 4),
          bottomRight: Radius.circular(esUsuario ? 4 : 18),
        ),
      ),
      child: Text(
        m.texto,
        style: TextStyle(
          color: esUsuario
              ? Colors.white
              : (m.esError ? AppColores.peligro : AppColores.texto),
          fontSize: 14,
          height: 1.4,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            esUsuario ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!esUsuario) ...[
            const _Avatar(),
            const SizedBox(width: 8),
          ],
          Flexible(child: burbuja),
        ],
      ),
    );
  }

  Widget _construirBarraTexto() {
    final vacio = _controlador.text.trim().isEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Container(
          padding: const EdgeInsets.only(left: 6, right: 6),
          decoration: BoxDecoration(
            color: AppColores.superficie,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColores.borde),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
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
                  decoration: const InputDecoration(
                    hintText: 'Escribe tu pregunta…',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  ),
                ),
              ),
              IconButton.filled(
                tooltip: 'Enviar',
                onPressed: vacio || _cargando ? null : () => _enviar(),
                style: IconButton.styleFrom(
                  backgroundColor: AppColores.naranja,
                  disabledBackgroundColor: const Color(0xFFE9E4DC),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.arrow_upward_rounded, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
          color: AppColores.naranja, borderRadius: BorderRadius.circular(9)),
      child: const Icon(Icons.support_agent, color: Colors.white, size: 17),
    );
  }
}

class _Escribiendo extends StatelessWidget {
  const _Escribiendo();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _Avatar(),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColores.superficie,
              border: Border.all(color: AppColores.borde),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 10),
                Text('Escribiendo…',
                    style: TextStyle(
                        color: AppColores.textoSecundario, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
