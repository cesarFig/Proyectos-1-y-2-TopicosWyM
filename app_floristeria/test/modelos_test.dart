import 'package:app_floristeria/models/arreglo.dart';
import 'package:app_floristeria/models/recomendacion.dart';
import 'package:app_floristeria/models/traslado.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Arreglo.fromJson', () {
    test('convierte el JSON del catálogo, con 0/1 como booleanos', () {
      final a = Arreglo.fromJson({
        'id': 8,
        'nombre': 'Ramo Girasol y Hortensia',
        'tipo_arreglo': 'ramo',
        'flor_principal': 'girasol',
        'flor_secundaria': 'hortensia',
        'num_tallos': 8,
        'altura_cm': 50.0,
        'ancho_cm': 35,
        'peso_kg': 1.3,
        'florero_vidrio': 0,
        'incluye_agua': 1,
        'precio_mxn': 520.0,
        'descripcion': 'Girasoles con hortensia blanca.',
      });
      expect(a.id, 8);
      expect(a.florSecundaria, 'hortensia');
      expect(a.anchoCm, 35.0);
      expect(a.floreroVidrio, isFalse);
      expect(a.incluyeAgua, isTrue);
      expect(a.precioMxn, 520.0);
    });
  });

  group('Recomendacion.fromJson', () {
    // Respuesta real (recortada) del backend para el caso de corrección.
    final json = <String, dynamic>{
      'nivel': 'fragil',
      'motivo': 'árbol de decisión, confianza 0%; se descartó estandar por las reglas del negocio',
      'modelo': 'arbol',
      'modelo_nombre': 'Árbol de decisión',
      'preferido_por_modelo': 'estandar',
      'confianza': 0.0,
      'corregido_por_reglas': true,
      'ranking': [
        {'nivel': 'estandar', 'confianza': 1.0},
        {'nivel': 'fragil', 'confianza': 0.0},
      ],
      'descartados': [
        {
          'nivel': 'estandar',
          'confianza': 1.0,
          'razon': 'flor delicada con más de 30 °C y más de 10 km; se deshidrata sin clima',
        },
      ],
      'proceso': [
        {'paso': 1, 'titulo': 'Arreglo recibido', 'detalle': '...'},
        {'paso': 6, 'titulo': 'La estrategia del nivel arma el plan', 'detalle': '...'},
      ],
      'plan': {
        'nivel': 'fragil',
        'minutos': 36,
        'vehiculo': 'camioneta con clima',
        'empaque': 'caja rígida con separadores y papel de seda',
        'costo_extra_mxn': 80,
        'indicacion': 'manejo suave, arreglo fijo y sin apilar',
      },
      'folio': 'B326E069',
      'arreglo_id': null,
      'entradas': {'distancia_km': 15.0, 'temperatura_c': 32.0},
    };

    test('lee nivel, corrección, ranking, plan y folio', () {
      final r = Recomendacion.fromJson(json);
      expect(r.folio, 'B326E069');
      expect(r.esFragil, isTrue);
      expect(r.preferidoPorModelo, 'estandar');
      expect(r.corregidoPorReglas, isTrue);
      expect(r.ranking.first.nivel, 'estandar');
      expect(r.ranking.first.confianza, 1.0);
      expect(r.reglaAplicada, contains('flor delicada'));
      expect(r.proceso.map((p) => p.paso), [1, 6]);
      expect(r.plan!.minutos, 36);
      expect(r.plan!.costoExtraMxn, 80.0);
      expect(r.entradas['temperatura_c'], 32.0);
    });

    test('lee la ruta y el clima calculados desde la dirección', () {
      final r = Recomendacion.fromJson({
        ...json,
        'medidas_estimadas': ['altura_cm', 'ancho_cm', 'peso_kg', 'valor_mxn'],
        'traslado': {
          'direccion': 'Xochimilco, CDMX',
          'direccion_encontrada': 'Xochimilco, Ciudad de México, México',
          'destino': {'lat': 19.26, 'lon': -99.10},
          'origen': {'lat': 19.43, 'lon': -99.13, 'descripcion': 'ubicación actual del dispositivo'},
          'distancia_km': 21.18,
          'metodo_distancia': 'ruta en auto (OSRM)',
          'zona_destino': 'periferia',
          'hora_entrega': 15,
          'fecha_entrega': '2026-11-27',
          'clima': 'lluvia',
          'temperatura_c': 10.3,
          'codigo_clima': 61,
        },
      });
      expect(r.traslado!.distanciaKm, 21.18);
      expect(r.traslado!.horaEntrega, 15);
      expect(r.traslado!.origenDescripcion, 'ubicación actual del dispositivo');
      expect(r.medidasEstimadas, hasLength(4));
      expect(Recomendacion.fromJson(json).traslado, isNull);
    });

    test('Medidas.fromJson del estimador', () {
      final m = Medidas.fromJson(
          {'altura_cm': 61.2, 'ancho_cm': 35.9, 'peso_kg': 1.55, 'valor_mxn': 440, 'ancho_aproximado': true});
      expect(m.valorMxn, 440.0);
      expect(m.toJson()['ancho_cm'], 35.9);
    });

    test('acepta la respuesta de consulta por folio (sin proceso ni modelo_nombre)', () {
      final r = Recomendacion.fromJson({
        'folio': 'A1B2C3D4',
        'arreglo': {'id': 3, 'nombre': 'Florero de Tulipanes Holandeses'},
        'entradas': <String, dynamic>{},
        'nivel': 'estandar',
        'preferido_por_modelo': 'estandar',
        'confianza': 0.82,
        'corregido_por_reglas': false,
        'motivo': 'árbol de decisión, confianza 82%',
        'ranking': [],
        'descartados': [],
        'plan': {'minutos': 10, 'vehiculo': 'moto con caja', 'empaque': 'papel kraft',
                 'costo_extra_mxn': 0, 'indicacion': 'ruta directa por avenidas'},
        'creado': '2026-11-16T01:59:33.443439+00:00',
      });
      expect(r.proceso, isEmpty);
      expect(r.reglaAplicada, isNull);
      expect(r.nombreArreglo, 'Florero de Tulipanes Holandeses');
      expect(r.creado!.toUtc().year, 2026);
      expect(r.modeloNombre, 'Árbol de decisión');
    });
  });
}
