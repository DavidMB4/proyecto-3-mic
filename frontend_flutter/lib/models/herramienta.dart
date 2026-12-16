class Herramienta {
  final int id;
  final String nombre;
  final String marca;
  final String categoria;
  final String categoriaNombre;
  final String subcategoria;
  final String subcategoriaNombre;
  final String gama;
  final String gamaLabel;
  final String potencia;
  final String alimentacion;
  final String alimentacionLabel;
  final String nivelRiesgo;
  final String nivelRiesgoLabel;
  final double precioDia;
  final double depositoGarantia;
  final int stock;
  final String eppRequerido;
  final String descripcion;

  String get assetImagen => 'assets/herramientas/$id.jpg';

  Herramienta({
    required this.id,
    required this.nombre,
    required this.marca,
    required this.categoria,
    required this.categoriaNombre,
    required this.subcategoria,
    required this.subcategoriaNombre,
    required this.gama,
    required this.gamaLabel,
    required this.potencia,
    required this.alimentacion,
    required this.alimentacionLabel,
    required this.nivelRiesgo,
    required this.nivelRiesgoLabel,
    required this.precioDia,
    required this.depositoGarantia,
    required this.stock,
    required this.eppRequerido,
    required this.descripcion,
  });

  factory Herramienta.fromJson(Map<String, dynamic> json) {
    return Herramienta(
      id: json['id'] as int? ?? 0,
      nombre: json['nombre'] as String? ?? 'Sin nombre',
      marca: json['marca'] as String? ?? '',
      categoria: json['categoria'] as String? ?? '',
      categoriaNombre: json['categoria_nombre'] as String? ?? '',
      subcategoria: json['subcategoria'] as String? ?? '',
      subcategoriaNombre: json['subcategoria_nombre'] as String? ?? '',
      gama: json['gama'] as String? ?? 'hogar',
      gamaLabel: json['gama_label'] as String? ?? '',
      potencia: json['potencia'] as String? ?? '',
      alimentacion: json['alimentacion'] as String? ?? 'electrica',
      alimentacionLabel: json['alimentacion_label'] as String? ?? '',
      nivelRiesgo: json['nivel_riesgo'] as String? ?? 'bajo',
      nivelRiesgoLabel: json['nivel_riesgo_label'] as String? ?? '',
      precioDia: (json['precio_dia'] as num?)?.toDouble() ?? 0.0,
      depositoGarantia: (json['deposito_garantia'] as num?)?.toDouble() ?? 0.0,
      stock: json['stock'] as int? ?? 0,
      eppRequerido: json['epp_requerido'] as String? ?? '',
      descripcion: json['descripcion'] as String? ?? '',
    );
  }
}
