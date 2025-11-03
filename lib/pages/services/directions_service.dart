import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DirectionsService {
  static const String _baseUrl = 'https://maps.googleapis.com/maps/api/directions/json';
  static const String _apiKey = 'AIzaSyDbK_eK8LedYbIcWIDHwroNua4TnEvxjC0';

  static Future<DirectionsResponse?> getRouteDirections({
    required LatLng origin,
    required LatLng destination,
  }) async {
    try {
      final Uri url = Uri.parse(
          '$_baseUrl?'
              'origin=${origin.latitude},${origin.longitude}&'
              'destination=${destination.latitude},${destination.longitude}&'
              'key=$_apiKey'
      );

      print('🔍 URL de Directions API: $url');

      final response = await http.get(url);

      print('📡 Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        print('🎯 Status de la API: ${data['status']}');

        if (data['status'] == 'OK') {
          print('✅ Ruta obtenida exitosamente');
          return DirectionsResponse.fromMap(data);
        } else {
          print('❌ Error en Directions API: ${data['status']}');
          print('📝 Error message: ${data['error_message']}');
          return null;
        }
      } else {
        print('❌ Error HTTP: ${response.statusCode}');
        print('📄 Response body: ${response.body}');
        return null;
      }
    } catch (e) {
      print('💥 Exception: $e');
      return null;
    }
  }
}

class DirectionsResponse {
  final List<LatLng> polylinePoints;
  final double distance;
  final double duration;
  final String distanceText;
  final String durationText;

  DirectionsResponse({
    required this.polylinePoints,
    required this.distance,
    required this.duration,
    required this.distanceText,
    required this.durationText,
  });

  factory DirectionsResponse.fromMap(Map<String, dynamic> map) {
    final route = map['routes'][0];
    final leg = route['legs'][0];

    final points = _decodePolyline(route['overview_polyline']['points']);

    print('📍 Puntos decodificados: ${points.length}');
    print('📏 Distancia: ${leg['distance']['text']}');
    print('⏱️ Duración: ${leg['duration']['text']}');

    return DirectionsResponse(
      polylinePoints: points,
      distance: leg['distance']['value'].toDouble(),
      duration: leg['duration']['value'].toDouble(),
      distanceText: leg['distance']['text'],
      durationText: leg['duration']['text'],
    );
  }

  static List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng(lat / 1E5, lng / 1E5));
    }

    return points;
  }
}