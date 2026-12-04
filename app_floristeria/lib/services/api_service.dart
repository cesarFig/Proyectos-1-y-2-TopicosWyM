import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/arreglo.dart';
import '../models/asistente.dart';
import '../models/recomendacion.dart';
import '../models/traslado.dart';

/// Error que las pantallas pueden mostrar tal cual al usuario.
class ApiException implements Exception {
  final String mensaje;
  final int? status;

  const ApiException(this.mensaje, {this.status});

  @override
  String toString() => mensaje;
}

/// Repositorio de la API de Django. Es el ÚNICO archivo que usa `http`:
/// las pantallas piden objetos (Arreglo, Recomendacion) y no saben de URLs,
/// códigos de estado ni JSON.
class ApiService {
  static const Duration tiempoLimite = Duration(seconds: 10);

  /// Ruta y clima consultan mapa, rutas y pronóstico en internet: más margen.
  static const Duration tiempoLimiteServicios = Duration(seconds: 20);

  final Config config;
  final http.Client _cliente;

  ApiService(this.config, {http.Client? cliente}) : _cliente = cliente ?? http.Client();

  Uri _uri(String ruta, [Map<String, String>? query]) =>
      Uri.parse('${config.baseUrl}/traslados/api/$ruta').replace(queryParameters: query);

  Future<List<Arreglo>> listarArreglos({String q = ''}) async {
    final datos = await _get(_uri('arreglos/', q.trim().isEmpty ? null : {'q': q.trim()}));
    final lista = (datos['arreglos'] as List).cast<Map<String, dynamic>>();
    return lista.map(Arreglo.fromJson).toList();
  }

  Future<Arreglo> obtenerArreglo(int id) async {
    return Arreglo.fromJson(await _get(_uri('arreglos/$id/')));
  }

  /// Altura, ancho aproximado, peso y valor según la composición del arreglo.
  Future<Medidas> estimar(Map<String, dynamic> composicion) async {
    final query = composicion.map((k, v) => MapEntry(k, '$v'));
    return Medidas.fromJson(await _get(_uri('estimar/', query)));
  }

  /// Dirección del cliente → distancia, zona, clima, temperatura y hora.
  /// Sin [origen] el backend sale desde la florería configurada.
  Future<Traslado> calcularTraslado(String direccion, {Origen? origen}) async {
    final datos = await _enviar(
      () => _post('traslado/', {'direccion': direccion, 'origen': ?origen?.toJson()}),
      limite: tiempoLimiteServicios,
    );
    return Traslado.fromJson(datos);
  }

  /// [entradas] trae la composición (o los 15 campos) y, si se quiere que el
  /// backend calcule el traslado, `direccion` y `origen`. [arregloId] es
  /// opcional y liga el envío con el catálogo.
  Future<Recomendacion> recomendar(Map<String, dynamic> entradas, {int? arregloId}) async {
    final cuerpo = {...entradas, 'arreglo_id': ?arregloId};
    final datos = await _enviar(() => _post('recomendar/', cuerpo), limite: tiempoLimiteServicios);
    return Recomendacion.fromJson(datos);
  }

  Future<http.Response> _post(String ruta, Map<String, dynamic> cuerpo) => _cliente.post(
        _uri(ruta),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(cuerpo),
      );

  /// Pregunta al asistente del comprador. [folioContexto] es el último folio
  /// de la conversación (para «¿y por qué salió frágil?»).
  Future<RespuestaAsistente> preguntarAsistente(String mensaje, {String? folioContexto}) async {
    final datos = await _enviar(
      () => _post('asistente/', {'mensaje': mensaje, 'folio_contexto': ?folioContexto}),
    );
    return RespuestaAsistente.fromJson(datos);
  }

  Future<Recomendacion> consultarEnvio(String folio) async {
    final limpio = folio.trim().toUpperCase();
    return Recomendacion.fromJson(await _get(_uri('envios/${Uri.encodeComponent(limpio)}/')));
  }

  Future<Map<String, dynamic>> _get(Uri uri) => _enviar(() => _cliente.get(uri));

  /// Centraliza timeout, errores de red y errores del backend.
  Future<Map<String, dynamic>> _enviar(
    Future<http.Response> Function() peticion, {
    Duration limite = tiempoLimite,
  }) async {
    final http.Response respuesta;
    try {
      respuesta = await peticion().timeout(limite);
    } on TimeoutException {
      throw ApiException(
        'El servidor tardó más de ${limite.inSeconds} s en responder. '
        'Revisa que Django siga corriendo y tenga internet.',
      );
    } on SocketException {
      throw ApiException(
        'No hay conexión con ${config.baseUrl}. ¿Está corriendo runserver 0.0.0.0:8000 '
        'y la URL de Ajustes es la correcta?',
      );
    } on http.ClientException catch (error) {
      throw ApiException('No se pudo conectar con ${config.baseUrl}: ${error.message}');
    }

    final Map<String, dynamic> datos;
    try {
      final decodificado = jsonDecode(utf8.decode(respuesta.bodyBytes));
      datos = decodificado is Map<String, dynamic> ? decodificado : {'datos': decodificado};
    } on FormatException {
      throw ApiException(
        'El servidor respondió algo que no es JSON (HTTP ${respuesta.statusCode}).',
        status: respuesta.statusCode,
      );
    }

    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) return datos;
    throw ApiException(_mensajeDeError(datos, respuesta.statusCode), status: respuesta.statusCode);
  }

  /// Arma el texto a partir del "error" del backend y sus detalles.
  static String _mensajeDeError(Map<String, dynamic> datos, int status) {
    final error = datos['error']?.toString() ?? 'Error HTTP $status';
    final campos = datos['campos'];
    if (campos is List && campos.isNotEmpty) return '$error: ${campos.join(', ')}';
    final opciones = datos['opciones'];
    if (opciones is List && opciones.isNotEmpty) {
      return '$error (opciones: ${opciones.join(', ')})';
    }
    return error;
  }
}
