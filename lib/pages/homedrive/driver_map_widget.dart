import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DriverMapWidget extends StatefulWidget {
  final bool isOnline;
  final bool hasActiveRide;
  final Map<String, dynamic>? currentRide;
  final VoidCallback onToggleOnline;
  final Function(Map<String, dynamic>) onRideAccepted;
  final VoidCallback onRideCompleted;
  final Function(String) onRideStatusChanged;
  final Function(bool)? onLoadingStateChanged;

  const DriverMapWidget({
    super.key,
    required this.isOnline,
    required this.hasActiveRide,
    this.currentRide,
    required this.onToggleOnline,
    required this.onRideAccepted,
    required this.onRideCompleted,
    required this.onRideStatusChanged,
    this.onLoadingStateChanged,
  });

  @override
  State<DriverMapWidget> createState() => _DriverMapWidgetState();
}

class _DriverMapWidgetState extends State<DriverMapWidget> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  final Set<Polyline> _polylines = {};

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  void _initializeMap() {
    if (widget.hasActiveRide && widget.currentRide != null) {
      _showActiveRideOnMap();
    }
  }

  void _showActiveRideOnMap() {
    // Simular ubicaciones para el viaje activo
    final pickupLatLng = const LatLng(-7.161249, -78.510796);
    final destinationLatLng = const LatLng(-7.158000, -78.515000);

    setState(() {
      _markers.clear();
      _polylines.clear();

      // Marcador de pickup
      _markers.add(
        Marker(
          markerId: const MarkerId('pickup'),
          position: pickupLatLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: const InfoWindow(title: 'Punto de Recogida'),
        ),
      );

      // Marcador de destino
      _markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: destinationLatLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: const InfoWindow(title: 'Destino'),
        ),
      );

      // Ruta simulada
      _polylines.add(
        Polyline(
          polylineId: const PolylineId('route'),
          points: [pickupLatLng, destinationLatLng],
          color: Colors.blue,
          width: 4,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: const CameraPosition(
            target: LatLng(-7.161249, -78.510796),
            zoom: 14,
          ),
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          markers: _markers,
          polylines: _polylines,
          onMapCreated: (GoogleMapController controller) {
            _mapController = controller;
            widget.onLoadingStateChanged?.call(false);
          },
        ),

        // Botón de centrar en ubicación
        Positioned(
          bottom: 120,
          right: 20,
          child: FloatingActionButton(
            onPressed: () {
              _mapController?.animateCamera(
                CameraUpdate.newLatLng(const LatLng(-7.161249, -78.510796)),
              );
            },
            backgroundColor: Colors.white,
            child: const Icon(Icons.my_location, color: Colors.black),
          ),
        ),
      ],
    );
  }
}