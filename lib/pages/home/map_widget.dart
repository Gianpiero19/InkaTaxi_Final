import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:app_inka_taxi/pages/services/directions_service.dart';
import 'package:app_inka_taxi/pages/services/route_simulator_service.dart';

class MapWidget extends StatefulWidget {
  final bool showUserLocation;
  final LatLng? initialCameraPosition;
  final Set<Marker>? markers;
  final Set<Polyline>? polylines;
  final Function(GoogleMapController)? onMapCreated;
  final Function(LatLng)? onTap;
  final Function(LatLng)? onLocationSelected;
  final LatLng? selectedOrigin;
  final LatLng? selectedDestination;
  final bool showRoute;
  final Stream<LatLng>? locationStream;
  final bool interactive;
  final VoidCallback? onClearRoute;
  final Function(Map<String, dynamic>)? onRouteInfoUpdated;
  final Function(bool)? onLoadingStateChanged;
  final Map<String, dynamic>? routeInfo;

  const MapWidget({
    super.key,
    this.showUserLocation = true,
    this.initialCameraPosition,
    this.markers,
    this.polylines,
    this.onMapCreated,
    this.onTap,
    this.onLocationSelected,
    this.selectedOrigin,
    this.selectedDestination,
    this.showRoute = false,
    this.locationStream,
    this.interactive = true,
    this.onClearRoute,
    this.onRouteInfoUpdated,
    this.onLoadingStateChanged,
    this.routeInfo,
  });

  @override
  State<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends State<MapWidget> {
  final Completer<GoogleMapController> _controller = Completer();
  LatLng _currentLocation = const LatLng(-7.161249, -78.510796);
  bool _isLoading = true;
  String _locationName = 'Cajamarca, Perú';
  StreamSubscription<Position>? _locationSubscription;
  StreamSubscription<LatLng>? _customLocationSubscription;
  bool _hasFittedBounds = false;

  // Variables para la ruta
  DirectionsResponse? _currentRoute;
  bool _isLoadingRoute = false;

  // Variables mejoradas para manejo de estado
  bool _isMapReady = false;
  bool _shouldRecalculateRoute = false;

  // Coordenadas de lugares importantes en Cajamarca
  static const LatLng _cajamarcaCenter = LatLng(-7.161249, -78.510796);

  @override
  void initState() {
    super.initState();
    _initializeLocation();
    _setupLocationStream();

    // Programar recálculo después de que el mapa esté listo
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _shouldRecalculateRoute = true;
        _recalculateRouteIfNeeded();
      }
    });
  }

  @override
  void didUpdateWidget(covariant MapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Si tenemos nueva información de ruta, cargarla
    if (widget.routeInfo != oldWidget.routeInfo &&
        widget.routeInfo != null &&
        widget.routeInfo!.isNotEmpty) {
      _loadRouteFromInfo();
    }

    // Obtener nueva ruta cuando cambian las selecciones
    if ((widget.selectedOrigin != oldWidget.selectedOrigin ||
        widget.selectedDestination != oldWidget.selectedDestination) &&
        widget.selectedOrigin != null &&
        widget.selectedDestination != null) {

      // Esperar a que el mapa esté listo
      if (_isMapReady) {
        _getRouteDirections();
        _hasFittedBounds = false;
      } else {
        _shouldRecalculateRoute = true;
      }
    } else if (widget.selectedOrigin == null || widget.selectedDestination == null) {
      // Limpiar ruta si se quitan las selecciones
      setState(() {
        _currentRoute = null;
      });
    }
  }

  void _recalculateRouteIfNeeded() {
    if (!_isMapReady || !_shouldRecalculateRoute) return;

    if (widget.selectedOrigin != null &&
        widget.selectedDestination != null &&
        _currentRoute == null) {
      print('🔄 Recalculando ruta en mapa listo...');
      _getRouteDirections();
    }
    _shouldRecalculateRoute = false;
  }

  void _loadRouteFromInfo() {
    if (widget.routeInfo == null || widget.routeInfo!.isEmpty) return;

    print('🔄 Cargando ruta desde información existente');

    // Si ya tenemos una ruta calculada, no hacer nada
    if (_currentRoute != null) return;

    // Si tenemos origen y destino, podemos recrear la ruta visualmente
    if (widget.selectedOrigin != null && widget.selectedDestination != null) {
      // Esperar a que el mapa esté listo
      if (_isMapReady) {
        _getRouteDirections();
      } else {
        _shouldRecalculateRoute = true;
      }
    }
  }

  Future<void> _getRouteDirections() async {
    if (widget.selectedOrigin == null || widget.selectedDestination == null) return;

    print('🚀 Iniciando cálculo de ruta...');
    print('📍 Origen: ${widget.selectedOrigin}');
    print('🎯 Destino: ${widget.selectedDestination}');

    setState(() {
      _isLoadingRoute = true;
    });

    try {
      // Primero intentar con la API real
      final directions = await DirectionsService.getRouteDirections(
        origin: widget.selectedOrigin!,
        destination: widget.selectedDestination!,
      );

      if (directions != null) {
        // ✅ API real funcionó
        print('✅ API real funcionó, mostrando ruta');
        if (mounted) {
          setState(() {
            _currentRoute = directions;
            _isLoadingRoute = false;
          });
          _fitBoundsToRoute();
          _notifyRouteInfoUpdated({
            'distanceText': directions.distanceText,
            'timeText': directions.durationText,
            'distance': directions.distance,
            'duration': directions.duration,
          });
        }
      } else {
        // ❌ API real falló, usar simulador
        print('🔄 API real falló, usando ruta simulada');
        final simulatedRoute = await RouteSimulatorService.getSimulatedRoute(
          origin: widget.selectedOrigin!,
          destination: widget.selectedDestination!,
        );

        if (mounted) {
          setState(() {
            _currentRoute = DirectionsResponse(
              polylinePoints: simulatedRoute.polylinePoints,
              distance: simulatedRoute.distance,
              duration: simulatedRoute.duration,
              distanceText: simulatedRoute.distanceText,
              durationText: simulatedRoute.durationText,
            );
            _isLoadingRoute = false;
          });
          _fitBoundsToRoute();
          _notifyRouteInfoUpdated({
            'distanceText': simulatedRoute.distanceText,
            'timeText': simulatedRoute.durationText,
            'distance': simulatedRoute.distance,
            'duration': simulatedRoute.duration,
          });
        }
      }
    } catch (e) {
      print('💥 Error en ambos servicios de ruta: $e');
      if (mounted) {
        setState(() {
          _isLoadingRoute = false;
        });
      }
      _notifyRouteInfoUpdated(null);
    }
  }

  void _notifyRouteInfoUpdated(Map<String, dynamic>? routeInfo) {
    if (widget.onRouteInfoUpdated != null) {
      widget.onRouteInfoUpdated!(routeInfo ?? {});
    }
  }

  void _setupLocationStream() {
    if (widget.locationStream != null) {
      _customLocationSubscription = widget.locationStream!.listen((newLocation) {
        if (mounted) {
          setState(() {
            _currentLocation = newLocation;
          });
          _updateCameraPosition(newLocation);
        }
      });
    }
  }

  void _notifyLoadingState() {
    if (widget.onLoadingStateChanged != null) {
      widget.onLoadingStateChanged!(_isLoading);
    }
  }

  Future<void> _initializeLocation() async {
    try {
      // Verificar permisos
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _isLoading = false);
          _notifyLoadingState();
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() => _isLoading = false);
        _notifyLoadingState();
        return;
      }

      if (!serviceEnabled) {
        setState(() => _isLoading = false);
        _notifyLoadingState();
        return;
      }

      // Obtener ubicación actual
      if (widget.showUserLocation) {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        setState(() {
          _currentLocation = LatLng(position.latitude, position.longitude);
        });

        // Obtener nombre de la ubicación
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        if (placemarks.isNotEmpty) {
          Placemark place = placemarks.first;
          setState(() {
            _locationName = '${place.street ?? place.locality}, ${place.administrativeArea}';
          });
        }

        // Iniciar seguimiento en tiempo real
        _startLocationTracking();
      } else if (widget.initialCameraPosition != null) {
        _currentLocation = widget.initialCameraPosition!;
      }

      setState(() => _isLoading = false);
      _notifyLoadingState();
    } catch (e) {
      print('Error obteniendo ubicación: $e');
      setState(() => _isLoading = false);
      _notifyLoadingState();
    }
  }

  void _startLocationTracking() {
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position position) {
      if (mounted) {
        setState(() {
          _currentLocation = LatLng(position.latitude, position.longitude);
        });
        _updateCameraPosition(_currentLocation);
      }
    });
  }

  Future<void> _updateCameraPosition(LatLng newLocation) async {
    try {
      final GoogleMapController controller = await _controller.future;
      await controller.animateCamera(
        CameraUpdate.newLatLng(newLocation),
      );
    } catch (e) {
      print('Error actualizando cámara: $e');
    }
  }

  Future<void> _animateToLocation(LatLng location) async {
    final GoogleMapController controller = await _controller.future;
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: location,
          zoom: 15,
        ),
      ),
    );
  }

  Future<void> _fitBoundsToRoute() async {
    if (_currentRoute == null || _currentRoute!.polylinePoints.isEmpty) return;
    if (_hasFittedBounds) return;

    final GoogleMapController controller = await _controller.future;

    // Calcular bounds basados en todos los puntos de la polyline
    double minLat = _currentRoute!.polylinePoints.first.latitude;
    double maxLat = _currentRoute!.polylinePoints.first.latitude;
    double minLng = _currentRoute!.polylinePoints.first.longitude;
    double maxLng = _currentRoute!.polylinePoints.first.longitude;

    for (final point in _currentRoute!.polylinePoints) {
      if (point.latitude < minLat) minLat = point.latitude;
      if (point.latitude > maxLat) maxLat = point.latitude;
      if (point.longitude < minLng) minLng = point.longitude;
      if (point.longitude > maxLng) maxLng = point.longitude;
    }

    LatLngBounds bounds = LatLngBounds(
      southwest: LatLng(minLat - 0.005, minLng - 0.005),
      northeast: LatLng(maxLat + 0.005, maxLng + 0.005),
    );

    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 100),
    );

    _hasFittedBounds = true;
  }

  Set<Marker> _getMarkers() {
    Set<Marker> markers = {};

    // Marcador de ubicación actual
    if (widget.showUserLocation) {
      markers.add(
        Marker(
          markerId: const MarkerId('current_location'),
          position: _currentLocation,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
          infoWindow: InfoWindow(
            title: 'Tu ubicación',
            snippet: _locationName,
          ),
        ),
      );
    }

    // Marcador de origen seleccionado
    if (widget.selectedOrigin != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected_origin'),
          position: widget.selectedOrigin!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: const InfoWindow(title: 'Origen seleccionado'),
        ),
      );
    }

    // Marcador de destino seleccionado
    if (widget.selectedDestination != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected_destination'),
          position: widget.selectedDestination!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
          infoWindow: const InfoWindow(title: 'Destino seleccionado'),
        ),
      );
    }

    // Agregar marcadores personalizados
    if (widget.markers != null) {
      markers.addAll(widget.markers!);
    }

    return markers;
  }

  Set<Polyline> _getPolylines() {
    Set<Polyline> polylines = {};

    // Mostrar ruta incluso si showRoute es true pero _currentRoute es null
    if (widget.showRoute && widget.selectedOrigin != null && widget.selectedDestination != null) {
      // Si tenemos una ruta calculada, mostrarla
      if (_currentRoute != null && _currentRoute!.polylinePoints.isNotEmpty) {
        print('🎨 Dibujando ${_currentRoute!.polylinePoints.length} puntos en el mapa');

        // Línea principal BLANCA
        polylines.add(
          Polyline(
            polylineId: const PolylineId('route'),
            color: Colors.white,
            width: 6,
            points: _currentRoute!.polylinePoints,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            jointType: JointType.round,
          ),
        );

        // Línea de borde AZUL para contraste
        polylines.add(
          Polyline(
            polylineId: const PolylineId('route_border'),
            color: Colors.blue.withOpacity(0.7),
            width: 8,
            points: _currentRoute!.polylinePoints,
            jointType: JointType.round,
          ),
        );
      } else if (_isLoadingRoute) {
        // Mostrar ruta temporal mientras se calcula
        print('⏳ Mostrando ruta temporal mientras se calcula...');
        polylines.add(
          Polyline(
            polylineId: const PolylineId('temp_route'),
            color: Colors.grey.withOpacity(0.5),
            width: 4,
            points: [widget.selectedOrigin!, widget.selectedDestination!],
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        );
      }
    } else {
      print('⚠️ No hay puntos de ruta para dibujar');
    }

    if (widget.polylines != null) {
      polylines.addAll(widget.polylines!);
    }

    return polylines;
  }

  void _onMapTap(LatLng position) {
    if (widget.onLocationSelected != null) {
      widget.onLocationSelected!(position);
    } else if (widget.onTap != null) {
      widget.onTap!(position);
    }
  }

  void _clearRoute() {
    setState(() {
      _currentRoute = null;
      _hasFittedBounds = false;
    });
    if (widget.onClearRoute != null) {
      widget.onClearRoute!();
    }
  }

  String _getRouteInfo() {
    if (_currentRoute == null) {
      return '-- km -- min';
    }

    return '${_currentRoute!.distanceText} • ${_currentRoute!.durationText}';
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _customLocationSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Color(0xFFD4AF37)),
            const SizedBox(height: 16),
            Text(
              'Cargando mapa...',
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _currentLocation,
            zoom: widget.showUserLocation ? 15 : 12,
          ),
          onMapCreated: (GoogleMapController controller) {
            _controller.complete(controller);

            // Marcar mapa como listo y recalcular rutas
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                setState(() {
                  _isMapReady = true;
                });
                _recalculateRouteIfNeeded();
              }
            });

            if (widget.onMapCreated != null) {
              widget.onMapCreated!(controller);
            }
          },
          onTap: _onMapTap,
          markers: _getMarkers(),
          polylines: _getPolylines(),
          myLocationEnabled: widget.showUserLocation,
          myLocationButtonEnabled: false,
          compassEnabled: true,
          zoomControlsEnabled: widget.interactive,
          mapType: MapType.normal,
          trafficEnabled: true,
          buildingsEnabled: true,
          scrollGesturesEnabled: widget.interactive,
          zoomGesturesEnabled: widget.interactive,
          rotateGesturesEnabled: widget.interactive,
          tiltGesturesEnabled: widget.interactive,
          style: _getMapStyle(),
        ),

        // Botón de centrar en ubicación actual
        if (widget.showUserLocation)
          Positioned(
            bottom: widget.interactive ? 490 : 560,
            right: 20,
            child: Container(
              width: 50,
              height: 50,
              child: FloatingActionButton(
                onPressed: () => _animateToLocation(_currentLocation),
                backgroundColor: const Color(0xFFD4AF37),
                child: const Icon(Icons.my_location, color: Colors.black, size: 28),
              ),
            ),
          ),

        // Botón de centrar en Cajamarca
        if (widget.interactive)
          Positioned(
            bottom: widget.interactive ? 547 : 560,
            right: 20,
            child: Container(
              width: 50,
              height: 50,
              child: FloatingActionButton(
                onPressed: () => _animateToLocation(_cajamarcaCenter),
                backgroundColor: const Color(0xFF1A1A1A),
                child: const Icon(Icons.location_city, color: Color(0xFFD4AF37), size: 28),
              ),
            ),
          ),

        // Indicador de ubicación
        if (widget.showUserLocation && widget.interactive)
          Positioned(
            top: 40,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A).withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Color(0xFFD4AF37), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _locationName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Información de la ruta si está visible
        if (widget.selectedOrigin != null && widget.selectedDestination != null)
          Positioned(
            top: widget.interactive ? 100 : 40,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A).withOpacity(0.9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD4AF37)),
              ),
              child: Row(
                children: [
                  if (_isLoadingRoute)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFFD4AF37),
                      ),
                    )
                  else
                    const Icon(Icons.route, color: Color(0xFFD4AF37), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isLoadingRoute ? 'Calculando ruta...' : 'Ruta activa',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          _isLoadingRoute ? 'Obteniendo mejor ruta...' : _getRouteInfo(),
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: _clearRoute,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  String _getMapStyle() {
    return '''
    [
      {
        "elementType": "geometry",
        "stylers": [{"color": "#1d2c4d"}]
      },
      {
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#8ec3b9"}]
      },
      {
        "elementType": "labels.text.stroke",
        "stylers": [{"color": "#1a3646"}]
      },
      {
        "featureType": "administrative.country",
        "elementType": "geometry.stroke",
        "stylers": [{"color": "#4b6878"}]
      },
      {
        "featureType": "administrative.land_parcel",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#64779e"}]
      },
      {
        "featureType": "administrative.province",
        "elementType": "geometry.stroke",
        "stylers": [{"color": "#4b6878"}]
      },
      {
        "featureType": "landscape.man_made",
        "elementType": "geometry.stroke",
        "stylers": [{"color": "#334e87"}]
      },
      {
        "featureType": "landscape.natural",
        "elementType": "geometry",
        "stylers": [{"color": "#023e58"}]
      },
      {
        "featureType": "poi",
        "elementType": "geometry",
        "stylers": [{"color": "#283d6a"}]
      },
      {
        "featureType": "poi",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#6f9ba5"}]
      },
      {
        "featureType": "poi",
        "elementType": "labels.text.stroke",
        "stylers": [{"color": "#1d2c4d"}]
      },
      {
        "featureType": "poi.park",
        "elementType": "geometry.fill",
        "stylers": [{"color": "#023e58"}]
      },
      {
        "featureType": "poi.park",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#3C7680"}]
      },
      {
        "featureType": "road",
        "elementType": "geometry",
        "stylers": [{"color": "#304a7d"}]
      },
      {
        "featureType": "road",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#98a5be"}]
      },
      {
        "featureType": "road",
        "elementType": "labels.text.stroke",
        "stylers": [{"color": "#1d2c4d"}]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry",
        "stylers": [{"color": "#2c6675"}]
      },
      {
        "featureType": "road.highway",
        "elementType": "geometry.stroke",
        "stylers": [{"color": "#255763"}]
      },
      {
        "featureType": "road.highway",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#b0d5ce"}]
      },
      {
        "featureType": "road.highway",
        "elementType": "labels.text.stroke",
        "stylers": [{"color": "#023e58"}]
      },
      {
        "featureType": "transit",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#98a5be"}]
      },
      {
        "featureType": "transit",
        "elementType": "labels.text.stroke",
        "stylers": [{"color": "#1d2c4d"}]
      },
      {
        "featureType": "transit.line",
        "elementType": "geometry.fill",
        "stylers": [{"color": "#283d6a"}]
      },
      {
        "featureType": "transit.station",
        "elementType": "geometry",
        "stylers": [{"color": "#3a4762"}]
      },
      {
        "featureType": "water",
        "elementType": "geometry",
        "stylers": [{"color": "#0e1626"}]
      },
      {
        "featureType": "water",
        "elementType": "labels.text.fill",
        "stylers": [{"color": "#4e6d70"}]
      }
    ]
    ''';
  }
}