class ElementoRanking {
  final int herramientaId;
  final String opcion;
  final double confianza;
  final int stock;
  final double precioDia;
  final String nivelRiesgo;
  final String alimentacion;

  ElementoRanking({
    this.herramientaId = 0,
    required this.opcion,
    required this.confianza,
    this.stock = 0,
    this.precioDia = 0.0,
    this.nivelRiesgo = '',
    this.alimentacion = '',
  });

  String get assetImagen => 'assets/herramientas/$herramientaId.jpg';

  factory ElementoRanking.fromJson(dynamic json) {
    if (json is Map) {
      return ElementoRanking(
        herramientaId: json['herramienta_id'] as int? ?? 0,
        opcion: json['opcion']?.toString() ?? '',
        confianza: (json['confianza'] as num?)?.toDouble() ?? 0.0,
        stock: json['stock'] as int? ?? 0,
        precioDia: (json['precio_dia'] as num?)?.toDouble() ?? 0.0,
        nivelRiesgo: json['nivel_riesgo']?.toString() ?? '',
        alimentacion: json['alimentacion']?.toString() ?? '',
      );
    }
    return ElementoRanking(opcion: json.toString(), confianza: 0.0);
  }
}

class Recomendacion {
  final String eleccion;
  final int? herramientaId;
  final String marca;
  final String gama;
  final String potencia;
  final String alimentacion;
  final String nivelRiesgo;
  final double precioDia;
  final double depositoGarantia;
  final int stock;
  final String eppRequerido;
  final String motivo;
  final String preferidoPorModelo;
  final bool corregidoPorReglas;
  final double confianza;
  final List<ElementoRanking> ranking;

  String get assetImagen => 'assets/herramientas/${herramientaId ?? 0}.jpg';

  Recomendacion({
    required this.eleccion,
    this.herramientaId,
    required this.marca,
    required this.gama,
    required this.potencia,
    required this.alimentacion,
    required this.nivelRiesgo,
    required this.precioDia,
    required this.depositoGarantia,
    required this.stock,
    required this.eppRequerido,
    required this.motivo,
    required this.preferidoPorModelo,
    required this.corregidoPorReglas,
    required this.confianza,
    required this.ranking,
  });

  factory Recomendacion.fromJson(Map<String, dynamic> json) {
    final rawRanking = json['ranking'] as List<dynamic>? ?? [];
    return Recomendacion(
      eleccion: json['eleccion'] as String? ?? '',
      herramientaId: json['herramienta_id'] as int?,
      marca: json['marca'] as String? ?? '',
      gama: json['gama'] as String? ?? '',
      potencia: json['potencia'] as String? ?? '',
      alimentacion: json['alimentacion'] as String? ?? '',
      nivelRiesgo: json['nivel_riesgo'] as String? ?? '',
      precioDia: (json['precio_dia'] as num?)?.toDouble() ?? 0.0,
      depositoGarantia: (json['deposito_garantia'] as num?)?.toDouble() ?? 0.0,
      stock: json['stock'] as int? ?? 0,
      eppRequerido: json['epp_requerido'] as String? ?? '',
      motivo: json['motivo'] as String? ?? '',
      preferidoPorModelo: json['preferido_por_modelo'] as String? ?? '',
      corregidoPorReglas: json['corregido_por_reglas'] as bool? ?? false,
      confianza: (json['confianza'] as num?)?.toDouble() ?? 0.0,
      ranking: rawRanking.map((item) => ElementoRanking.fromJson(item)).toList(),
    );
  }
}
