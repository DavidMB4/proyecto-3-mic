import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rentas_herramientas_app/screens/asistente_screen.dart';
import 'package:rentas_herramientas_app/screens/catalogo_screen.dart';
import 'package:rentas_herramientas_app/screens/recomendador_screen.dart';
import 'package:rentas_herramientas_app/theme/app_theme.dart';

Map<String, dynamic> _herramienta(
        int id, String nombre, String cat, int stock, double precio) =>
    {
      'id': id,
      'nombre': nombre,
      'marca': 'Truper',
      'categoria_nombre': cat,
      'subcategoria_nombre': 'Sub $cat',
      'nivel_riesgo': 'medio',
      'nivel_riesgo_label': 'Medio',
      'precio_dia': precio,
      'deposito_garantia': 500,
      'stock': stock,
    };

http.Response _json(Object datos) =>
    http.Response.bytes(utf8.encode(jsonEncode(datos)), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});

Widget _app(Widget pantalla) =>
    MaterialApp(theme: AppTema.claro(), home: Scaffold(body: pantalla));

void main() {
  testWidgets('El catálogo filtra por categoría y por disponibilidad',
      (tester) async {
    final catalogo = {
      'catalogo': [
        _herramienta(1, 'Taladro', 'Construcción', 3, 160),
        _herramienta(2, 'Sierra', 'Carpintería', 0, 170),
        _herramienta(3, 'Lijadora', 'Carpintería', 2, 120),
      ],
    };
    await http.runWithClient(() async {
      await tester.pumpWidget(_app(const CatalogoScreen()));
      await tester.pumpAndSettle();
    }, () => MockClient((_) async => _json(catalogo)));

    expect(find.text('3 herramientas'), findsOneWidget);
    await tester.tap(find.text('Carpintería'));
    await tester.pumpAndSettle();
    expect(find.text('2 herramientas en Carpintería'), findsOneWidget);
    expect(find.text('Taladro'), findsNothing);

    await tester.tap(find.text('Solo disponibles'));
    await tester.pumpAndSettle();
    expect(find.text('Lijadora'), findsOneWidget);
    expect(find.text('Sierra'), findsNothing);
  });

  testWidgets('Una sugerencia del asistente se envía como pregunta',
      (tester) async {
    final preguntas = <String>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(_app(const AsistenteScreen()));
      await tester.tap(find.text('¿Cómo consulto mi folio?'));
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              preguntas.add(
                  jsonDecode(utf8.decode(request.bodyBytes))['mensaje']
                      as String);
              return _json({
                'intencion': 'rastreo_folio',
                'respuesta': 'Ve a Buscar Folio.'
              });
            }));

    expect(preguntas, ['¿Cómo consulto mi folio?']);
    expect(find.text('Ve a Buscar Folio.'), findsOneWidget);
    expect(find.text('Prueba con'), findsNothing);
  });

  testWidgets('El recomendador cabe en un teléfono angosto sin desbordes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await http.runWithClient(() async {
      await tester.pumpWidget(_app(const RecomendadorScreen()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Consultar recomendación'));
      await tester.tap(find.text('Consultar recomendación'));
      await tester.pumpAndSettle();
    },
        () => MockClient((request) async {
              if (request.url.path == '/api/categorias/') {
                return http.Response('{"categorias":[]}', 200);
              }
              return _json({
                'herramienta_id': 1,
                'eleccion': 'Rotomartillo Industrial SDS Max 1600W',
                'marca': 'Bosch',
                'gama': 'Profesional',
                'potencia': '1600W',
                'alimentacion': 'Eléctrica',
                'nivel_riesgo': 'Alto',
                'stock': 2,
                'precio_dia': 520,
                'deposito_garantia': 1800,
                'confianza': 0.62,
                'epp_requerido': 'Lentes, guantes y tapones auditivos',
                'motivo': 'Ajustado por reglas de seguridad.',
                'corregido_por_reglas': true,
                'preferido_por_modelo': 'Otro',
                'ranking': [
                  {
                    'herramienta_id': 2,
                    'opcion': 'Rotomartillo Eléctrico SDS Plus 1100W',
                    'confianza': 0.3,
                    'stock': 0,
                    'precio_dia': 340
                  },
                ],
              });
            }));

    expect(find.text('Ajustado por seguridad / stock'), findsOneWidget);
    expect(find.text('Confirmar apartado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
