import 'package:geolocator/geolocator.dart';

import '../models/traslado.dart';

/// Resultado de pedir la ubicación: el origen, o el motivo por el que no hay.
class ResultadoUbicacion {
  final Origen? origen;
  final String mensaje;

  const ResultadoUbicacion(this.origen, this.mensaje);
}

/// Único lugar que habla con el GPS (paquete geolocator). Si no hay permiso o
/// servicio, devuelve origen null y el backend usa la ubicación actual
/// aproximada de la conexión (por IP).
class UbicacionService {
  static const _espera = Duration(seconds: 8);

  Future<ResultadoUbicacion> obtener() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const ResultadoUbicacion(null, 'La ubicación del dispositivo está apagada.');
      }
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
        return const ResultadoUbicacion(null, 'No se dio permiso de ubicación.');
      }
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _espera,
        ),
      );
      return ResultadoUbicacion(
        Origen(posicion.latitude, posicion.longitude),
        'Tu ubicación actual (${posicion.latitude.toStringAsFixed(4)}, '
        '${posicion.longitude.toStringAsFixed(4)})',
      );
    } catch (_) {
      // Sin GPS, sin señal o plataforma sin soporte: no es un error fatal.
      final ultima = await _ultimaConocida();
      if (ultima != null) {
        return ResultadoUbicacion(ultima, 'Tu última ubicación conocida');
      }
      return const ResultadoUbicacion(null, 'No se pudo obtener tu ubicación.');
    }
  }

  /// Posiciones en tiempo real mientras alguien escuche (se actualiza cada
  /// vez que el dispositivo se mueve ~20 m). Llamar después de [obtener],
  /// que ya pidió el permiso. Si el GPS falla, el stream emite el error.
  Stream<Origen> seguir() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 20,
      ),
    ).map((p) => Origen(p.latitude, p.longitude));
  }

  Future<Origen?> _ultimaConocida() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      return p == null ? null : Origen(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }
}
