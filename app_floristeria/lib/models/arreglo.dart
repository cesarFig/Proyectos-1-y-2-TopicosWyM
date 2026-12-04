/// Un arreglo del catálogo (GET /traslados/api/arreglos/).
class Arreglo {
  final int id;
  final String nombre;
  final String tipoArreglo;
  final String florPrincipal;
  final String florSecundaria;
  final int numTallos;
  final double alturaCm;
  final double anchoCm;
  final double pesoKg;
  final bool floreroVidrio;
  final bool incluyeAgua;
  final double precioMxn;
  final String descripcion;

  /// Foto del arreglo (se captura en el admin). Vacía = placeholder.
  final String imagenUrl;

  const Arreglo({
    this.imagenUrl = '',
    required this.id,
    required this.nombre,
    required this.tipoArreglo,
    required this.florPrincipal,
    required this.florSecundaria,
    required this.numTallos,
    required this.alturaCm,
    required this.anchoCm,
    required this.pesoKg,
    required this.floreroVidrio,
    required this.incluyeAgua,
    required this.precioMxn,
    this.descripcion = '',
  });

  factory Arreglo.fromJson(Map<String, dynamic> json) {
    return Arreglo(
      id: (json['id'] as num).toInt(),
      nombre: json['nombre'] as String,
      tipoArreglo: json['tipo_arreglo'] as String,
      florPrincipal: json['flor_principal'] as String,
      florSecundaria: (json['flor_secundaria'] as String?) ?? 'ninguna',
      numTallos: (json['num_tallos'] as num).toInt(),
      alturaCm: (json['altura_cm'] as num).toDouble(),
      anchoCm: (json['ancho_cm'] as num).toDouble(),
      pesoKg: (json['peso_kg'] as num).toDouble(),
      floreroVidrio: _comoBool(json['florero_vidrio']),
      incluyeAgua: _comoBool(json['incluye_agua']),
      precioMxn: (json['precio_mxn'] as num).toDouble(),
      descripcion: (json['descripcion'] as String?) ?? '',
      imagenUrl: (json['imagen_url'] as String?) ?? '',
    );
  }

  /// El backend manda 0/1, pero también aceptamos true/false.
  static bool _comoBool(dynamic valor) => valor == true || valor == 1 || valor == 1.0;
}

/// Opciones válidas de los campos de texto (las mismas que valida Django).
class Opciones {
  static const tiposArreglo = ['ramo', 'caja', 'centro_mesa', 'maceta', 'corona'];
  static const floresPrincipales = [
    'rosa', 'orquidea', 'tulipan', 'girasol', 'lilium', 'suculenta',
  ];
  static const floresSecundarias = [
    'ninguna', 'nube', 'eucalipto', 'helecho', 'clavel', 'alstroemeria',
    'lisianthus', 'hortensia', 'orquidea',
  ];
  static const zonas = ['centro', 'periferia', 'rural'];
  static const climas = ['soleado', 'nublado', 'lluvia'];

  /// 'centro_mesa' → 'Centro mesa'
  static String bonito(String clave) {
    final texto = clave.replaceAll('_', ' ');
    return texto.isEmpty ? texto : texto[0].toUpperCase() + texto.substring(1);
  }
}
