class Renta {
  final int folio;
  final String codigoFolio;
  final String cliente;
  final int herramientaId;
  final String herramienta;
  final String marca;
  final String categoria;
  final String subcategoria;
  final String eppRequerido;
  final int duracionDias;
  final double costoTotal;
  final double depositoGarantia;
  final String estado;
  final double confianzaModelo;
  final bool corregidoPorReglas;
  final String motivoRegla;
  final String fechaCreacion;

  String get assetImagen => 'assets/herramientas/$herramientaId.jpg';

  Renta({
    required this.folio,
    required this.codigoFolio,
    required this.cliente,
    required this.herramientaId,
    required this.herramienta,
    required this.marca,
    required this.categoria,
    required this.subcategoria,
    required this.eppRequerido,
    required this.duracionDias,
    required this.costoTotal,
    required this.depositoGarantia,
    required this.estado,
    required this.confianzaModelo,
    required this.corregidoPorReglas,
    required this.motivoRegla,
    required this.fechaCreacion,
  });

  factory Renta.fromJson(Map<String, dynamic> json) {
    final idNum = json['folio'] as int? ?? json['id'] as int? ?? 0;
    final codigo = json['codigo_folio'] as String? ?? 'FOL-$idNum';

    return Renta(
      folio: idNum,
      codigoFolio: codigo,
      cliente: json['cliente'] as String? ?? json['cliente_nombre'] as String? ?? '',
      herramientaId: json['herramienta_id'] as int? ?? 0,
      herramienta: json['herramienta'] as String? ?? json['herramienta_sugerida'] as String? ?? '',
      marca: json['marca'] as String? ?? '',
      categoria: json['categoria'] as String? ?? '',
      subcategoria: json['subcategoria'] as String? ?? '',
      eppRequerido: json['epp_requerido'] as String? ?? '',
      duracionDias: json['duracion_dias'] as int? ?? 1,
      costoTotal: (json['costo_total'] as num?)?.toDouble() ?? 0.0,
      depositoGarantia: (json['deposito_garantia'] as num?)?.toDouble() ?? 0.0,
      estado: json['estado'] as String? ?? 'Registrado',
      confianzaModelo: (json['confianza_modelo'] as num?)?.toDouble() ?? 1.0,
      corregidoPorReglas: json['corregido_por_reglas'] as bool? ?? false,
      motivoRegla: json['motivo_regla'] as String? ?? '',
      fechaCreacion: json['fecha_creacion'] as String? ?? json['fecha'] as String? ?? '',
    );
  }
}
