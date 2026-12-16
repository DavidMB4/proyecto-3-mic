import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/herramienta.dart';
import '../models/recomendacion.dart';
import '../models/renta.dart';

class ApiService {
  // En Web es 127.0.0.1, en Emulador Android es 10.0.2.2 para conectar al backend en la PC
  static String _resolverBaseUrlPorDefecto() {
    if (kIsWeb) {
      return 'http://127.0.0.1:8000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static String baseUrl = _resolverBaseUrlPorDefecto();

  static void setBaseUrl(String newUrl) {
    baseUrl = newUrl.endsWith('/') ? newUrl.substring(0, newUrl.length - 1) : newUrl;
  }

  // formatear errores para que no salgan textos raros en ingles
  static String formatearError(dynamic e) {
    final str = e.toString();
    if (str.contains('ClientException') ||
        str.contains('Failed to fetch') ||
        str.contains('Connection refused') ||
        str.contains('SocketException') ||
        str.contains('NetworkException')) {
      return 'No se pudo conectar con el servidor. Inténtelo más tarde.';
    }
    if (str.contains('TimeoutException')) {
      return 'El servidor tardó en responder. Por favor intente de nuevo.';
    }
    if (str.startsWith('Exception: ')) {
      return str.substring(11);
    }
    return 'Ocurrió un problema de conexión. Inténtelo más tarde.';
  }

  // categorias y subcategorias
  static Future<List<Map<String, dynamic>>> getCategorias() async {
    try {
      final uri = Uri.parse('$baseUrl/api/categorias/');
      final response = await http.get(uri).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        final List lista = data['categorias'] as List? ?? [];
        return lista.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } else {
        throw Exception('No se pudieron cargar las categorías.');
      }
    } catch (e) {
      debugPrint('Error getCategorias: $e');
      throw Exception(formatearError(e));
    }
  }

  // catalogo
  static Future<List<Herramienta>> getCatalogo({String? categoria}) async {
    try {
      final uri = Uri.parse('$baseUrl/api/catalogo/${categoria != null ? '?categoria=$categoria' : ''}');
      final response = await http.get(uri).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        final List lista = data['catalogo'] as List? ?? [];
        return lista.map((item) => Herramienta.fromJson(item as Map<String, dynamic>)).toList();
      } else {
        throw Exception('No se pudo obtener el catálogo. Inténtelo más tarde.');
      }
    } catch (e) {
      debugPrint('Error getCatalogo: $e');
      throw Exception(formatearError(e));
    }
  }

  // recomendacion
  static Future<Recomendacion> pedirRecomendacion(Map<String, dynamic> trabajo) async {
    try {
      final uri = Uri.parse('$baseUrl/api/recomendar/');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode(trabajo),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        return Recomendacion.fromJson(data as Map<String, dynamic>);
      } else {
        final error = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(error['error'] ?? 'No se pudo procesar la recomendación. Inténtelo más tarde.');
      }
    } catch (e) {
      debugPrint('Error pedirRecomendacion: $e');
      throw Exception(formatearError(e));
    }
  }

  // registrar renta
  static Future<Renta> registrarRenta(
    Map<String, dynamic> rentaData, {
    required String claveIdempotencia,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/api/rentas/');
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Idempotency-Key': claveIdempotencia,
        },
        body: json.encode(rentaData),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        return Renta.fromJson(data as Map<String, dynamic>);
      } else {
        final error = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(error['error'] ?? 'No se pudo registrar la renta. Inténtelo más tarde.');
      }
    } catch (e) {
      debugPrint('Error registrarRenta: $e');
      throw Exception(formatearError(e));
    }
  }

  // consultar por folio
  static Future<Renta> consultarFolio(dynamic folio) async {
    try {
      final folioStr = folio.toString().trim();
      final uri = Uri.parse('$baseUrl/api/rentas/$folioStr/');
      final response = await http.get(uri).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        return Renta.fromJson(data as Map<String, dynamic>);
      } else if (response.statusCode == 404) {
        throw Exception('No se encontró ninguna renta con el folio $folioStr.');
      } else {
        final error = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(error['error'] ?? 'No se pudo consultar el folio. Inténtelo más tarde.');
      }
    } catch (e) {
      debugPrint('Error consultarFolio: $e');
      throw Exception(formatearError(e));
    }
  }

  // devolver renta y liberar stock
  static Future<Renta> devolverRenta(dynamic folio) async {
    try {
      final folioStr = folio.toString().trim();
      final uri = Uri.parse('$baseUrl/api/rentas/$folioStr/devolver/');
      final response = await http.post(uri).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        return Renta.fromJson(data as Map<String, dynamic>);
      } else {
        final error = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(error['error'] ?? 'No se pudo registrar la devolución.');
      }
    } catch (e) {
      debugPrint('Error devolverRenta: $e');
      throw Exception(formatearError(e));
    }
  }

  // chat del asistente
  static Future<Map<String, String>> preguntarAsistente(String mensaje) async {
    try {
      final uri = Uri.parse('$baseUrl/api/asistente/');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'mensaje': mensaje}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(utf8.decode(response.bodyBytes));
        return {
          'intencion': data['intencion']?.toString() ?? '',
          'respuesta': data['respuesta']?.toString() ?? '',
        };
      } else {
        final error = json.decode(utf8.decode(response.bodyBytes));
        throw Exception(error['error'] ?? 'Error al contactar al asistente.');
      }
    } catch (e) {
      debugPrint('Error preguntarAsistente: $e');
      throw Exception(formatearError(e));
    }
  }
}
