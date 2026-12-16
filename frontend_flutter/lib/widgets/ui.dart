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

/// Etiqueta en forma de píldora (stock, riesgo, estado...).
class Insignia extends StatelessWidget {
  final String texto;
  final Color color;
  final Color fondo;
  final IconData? icono;

  const Insignia({
    super.key,
    required this.texto,
    required this.color,
    required this.fondo,
    this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class InsigniaStock extends StatelessWidget {
  final int stock;
  const InsigniaStock({super.key, required this.stock});

  @override
  Widget build(BuildContext context) {
    final agotada = stock <= 0;
    return Insignia(
      texto: agotada
          ? 'Agotada'
          : (stock == 1 ? '1 disponible' : '$stock disponibles'),
      icono: agotada ? Icons.block : Icons.inventory_2_outlined,
      color: agotada ? AppColores.peligro : AppColores.exito,
      fondo: agotada ? AppColores.peligroSuave : AppColores.exitoSuave,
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
    return Insignia(
      texto: 'Riesgo ${texto.toLowerCase()}',
      icono: Icons.shield_outlined,
      color: AppColores.riesgo(nivel),
      fondo: AppColores.riesgoSuave(nivel),
    );
  }
}

/// Título de sección con subtítulo opcional.
class TituloSeccion extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final String? paso;

  const TituloSeccion(
      {super.key, required this.titulo, this.subtitulo, this.paso});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (paso != null) ...[
          Text(
            paso!.toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              color: AppColores.naranja,
            ),
          ),
          const SizedBox(height: 4),
        ],
        Text(
          titulo,
          style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColores.texto),
        ),
        if (subtitulo != null) ...[
          const SizedBox(height: 4),
          Text(subtitulo!,
              style: const TextStyle(
                  fontSize: 13.5, color: AppColores.textoSecundario)),
        ],
      ],
    );
  }
}

/// Etiqueta pequeña encima de un grupo de opciones.
class EtiquetaCampo extends StatelessWidget {
  final String texto;
  const EtiquetaCampo(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        texto,
        style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColores.texto),
      ),
    );
  }
}

/// Tarjeta seleccionable tipo "radio" con icono, título y descripción.
class TarjetaOpcion extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;
  final bool seleccionada;
  final VoidCallback? onTap;

  const TarjetaOpcion({
    super.key,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.seleccionada,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionada ? AppColores.naranjaSuave : AppColores.superficie,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: seleccionada ? AppColores.naranja : AppColores.borde,
              width: seleccionada ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: seleccionada ? AppColores.naranja : AppColores.fondo,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icono,
                    size: 20,
                    color: seleccionada
                        ? Colors.white
                        : AppColores.textoSecundario),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      descripcion,
                      style: const TextStyle(
                          fontSize: 12.5, color: AppColores.textoSecundario),
                    ),
                  ],
                ),
              ),
              Icon(
                seleccionada
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color:
                    seleccionada ? AppColores.naranja : const Color(0xFFC4BEB5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Aviso de color (error, éxito, información).
class Aviso extends StatelessWidget {
  final String texto;
  final Color color;
  final Color fondo;
  final IconData icono;

  const Aviso({
    super.key,
    required this.texto,
    required this.color,
    required this.fondo,
    required this.icono,
  });

  const Aviso.error(this.texto, {super.key})
      : color = AppColores.peligro,
        fondo = AppColores.peligroSuave,
        icono = Icons.error_outline;

  const Aviso.exito(this.texto, {super.key})
      : color = AppColores.exito,
        fondo = AppColores.exitoSuave,
        icono = Icons.check_circle_outline;

  const Aviso.info(this.texto, {super.key})
      : color = AppColores.info,
        fondo = AppColores.infoSuave,
        icono = Icons.info_outline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto,
                style: TextStyle(color: color, fontSize: 13.5, height: 1.35)),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: resaltado ? 15 : 13.5,
                fontWeight: resaltado ? FontWeight.w800 : FontWeight.w500,
                color:
                    resaltado ? AppColores.texto : AppColores.textoSecundario,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              valor,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: resaltado ? 18 : 13.5,
                fontWeight: resaltado ? FontWeight.w900 : FontWeight.w600,
                color: colorValor ?? AppColores.texto,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Estado vacío o de error a pantalla completa.
class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? mensaje;
  final String? accion;
  final VoidCallback? onAccion;

  const EstadoVacio({
    super.key,
    required this.icono,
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
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                  color: AppColores.naranjaSuave, shape: BoxShape.circle),
              child: Icon(icono, size: 34, color: AppColores.naranja),
            ),
            const SizedBox(height: 16),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            if (mensaje != null) ...[
              const SizedBox(height: 6),
              Text(
                mensaje!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13.5, color: AppColores.textoSecundario),
              ),
            ],
            if (accion != null && onAccion != null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: 200,
                child: OutlinedButton.icon(
                  onPressed: onAccion,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(accion!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

IconData iconoCategoria(String slugONombre) {
  final s = slugONombre.toLowerCase();
  if (s.contains('constru') || s.contains('demol')) return Icons.construction;
  if (s.contains('carpin')) return Icons.carpenter;
  if (s.contains('jardin')) return Icons.grass;
  if (s.contains('pint')) return Icons.format_paint_outlined;
  return Icons.handyman_outlined;
}
