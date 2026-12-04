import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración global de la app: hoy solo la URL del backend Django.
///
/// Es un ChangeNotifier que se comparte con `provider`; la pantalla de ajustes
/// la cambia y la guarda con shared_preferences.
class Config extends ChangeNotifier {
  /// 10.0.2.2 es la PC anfitriona vista desde el emulador de Android.
  static const String baseUrlPorDefecto = 'http://10.0.2.2:8000';
  static const String _clave = 'base_url';

  /// Atajos que se ofrecen en la pantalla de ajustes.
  static const Map<String, String> sugerencias = {
    'Emulador Android': 'http://10.0.2.2:8000',
    'Misma PC (web / Windows)': 'http://127.0.0.1:8000',
    'Celular físico (IP de la PC)': 'http://192.168.1.100:8000',
  };

  Config({String? baseUrl}) : _baseUrl = baseUrl ?? baseUrlPorDefecto;

  String _baseUrl;
  String get baseUrl => _baseUrl;

  /// Lee la URL guardada (si hay) al arrancar la app.
  static Future<Config> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    return Config(baseUrl: prefs.getString(_clave));
  }

  Future<void> guardar(String url) async {
    _baseUrl = normalizar(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, _baseUrl);
    notifyListeners();
  }

  Future<void> restablecer() => guardar(baseUrlPorDefecto);

  /// Quita espacios y la diagonal final: 'http://x:8000/' → 'http://x:8000'.
  static String normalizar(String url) {
    var limpia = url.trim();
    while (limpia.endsWith('/')) {
      limpia = limpia.substring(0, limpia.length - 1);
    }
    return limpia;
  }

  /// null si la URL parece válida; si no, el mensaje de error.
  static String? validar(String? url) {
    final texto = normalizar(url ?? '');
    final uri = Uri.tryParse(texto);
    if (texto.isEmpty) return 'Escribe la URL del servidor';
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      return 'Debe empezar con http:// o https:// e incluir el host';
    }
    return null;
  }
}
