import 'traslado.dart';

/// Respuesta de `POST /traslados/api/recomendar/` y de `GET /traslados/api/envios/<folio>/`.
///
/// La consulta por folio no trae `proceso` ni `modelo_nombre`; por eso esos
/// campos tienen valores por defecto.
class Recomendacion {
  final String folio;
  final String nivel;
  final String motivo;
  final String modeloNombre;
  final String preferidoPorModelo;
  final double confianza;
  final bool corregidoPorReglas;
  final List<OpcionRanking> ranking;
  final List<Descartado> descartados;
  final List<PasoProceso> proceso;
  final PlanTraslado? plan;
  final Map<String, dynamic> entradas;
  final String? nombreArreglo;
  final DateTime? creado;

  /// Ruta y clima calculados desde la dirección (null si se mandaron a mano).
  final Traslado? traslado;

  /// Medidas que calculó el backend (vacía si venían del catálogo).
  final List<String> medidasEstimadas;

  const Recomendacion({
    this.traslado,
    this.medidasEstimadas = const [],
    required this.folio,
    required this.nivel,
    required this.motivo,
    required this.modeloNombre,
    required this.preferidoPorModelo,
    required this.confianza,
    required this.corregidoPorReglas,
    required this.ranking,
    required this.descartados,
    required this.proceso,
    required this.plan,
    required this.entradas,
    this.nombreArreglo,
    this.creado,
  });

  factory Recomendacion.fromJson(Map<String, dynamic> json) {
    final arreglo = json['arreglo'];
    return Recomendacion(
      folio: json['folio'] as String,
      nivel: json['nivel'] as String,
      motivo: (json['motivo'] as String?) ?? '',
      modeloNombre: (json['modelo_nombre'] as String?) ?? 'Árbol de decisión',
      preferidoPorModelo: json['preferido_por_modelo'] as String,
      confianza: ((json['confianza'] as num?) ?? 0).toDouble(),
      corregidoPorReglas: (json['corregido_por_reglas'] as bool?) ?? false,
      ranking: _lista(json['ranking'], OpcionRanking.fromJson),
      descartados: _lista(json['descartados'], Descartado.fromJson),
      proceso: _lista(json['proceso'], PasoProceso.fromJson),
      plan: json['plan'] is Map<String, dynamic>
          ? PlanTraslado.fromJson(json['plan'] as Map<String, dynamic>)
          : null,
      entradas: (json['entradas'] as Map<String, dynamic>?) ?? const {},
      nombreArreglo: arreglo is Map<String, dynamic> ? arreglo['nombre'] as String? : null,
      creado: json['creado'] is String ? DateTime.tryParse(json['creado'] as String) : null,
      traslado: json['traslado'] is Map<String, dynamic>
          ? Traslado.fromJson(json['traslado'] as Map<String, dynamic>)
          : null,
      medidasEstimadas:
          (json['medidas_estimadas'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }

  bool get esFragil => nivel == 'fragil';

  /// La regla que descartó al nivel preferido (si hubo corrección).
  String? get reglaAplicada => descartados.isEmpty ? null : descartados.first.razon;

  static List<T> _lista<T>(dynamic valor, T Function(Map<String, dynamic>) convertir) {
    if (valor is! List) return [];
    return valor.whereType<Map<String, dynamic>>().map(convertir).toList();
  }
}

class OpcionRanking {
  final String nivel;
  final double confianza;

  const OpcionRanking({required this.nivel, required this.confianza});

  factory OpcionRanking.fromJson(Map<String, dynamic> json) => OpcionRanking(
        nivel: json['nivel'] as String,
        confianza: (json['confianza'] as num).toDouble(),
      );
}

class Descartado {
  final String nivel;
  final double confianza;
  final String razon;

  const Descartado({required this.nivel, required this.confianza, required this.razon});

  factory Descartado.fromJson(Map<String, dynamic> json) => Descartado(
        nivel: json['nivel'] as String,
        confianza: (json['confianza'] as num).toDouble(),
        razon: (json['razon'] as String?) ?? '',
      );
}

class PasoProceso {
  final int paso;
  final String titulo;
  final String detalle;

  const PasoProceso({required this.paso, required this.titulo, required this.detalle});

  factory PasoProceso.fromJson(Map<String, dynamic> json) => PasoProceso(
        paso: (json['paso'] as num).toInt(),
        titulo: json['titulo'] as String,
        detalle: (json['detalle'] as String?) ?? '',
      );
}

class PlanTraslado {
  final int minutos;
  final String vehiculo;
  final String empaque;
  final double costoExtraMxn;
  final String indicacion;

  const PlanTraslado({
    required this.minutos,
    required this.vehiculo,
    required this.empaque,
    required this.costoExtraMxn,
    required this.indicacion,
  });

  factory PlanTraslado.fromJson(Map<String, dynamic> json) => PlanTraslado(
        minutos: (json['minutos'] as num).toInt(),
        vehiculo: (json['vehiculo'] as String?) ?? '',
        empaque: (json['empaque'] as String?) ?? '',
        costoExtraMxn: ((json['costo_extra_mxn'] as num?) ?? 0).toDouble(),
        indicacion: (json['indicacion'] as String?) ?? '',
      );
}
