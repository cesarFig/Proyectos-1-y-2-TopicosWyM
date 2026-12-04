import 'dart:convert';
import 'dart:io';

import 'package:app_floristeria/config.dart';
import 'package:app_floristeria/main.dart';
import 'package:app_floristeria/services/api_service.dart';
import 'package:app_floristeria/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResp(Object datos, int status) => http.Response.bytes(
      utf8.encode(jsonEncode(datos)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const arregloJson = {
  'id': 1,
  'nombre': 'Ramo Clásico de 12 Rosas Rojas',
  'tipo_arreglo': 'ramo',
  'flor_principal': 'rosa',
  'flor_secundaria': 'nube',
  'num_tallos': 12,
  'altura_cm': 55.0,
  'ancho_cm': 30.0,
  'peso_kg': 1.2,
  'florero_vidrio': 0,
  'incluye_agua': 0,
  'precio_mxn': 650.0,
  'descripcion': '',
};

void main() {
  final config = Config(baseUrl: 'http://servidor.test:8000');

  test('arma la URL de búsqueda y convierte la lista', () async {
    late Uri pedida;
    final api = ApiService(config, cliente: MockClient((req) async {
      pedida = req.url;
      return jsonResp({'total': 1, 'arreglos': [arregloJson]}, 200);
    }));
    final arreglos = await api.listarArreglos(q: ' rosa ');
    expect(pedida.toString(), 'http://servidor.test:8000/traslados/api/arreglos/?q=rosa');
    expect(arreglos.single.nombre, 'Ramo Clásico de 12 Rosas Rojas');
  });

  test('un 400 muestra el "error" del backend con los campos', () async {
    final api = ApiService(config, cliente: MockClient((_) async =>
        jsonResp({'error': 'faltan campos', 'campos': ['clima', 'peso_kg']}, 400)));
    expect(
      () => api.recomendar({'distancia_km': 3}),
      throwsA(isA<ApiException>()
          .having((e) => e.status, 'status', 400)
          .having((e) => e.mensaje, 'mensaje', 'faltan campos: clima, peso_kg')),
    );
  });

  test('SocketException se traduce a un mensaje de conexión', () async {
    final api = ApiService(config, cliente: MockClient((_) async {
      throw const SocketException('sin red');
    }));
    expect(
      () => api.consultarEnvio('abc'),
      throwsA(isA<ApiException>()
          .having((e) => e.mensaje, 'mensaje', contains('No hay conexión'))),
    );
  });

  testWidgets('el catálogo muestra los arreglos del servidor', (tester) async {
    Tema.fuentesDeInternet = false; // sin descargas de Google Fonts en pruebas
    final api = ApiService(config, cliente: MockClient((_) async =>
        jsonResp({'total': 1, 'arreglos': [arregloJson]}, 200)));
    await tester.pumpWidget(AppFloristeria(config: config, api: api));
    expect(find.text('Cargando catálogo…'), findsOneWidget);
    await tester.pumpAndSettle();
    // La tarjeta del catálogo muestra el nombre en mayúsculas (estilo boutique).
    expect(find.text('Ramo Clásico de 12 Rosas Rojas'.toUpperCase()), findsOneWidget);
  });
}
