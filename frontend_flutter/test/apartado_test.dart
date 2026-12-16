import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rentas_herramientas_app/screens/recomendador_screen.dart';

void main() {
  testWidgets('Un reintento conserva la clave y un nuevo apartado la renueva',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final claves = <String?>[];
    final dias = <int>[];

    Future<http.Response> responder(http.Request request) async {
      switch (request.url.path) {
        case '/api/categorias/':
          return http.Response('{"categorias":[]}', 200);
        case '/api/recomendar/':
          return http.Response(
            '{"herramienta_id":1,"eleccion":"Taladro","stock":3,"precio_dia":50}',
            200,
          );
        case '/api/rentas/':
          claves.add(request.headers['Idempotency-Key']);
          dias.add(jsonDecode(request.body)['duracion_dias'] as int);
          if (claves.length == 1) {
            throw http.ClientException('Respuesta perdida');
          }
          return http.Response('{"folio":1,"estado":"Registrado"}', 200);
        default:
          throw StateError(request.url.path);
      }
    }

    Future<void> pulsar(String texto) async {
      await tester.ensureVisible(find.text(texto));
      await tester.tap(find.text(texto));
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(home: RecomendadorScreen()));
      await tester.pumpAndSettle();
      await pulsar('Consultar recomendación');
      expect(find.text('Confirmar apartado'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '5');
      await tester.pumpAndSettle();
      expect(find.text('Confirmar apartado'), findsNothing);
      await pulsar('Consultar recomendación');
      await tester.enterText(find.byType(TextField).last, 'Ana');
      await pulsar('Confirmar apartado');
      await pulsar('Confirmar apartado');
      expect(find.text('¡Apartado Confirmado!'), findsOneWidget);
      await pulsar('Hacer otra consulta / apartado');
      await pulsar('Consultar recomendación');
      await tester.enterText(find.byType(TextField).last, 'Ana');
      await pulsar('Confirmar apartado');
    }, () => MockClient(responder));

    expect(dias, [5, 5, 5]);
    expect(claves[0], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(claves[1], claves[0]);
    expect(claves[2], isNot(claves[0]));
  });
}
