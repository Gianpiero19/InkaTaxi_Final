import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:math';

class RouteSimulatorService {
  static Future<SimulatedRouteResponse> getSimulatedRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    await Future.delayed(const Duration(seconds: 1));

    final points = _generateRealisticRoute(origin, destination);
    final distance = _calculateDistance(origin, destination);
    final duration = (distance * 2.5).toInt();

    print('🔄 Usando ruta simulada');
    print('📍 Puntos simulados: ${points.length}');
    print('📏 Distancia simulada: ${distance.toStringAsFixed(1)} km');

    return SimulatedRouteResponse(
      polylinePoints: points,
      distance: distance,
      duration: duration.toDouble(),
      distanceText: '${distance.toStringAsFixed(1)} km',
      durationText: '$duration min',
    );
  }

  static List<LatLng> _generateRealisticRoute(LatLng origin, LatLng destination) {
    List<LatLng> points = [origin];

    double latDiff = destination.latitude - origin.latitude;
    double lngDiff = destination.longitude - origin.longitude;

    int segments = 15;

    for (int i = 1; i < segments; i++) {
      double progress = i / segments;

      double baseLat = origin.latitude + latDiff * progress;
      double baseLng = origin.longitude + lngDiff * progress;

      double curveIntensity = 0.002;
      double sinCurve = sin(progress * pi * 2) * curveIntensity;
      double cosCurve = cos(progress * pi * 1.5) * curveIntensity * 0.7;

      if (i % 4 == 0) {
        baseLat += sinCurve;
        baseLng -= cosCurve;
      } else if (i % 4 == 1) {
        baseLat -= sinCurve * 0.8;
        baseLng += cosCurve * 1.2;
      } else if (i % 4 == 2) {
        baseLat += sinCurve * 1.1;
        baseLng += cosCurve * 0.9;
      } else {
        baseLat -= sinCurve * 0.6;
        baseLng -= cosCurve * 0.8;
      }

      points.add(LatLng(baseLat, baseLng));
    }

    points.add(destination);
    return points;
  }

  static double _calculateDistance(LatLng point1, LatLng point2) {
    var p = 0.017453292519943295;
    var a = 0.5 - cos((point2.latitude - point1.latitude) * p) / 2 +
        cos(point1.latitude * p) * cos(point2.latitude * p) *
            (1 - cos((point2.longitude - point1.longitude) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }
}

class SimulatedRouteResponse {
  final List<LatLng> polylinePoints;
  final double distance;
  final double duration;
  final String distanceText;
  final String durationText;

  SimulatedRouteResponse({
    required this.polylinePoints,
    required this.distance,
    required this.duration,
    required this.distanceText,
    required this.durationText,
  });
}