/// Medidas calculadas por el backend (`GET /traslados/api/estimar/`).
class Medidas {
  final double alturaCm;
  final double anchoCm; // aproximado
  final double pesoKg;
  final double valorMxn;

  const Medidas({
    required this.alturaCm,
    required this.anchoCm,
    required this.pesoKg,
    required this.valorMxn,
  });

  factory Medidas.fromJson(Map<String, dynamic> json) => Medidas(
        alturaCm: (json['altura_cm'] as num).toDouble(),
        anchoCm: (json['ancho_cm'] as num).toDouble(),
        pesoKg: (json['peso_kg'] as num).toDouble(),
        valorMxn: (json['valor_mxn'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'altura_cm': alturaCm,
        'ancho_cm': anchoCm,
        'peso_kg': pesoKg,
        'valor_mxn': valorMxn,
      };
}

/// Punto de salida: la ubicación actual del dispositivo.
class Origen {
  final double lat;
  final double lon;

  const Origen(this.lat, this.lon);

  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon};
}

/// Lo que el backend calcula con la dirección (`POST /traslados/api/traslado/`).
class Traslado {
  final String direccion;
  final String direccionEncontrada;
  final String origenDescripcion;
  final double distanciaKm;
  final String metodoDistancia;
  final String zonaDestino;
  final int horaEntrega;
  final String fechaEntrega;
  final String clima;
  final double temperaturaC;

  const Traslado({
    required this.direccion,
    required this.direccionEncontrada,
    required this.origenDescripcion,
    required this.distanciaKm,
    required this.metodoDistancia,
    required this.zonaDestino,
    required this.horaEntrega,
    required this.fechaEntrega,
    required this.clima,
    required this.temperaturaC,
  });

  factory Traslado.fromJson(Map<String, dynamic> json) {
    final origen = json['origen'];
    return Traslado(
      direccion: (json['direccion'] as String?) ?? '',
      direccionEncontrada: (json['direccion_encontrada'] as String?) ?? '',
      origenDescripcion:
          origen is Map<String, dynamic> ? (origen['descripcion'] as String? ?? '') : '',
      distanciaKm: (json['distancia_km'] as num).toDouble(),
      metodoDistancia: (json['metodo_distancia'] as String?) ?? '',
      zonaDestino: json['zona_destino'] as String,
      horaEntrega: (json['hora_entrega'] as num).toInt(),
      fechaEntrega: (json['fecha_entrega'] as String?) ?? '',
      clima: json['clima'] as String,
      temperaturaC: (json['temperatura_c'] as num).toDouble(),
    );
  }
}
