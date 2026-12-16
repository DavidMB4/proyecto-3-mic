import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Piezas visuales compartidas por las pantallas.

String dinero(double valor, {int decimales = 0}) {
  final texto = valor.toStringAsFixed(decimales);
  final partes = texto.split('.');
  final entero = partes[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return '\$$entero${partes.length > 1 ? '.${partes[1]}' : ''}';
}

/// Dato corto con un punto de color delante (stock, riesgo, estado).
class Indicador extends StatelessWidget {
  final String texto;
  final Color color;

  const Indicador({super.key, required this.texto, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, color: AppColores.texto),
          ),
        ),
      ],
    );
  }
}

class InsigniaStock extends StatelessWidget {
  final int stock;
  const InsigniaStock({super.key, required this.stock});

  @override
  Widget build(BuildContext context) {
    final agotada = stock <= 0;
    return Indicador(
      texto: agotada
          ? 'Agotada'
          : (stock == 1 ? '1 disponible' : '$stock disponibles'),
      color: agotada ? AppColores.peligro : AppColores.exito,
    );
  }
}

class InsigniaRiesgo extends StatelessWidget {
  final String nivel;
  final String? etiqueta;
  const InsigniaRiesgo({super.key, required this.nivel, this.etiqueta});

  @override
  Widget build(BuildContext context) {
    final texto = (etiqueta == null || etiqueta!.isEmpty) ? nivel : etiqueta!;
    return Indicador(
      texto: 'Riesgo ${texto.toLowerCase()}',
      color: AppColores.riesgo(nivel),
    );
  }
}

/// Estado escrito tal cual, en un recuadro de borde fino.
class Estado extends StatelessWidget {
  final String texto;
  final Color color;
  const Estado(this.texto, {super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(
        texto,
        style:
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }
}

/// Título de sección con subtítulo opcional.
class TituloSeccion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;

  const TituloSeccion({super.key, required this.titulo, this.subtitulo});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: const TextStyle(
              fontSize: 21, fontWeight: FontWeight.w700, height: 1.15),
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 4),
          Text(subtitulo!,
              style: const TextStyle(
                  fontSize: 15, color: AppColores.textoSecundario)),
        ],
      ],
    );
  }
}

/// Etiqueta encima de un grupo de opciones.
class EtiquetaCampo extends StatelessWidget {
  final String texto;
  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Opción tipo "radio" con título y descripción.
class TarjetaOpcion extends StatelessWidget {
  final String titulo;
  final String descripcion;
  final bool seleccionada;
  final VoidCallback? onTap;

  const TarjetaOpcion({
    super.key,
    required this.titulo,
    required this.descripcion,
    required this.seleccionada,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColores.superficie,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: seleccionada ? AppColores.texto : AppColores.borde,
              width: seleccionada ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  seleccionada
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: seleccionada
                      ? AppColores.naranja
                      : const Color(0xFFB5B0A8),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: titulo,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(
                        text: ' — $descripcion',
                        style:
                            const TextStyle(color: AppColores.textoSecundario),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 15, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso con una barra de color a la izquierda.
class Aviso extends StatelessWidget {
  final String texto;
  final Color color;
  final Color fondo;

  const Aviso({
    super.key,
    required this.texto,
    required this.color,
    required this.fondo,
  });

  const Aviso.error(this.texto, {super.key})
      : color = AppColores.peligro,
        fondo = AppColores.peligroSuave;

  const Aviso.exito(this.texto, {super.key})
      : color = AppColores.exito,
        fondo = AppColores.exitoSuave;

  const Aviso.info(this.texto, {super.key})
      : color = AppColores.borde,
        fondo = AppColores.fondo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: fondo,
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Text(texto,
          style: const TextStyle(
              color: AppColores.texto, fontSize: 14.5, height: 1.35)),
    );
  }
}

/// Fila "etiqueta ........ valor" para resúmenes y tickets.
class FilaDato extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final bool resaltado;
  final Color? colorValor;

  const FilaDato(this.etiqueta, this.valor,
      {super.key, this.resaltado = false, this.colorValor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 1,
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: resaltado ? 17 : 15,
                fontWeight: resaltado ? FontWeight.w700 : FontWeight.w400,
                color:
                    resaltado ? AppColores.texto : AppColores.textoSecundario,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 1,
            child: Align(
              alignment: Alignment.topRight,
              child: Text(
                valor,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: resaltado ? 18 : 15,
                  fontWeight: resaltado ? FontWeight.w700 : FontWeight.w500,
                  color: colorValor ?? AppColores.texto,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Línea punteada, como la de un ticket impreso.
class LineaPunteada extends StatelessWidget {
  const LineaPunteada({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = (c.maxWidth / 8).floor();
          return Row(
            children: List.generate(
              n,
              (_) => Expanded(
                child: Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  color: AppColores.borde,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Estado vacío o de error.
class EstadoVacio extends StatelessWidget {
  final String titulo;
  final String? mensaje;
  final String? accion;
  final VoidCallback? onAccion;

  const EstadoVacio({
    super.key,
    required this.titulo,
    this.mensaje,
    this.accion,
    this.onAccion,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            if (mensaje != null) ...[
              const SizedBox(height: 6),
              Text(
                mensaje!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15, color: AppColores.textoSecundario),
              ),
            ],
            if (accion != null && onAccion != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: 180,
                child: OutlinedButton(
                  onPressed: onAccion,
                  child: Text(accion!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
