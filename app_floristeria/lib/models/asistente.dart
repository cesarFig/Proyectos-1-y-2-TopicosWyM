import 'arreglo.dart';

/// Respuesta de `POST /traslados/api/asistente/`.
class RespuestaAsistente {
  final String intencion;
  final String intencionModelo;
  final double confianza;
  final String respuesta;
  final String? folio;
  final EnvioResumen? envio;
  final List<Arreglo> arreglos;
  final List<FuenteAsistente> fuentes;
  final List<AccionAsistente> acciones;
  final List<String> sugerencias;

  const RespuestaAsistente({
    required this.intencion,
    required this.respuesta,
    this.intencionModelo = '',
    this.confianza = 0,
    this.folio,
    this.envio,
    this.arreglos = const [],
    this.fuentes = const [],
    this.acciones = const [],
    this.sugerencias = const [],
  });

  factory RespuestaAsistente.fromJson(Map<String, dynamic> json) {
    List<T> lista<T>(String clave, T Function(Map<String, dynamic>) convertir) =>
        (json[clave] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(convertir)
            .toList();
    return RespuestaAsistente(
      intencion: (json['intencion'] as String?) ?? 'no_entendido',
      intencionModelo: (json['intencion_modelo'] as String?) ?? '',
      confianza: ((json['confianza'] as num?) ?? 0).toDouble(),
      respuesta: (json['respuesta'] as String?) ?? '',
      folio: json['folio'] as String?,
      envio: json['envio'] is Map<String, dynamic>
          ? EnvioResumen.fromJson(json['envio'] as Map<String, dynamic>)
          : null,
      arreglos: lista('arreglos', Arreglo.fromJson),
      fuentes: lista('fuentes', FuenteAsistente.fromJson),
      acciones: lista('acciones', AccionAsistente.fromJson),
      sugerencias: (json['sugerencias'] as List? ?? const []).whereType<String>().toList(),
    );
  }

  /// Nombre legible de la intención para la etiqueta bajo la burbuja.
  String get etiquetaIntencion => switch (intencion) {
        'saludo' => 'Saludo',
        'agradecimiento' => 'Cortesía',
        'rastreo_folio' => 'Rastreo de folio',
        'pregunta_nivel' => 'Nivel de cuidado',
        'recomendar_cuidado' => 'Recomendador',
        'buscar_producto' => 'Catálogo',
        'informacion' => 'Información',
        'fuera_dominio' => 'Fuera de tema',
        'no_entendido' => 'Sin entender',
        _ => intencion,
      };
}

/// Lo esencial de un envío para la tarjeta dentro del chat.
class EnvioResumen {
  final String folio;
  final String nivel;
  final String? arreglo;
  final String? vehiculo;
  final int? minutos;
  final double? distanciaKm;
  final String? destino;
  final bool corregidoPorReglas;

  const EnvioResumen({
    required this.folio,
    required this.nivel,
    this.arreglo,
    this.vehiculo,
    this.minutos,
    this.distanciaKm,
    this.destino,
    this.corregidoPorReglas = false,
  });

  factory EnvioResumen.fromJson(Map<String, dynamic> json) => EnvioResumen(
        folio: json['folio'] as String,
        nivel: json['nivel'] as String,
        arreglo: json['arreglo'] as String?,
        vehiculo: json['vehiculo'] as String?,
        minutos: (json['minutos'] as num?)?.toInt(),
        distanciaKm: (json['distancia_km'] as num?)?.toDouble(),
        destino: json['destino'] as String?,
        corregidoPorReglas: (json['corregido_por_reglas'] as bool?) ?? false,
      );
}

class FuenteAsistente {
  final String documento;
  final String titulo;

  const FuenteAsistente({required this.documento, required this.titulo});

  factory FuenteAsistente.fromJson(Map<String, dynamic> json) => FuenteAsistente(
        documento: (json['documento'] as String?) ?? '',
        titulo: (json['titulo'] as String?) ?? '',
      );
}

/// Acción que la app puede ejecutar: ver_folio, abrir_rastreo,
/// programar_envio (con arreglo_id) o disenar_arreglo.
class AccionAsistente {
  final String tipo;
  final String etiqueta;
  final String? folio;
  final int? arregloId;

  const AccionAsistente({required this.tipo, required this.etiqueta, this.folio, this.arregloId});

  factory AccionAsistente.fromJson(Map<String, dynamic> json) => AccionAsistente(
        tipo: (json['tipo'] as String?) ?? '',
        etiqueta: (json['etiqueta'] as String?) ?? '',
        folio: json['folio'] as String?,
        arregloId: (json['arreglo_id'] as num?)?.toInt(),
      );
}

/// Un mensaje en la conversación (del comprador o del asistente).
class MensajeChat {
  final bool delComprador;
  final String texto;
  final RespuestaAsistente? respuesta;

  /// Si la petición falló: el mensaje original para reintentar.
  final String? reintentar;

  const MensajeChat.comprador(this.texto)
      : delComprador = true,
        respuesta = null,
        reintentar = null;

  MensajeChat.asistente(RespuestaAsistente r)
      : delComprador = false,
        texto = r.respuesta,
        respuesta = r,
        reintentar = null;

  const MensajeChat.error(this.texto, {required String this.reintentar})
      : delComprador = false,
        respuesta = null;
}
