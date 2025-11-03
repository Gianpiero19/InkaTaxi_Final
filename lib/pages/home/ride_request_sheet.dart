import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:app_inka_taxi/pages/home/map_widget.dart';
import 'package:app_inka_taxi/pages/services/ride_services.dart';
import 'package:app_inka_taxi/pages/services/ride_state_service.dart';
import 'package:app_inka_taxi/pages/ride/driver_list_screen.dart';
import 'package:app_inka_taxi/pages/ride/driver_matching_screen.dart';
import 'package:app_inka_taxi/pages/ride/review_screen.dart';
import 'package:app_inka_taxi/pages/services/services_emergency.dart';

class RideRequestSheet extends StatefulWidget {
  final ScrollController scrollController;
  final Function(double)? onSizeChanged;
  final LatLng? selectedOrigin;
  final LatLng? selectedDestination;
  final Function(LatLng, bool)? onLocationSelected;
  final VoidCallback? onClearRoute;
  final Map<String, dynamic>? routeInfo;

  const RideRequestSheet({
    super.key,
    required this.scrollController,
    this.onSizeChanged,
    this.selectedOrigin,
    this.selectedDestination,
    this.onLocationSelected,
    this.onClearRoute,
    this.routeInfo,
  });

  @override
  State<RideRequestSheet> createState() => _RideRequestSheetState();
}

class _RideRequestSheetState extends State<RideRequestSheet> {
  final TextEditingController _fromController = TextEditingController();
  final TextEditingController _toController = TextEditingController();
  bool _showPriceNegotiation = false;
  double _suggestedPrice = 0.0;
  int _selectedService = 0;

  // Variables para ubicaciones
  LatLng? _selectedOrigin;
  LatLng? _selectedDestination;
  String _originAddress = 'Seleccionar origen';
  String _destinationAddress = '¿A dónde vas?';

  // Lista de conductores disponibles
  List<Driver> _availableDrivers = [];

  // Variables para el cronómetro
  Timer? _rideTimer;
  int _elapsedSeconds = 0;
  int _estimatedRideTime = 0; // Tiempo estimado en segundos
  bool _showReviewButton = false;

  // Servicios disponibles - DISEÑO OPTIMIZADO
  final List<Map<String, dynamic>> _services = [
    {
      'name': 'Taxi Ejecutivo',
      'type': 'taxi',
      'icon': Icons.directions_car_rounded,
      'basePrice': 3.0,
      'pricePerKm': 2.0,
      'minPrice': 5.0,
      'description': 'Máxima comodidad y seguridad',
      'capacity': '4 pasajeros',
      'rating': '4.9★',
      'features': ['Aire acondicionado', 'Conductor verificado'],
      'gradient': [Color(0xFF667eea), Color(0xFF764ba2)],
    },
    {
      'name': 'Moto Taxi',
      'type': 'moto',
      'icon': Icons.electric_moped_rounded,
      'basePrice': 2.0,
      'pricePerKm': 1.5,
      'minPrice': 3.0,
      'description': 'Rápido y económico',
      'capacity': '1 pasajero',
      'rating': '4.8★',
      'features': ['Entrega rápida', 'Tráfico ágil'],
      'gradient': [Color(0xFF11998e), Color(0xFF38ef7d)],
    },
  ];

  // Lista para almacenar precios calculados para cada servicio
  List<double> _calculatedPrices = [];

  // Referencias de Firebase
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _initializeCurrentLocation();
    _calculatedPrices = List.generate(_services.length, (index) => _services[index]['minPrice']);
    _selectedOrigin = widget.selectedOrigin;
    _selectedDestination = widget.selectedDestination;

    // Recuperar precios calculados del estado si existen
    _recoverCalculatedPrices();

    if (_selectedOrigin != null && _selectedDestination != null) {
      _updateAllPrices();
    }

    // Inicializar el countdown si hay un viaje activo
    _initializeActiveRide();
  }

  void _recoverCalculatedPrices() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    if (rideState.calculatedPrices.isNotEmpty) {
      setState(() {
        _calculatedPrices = List.from(rideState.calculatedPrices);
        if (_calculatedPrices.isNotEmpty) {
          _suggestedPrice = _calculatedPrices[_selectedService];
        }
      });
    }
  }

  void _initializeActiveRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    if (rideState.isRideActive) {
      // Recuperar el tiempo transcurrido del viaje desde el estado
      if (rideState.currentRide?.rideStartedAt != null) {
        final now = DateTime.now();
        final startedAt = rideState.currentRide!.rideStartedAt!;
        _elapsedSeconds = now.difference(startedAt).inSeconds;

        // Calcular tiempo estimado basado en la distancia
        final routeInfo = _getRouteInfo();
        _estimatedRideTime = _calculateEstimatedTime(routeInfo);

        // Verificar si ya se completó el tiempo estimado
        if (_elapsedSeconds >= _estimatedRideTime) {
          _showReviewButton = true;
        }

        // Si el viaje está en progreso, iniciar el cronómetro
        if (rideState.currentRide?.status == RideStatus.in_progress) {
          _startRideTimer();
        }
      }
    }
  }

  @override
  void dispose() {
    _rideTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant RideRequestSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedOrigin != oldWidget.selectedOrigin) {
      _selectedOrigin = widget.selectedOrigin;
      if (_selectedOrigin != null) {
        _getAddressFromLatLng(_selectedOrigin!, true);
      }
    }
    if (widget.selectedDestination != oldWidget.selectedDestination) {
      _selectedDestination = widget.selectedDestination;
      if (_selectedDestination != null) {
        _getAddressFromLatLng(_selectedDestination!, false);
      }
    }

    if ((widget.selectedOrigin != oldWidget.selectedOrigin ||
        widget.selectedDestination != oldWidget.selectedDestination) &&
        _selectedOrigin != null && _selectedDestination != null) {
      _updateAllPrices();
    }
  }

  // ========== MÉTODOS PARA EL CRONÓMETRO ==========

  // Método para calcular el tiempo estimado en segundos
  int _calculateEstimatedTime(Map<String, dynamic> routeInfo) {
    try {
      // Extraer minutos del texto del tiempo (ej: "15 min" -> 15)
      String timeText = routeInfo['time'] ?? '0 min';
      RegExp regex = RegExp(r'(\d+)');
      Match? match = regex.firstMatch(timeText);
      if (match != null) {
        int minutes = int.parse(match.group(1)!);
        return minutes * 60; // Convertir a segundos
      }
    } catch (e) {
      print('Error calculando tiempo estimado: $e');
    }

    // Valor por defecto: 10 minutos
    return 10 * 60;
  }

  // Método para iniciar el cronómetro
  void _startRideTimer() {
    _rideTimer?.cancel();
    _rideTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _elapsedSeconds++;

          // Verificar si el tiempo estimado se ha cumplido
          if (_estimatedRideTime > 0 && _elapsedSeconds >= _estimatedRideTime && !_showReviewButton) {
            _showReviewButton = true;
            _simulateDriverCompletedRide();
          }
        });
      }
    });
  }

  // Método para detener el cronómetro
  void _stopRideTimer() {
    _rideTimer?.cancel();
    _rideTimer = null;
  }

  // Método para formatear el tiempo del cronómetro
  String _formatRideTime(int seconds) {
    int hours = seconds ~/ 3600;
    int minutes = (seconds % 3600) ~/ 60;
    int remainingSeconds = seconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
    } else {
      return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
    }
  }

  // Simulación de que el conductor finaliza la ruta
  void _simulateDriverCompletedRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    if (rideState.currentRide?.status == RideStatus.in_progress) {
      print('🚗 Conductor ha finalizado la ruta automáticamente');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('¡Hemos llegado a destino! El conductor ha finalizado el viaje.'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // Widget para mostrar información de tiempo
  Widget _buildTimeInfoItem(String title, String time, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(height: 4),
        Text(
          title,
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          time,
          style: GoogleFonts.poppins(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ========== MÉTODOS PARA CÁLCULO DE PRECIOS ==========

  double _calculatePriceForService(int serviceIndex) {
    if (_selectedOrigin == null || _selectedDestination == null) {
      return _services[serviceIndex]['minPrice'];
    }

    final service = _services[serviceIndex];
    final double distance = _getRouteDistance();

    double calculatedPrice = service['basePrice'] + (distance * service['pricePerKm']);

    if (calculatedPrice < service['minPrice']) {
      calculatedPrice = service['minPrice'];
    }

    calculatedPrice = (calculatedPrice * 2).round() / 2;
    return calculatedPrice;
  }

  void _updateAllPrices() {
    setState(() {
      for (int i = 0; i < _services.length; i++) {
        _calculatedPrices[i] = _calculatePriceForService(i);
      }
      _suggestedPrice = _calculatedPrices[_selectedService];

      // Guardar precios calculados en el estado
      final rideState = Provider.of<RideStateService>(context, listen: false);
      rideState.setCalculatedPrices(_calculatedPrices);
    });
  }

  double _getRouteDistance() {
    if (widget.routeInfo != null && widget.routeInfo!['distance'] != null) {
      String distanceText = widget.routeInfo!['distanceText'] ?? '0 km';
      RegExp regex = RegExp(r'(\d+\.?\d*)');
      Match? match = regex.firstMatch(distanceText);
      if (match != null) {
        return double.parse(match.group(1)!);
      }
    }

    if (_selectedOrigin != null && _selectedDestination != null) {
      double straightDistance = _calculateStraightDistance(_selectedOrigin!, _selectedDestination!);
      return straightDistance * 1.4;
    }

    return 0.0;
  }

  double _calculateStraightDistance(LatLng point1, LatLng point2) {
    var p = 0.017453292519943295;
    var a = 0.5 - cos((point2.latitude - point1.latitude) * p) / 2 +
        cos(point1.latitude * p) * cos(point2.latitude * p) *
            (1 - cos((point2.longitude - point1.longitude) * p)) / 2;
    return 12742 * asin(sqrt(a));
  }

  void _updateSuggestedPrice() {
    setState(() {
      _suggestedPrice = _calculatedPrices[_selectedService];
    });
  }

  // ========== MÉTODOS PARA SEGUIMIENTO DE VIAJE ==========

  void _requestRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    final routeInfo = _getRouteInfo();
    final currentPrice = _calculatedPrices.isNotEmpty ? _calculatedPrices[_selectedService] : _services[_selectedService]['minPrice'];

    final newRide = RideRequest(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      passengerId: _currentUser?.uid ?? 'current_user',
      origin: _originAddress,
      destination: _destinationAddress,
      distance: double.parse(routeInfo['distance'].replaceAll(' km', '')),
      serviceType: _services[_selectedService]['name'],
      price: currentPrice,
      status: RideStatus.pending,
      createdAt: DateTime.now(),
      isPriceProposal: false,
    );

    rideState.setCurrentRide(newRide);
    rideState.setPriceProposal(false);

    _simulateDriverSearch();
  }

  void _sendPriceProposal() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    final routeInfo = _getRouteInfo();

    final newRide = RideRequest(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      passengerId: _currentUser?.uid ?? 'current_user',
      origin: _originAddress,
      destination: _destinationAddress,
      distance: double.parse(routeInfo['distance'].replaceAll(' km', '')),
      serviceType: _services[_selectedService]['name'],
      price: _suggestedPrice,
      status: RideStatus.pending,
      createdAt: DateTime.now(),
      isPriceProposal: true,
    );

    rideState.setCurrentRide(newRide);
    rideState.setPriceProposal(true);
    setState(() {
      _showPriceNegotiation = false;
    });

    _simulateDriverSearch();
  }

  void _simulateDriverSearch() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(rideState.isPriceProposal
            ? 'Buscando conductor para tu oferta de S/ ${_suggestedPrice.toStringAsFixed(1)}...'
            : 'Buscando conductor...'),
        backgroundColor: const Color(0xFFD4AF37),
        duration: const Duration(seconds: 2),
      ),
    );

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && rideState.currentRide != null && rideState.currentRide!.status == RideStatus.pending) {
        _showDriverFound();
      }
    });
  }

  void _showDriverFound() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    final random = Random();

    // Generar múltiples conductores (entre 1 y 3)
    int driverCount = 1 + random.nextInt(3); // 1-3 conductores

    _availableDrivers = List.generate(driverCount, (index) {
      final estimatedArrival = 1 + random.nextInt(2); // 1-2 minutos
      return Driver(
        id: 'driver_${index + 1}',
        name: _getRandomDriverName(index),
        photoUrl: _getRandomDriverPhoto(index),
        carModel: _getRandomCarModel(index),
        licensePlate: _getRandomLicensePlate(index),
        rating: 4.5 + random.nextDouble() * 0.5, // 4.5 - 5.0
        completedRides: 50 + random.nextInt(200), // 50-250 viajes
        phoneNumber: '+51 9${80000000 + random.nextInt(9999999)}',
        estimatedArrival: estimatedArrival,
      );
    });

    print('🚗 ${_availableDrivers.length} conductores encontrados');

    // Si solo hay un conductor, mostrar directamente su perfil
    if (_availableDrivers.length == 1) {
      _showDriverProfile(_availableDrivers.first);
    } else {
      // Si hay múltiples conductores, mostrar la lista
      _showDriverList();
    }
  }

  // Método para mostrar lista de conductores
  void _showDriverList() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DriverListScreen(
        drivers: _availableDrivers,
        onDriverSelected: (Driver selectedDriver) {
          Navigator.pop(context); // Cerrar la lista
          _showDriverProfile(selectedDriver); // Mostrar perfil del conductor seleccionado
        },
      ),
    );
  }

  // Métodos auxiliares para generar datos aleatorios
  String _getRandomDriverName(int index) {
    final names = ['Juan Pérez', 'María García', 'Carlos López', 'Ana Martínez', 'Luis Rodríguez'];
    return names[index % names.length];
  }

  String _getRandomDriverPhoto(int index) {
    final photos = [
      'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150&h=150&fit=crop&crop=face',
      'https://images.unsplash.com/photo-1494790108755-2616b612b786?w=150&h=150&fit=crop&crop=face',
      'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=150&h=150&fit=crop&crop=face',
      'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150&h=150&fit=crop&crop=face',
    ];
    return photos[index % photos.length];
  }

  String _getRandomCarModel(int index) {
    final models = [
      'Toyota Corolla 2022',
      'Nissan Sentra 2021',
      'Hyundai Accent 2020',
      'Kia Rio 2021',
      'Suzuki Swift 2022'
    ];
    return models[index % models.length];
  }

  String _getRandomLicensePlate(int index) {
    final letters = ['ABC', 'DEF', 'GHI', 'JKL', 'MNO'];
    final numbers = ['123', '456', '789', '012', '345'];
    return '${letters[index % letters.length]}-${numbers[index % numbers.length]}';
  }

  void _showDriverProfile(Driver driver) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DriverProfileSheet(
        driver: driver,
        onAccept: () {
          Navigator.pop(context);
          _acceptRide(driver);
        },
        onReject: () {
          Navigator.pop(context);
          // Si hay múltiples conductores, volver a mostrar la lista
          if (_availableDrivers.length > 1) {
            _showDriverList();
          } else {
            _rejectRide();
          }
        },
      ),
    );
  }

  void _acceptRide(Driver driver) {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    final updatedRide = rideState.currentRide!.copyWith(
      driver: driver,
      status: RideStatus.accepted,
      acceptedAt: DateTime.now(),
    );

    rideState.setCurrentRide(updatedRide);

    final estimatedArrivalMinutes = driver.estimatedArrival;
    rideState.startArrivalCountdown(estimatedArrivalMinutes);

    print('✅ Viaje aceptado con conductor: ${driver.name}');
    print('⏱️ Countdown iniciado: $estimatedArrivalMinutes minutos');

    _showRideAccepted();
  }

  void _driverArrived() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    final updatedRide = rideState.currentRide!.copyWith(
      status: RideStatus.driver_arrived,
      driverArrivedAt: DateTime.now(),
    );

    rideState.setCurrentRide(updatedRide);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('¡El conductor ha llegado!'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _startRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    // Calcular tiempo estimado basado en la distancia
    final routeInfo = _getRouteInfo();
    _estimatedRideTime = _calculateEstimatedTime(routeInfo);

    // Iniciar el cronómetro
    _startRideTimer();

    final updatedRide = rideState.currentRide!.copyWith(
      status: RideStatus.in_progress,
      rideStartedAt: DateTime.now(),
    );

    rideState.setCurrentRide(updatedRide);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('¡Viaje iniciado!'),
        backgroundColor: Colors.blue,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _completeRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    // Detener el cronómetro
    _stopRideTimer();

    final updatedRide = rideState.currentRide!.copyWith(
      status: RideStatus.completed,
      completedAt: DateTime.now(),
    );

    rideState.setCurrentRide(updatedRide);
    rideState.setRideActive(false);

    // ✅ GUARDAR EN FIREBASE
    _saveRideToFirebase(updatedRide);

    _showReviewAndPaymentScreen();
  }

  void _showReviewAndPaymentScreen() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewScreen(
          ride: rideState.currentRide!,
          onReviewSubmitted: (rating, comment, newRideCount) {
            if (rideState.currentRide!.driver != null) {
              final newRating = ((rideState.currentRide!.driver!.rating * (rideState.currentRide!.driver!.completedRides - 1)) + rating) /
                  rideState.currentRide!.driver!.completedRides;

              final updatedRide = rideState.currentRide!.copyWith(
                driver: rideState.currentRide!.driver!.copyWith(
                  rating: newRating,
                  completedRides: newRideCount,
                ),
              );

              rideState.setCurrentRide(updatedRide);
            }

            // Después de la reseña, mostrar pantalla de pago
            _showPaymentScreen();
          },
        ),
      ),
    );
  }

  void _showPaymentScreen() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text(
          'Pago del Viaje',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'Total a pagar',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'S/ ${rideState.currentRide!.price.toStringAsFixed(1)}',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFFD4AF37),
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildPaymentOption('Efectivo', Icons.money, true),
            _buildPaymentOption('Tarjeta de Crédito', Icons.credit_card, false),
            _buildPaymentOption('Yape / Plin', Icons.phone_android, false),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _processPayment();
            },
            child: Text(
              'PAGAR',
              style: GoogleFonts.poppins(
                color: const Color(0xFFD4AF37),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOption(String title, IconData icon, bool isSelected) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFD4AF37).withOpacity(0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isSelected ? const Color(0xFFD4AF37) : Colors.grey.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: isSelected ? const Color(0xFFD4AF37) : Colors.white70, size: 20),
          const SizedBox(width: 12),
          Text(
            title,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          if (isSelected)
            Icon(Icons.check_circle, color: const Color(0xFFD4AF37), size: 16),
        ],
      ),
    );
  }

  void _processPayment() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pago de S/ ${Provider.of<RideStateService>(context, listen: false).currentRide!.price.toStringAsFixed(1)} procesado exitosamente'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );

    Navigator.pop(context); // Cerrar diálogo de pago
  }

  // ✅ MÉTODO PARA GUARDAR EN FIREBASE
  Future<void> _saveRideToFirebase(RideRequest ride) async {
    try {
      if (_currentUser == null) {
        print('❌ Usuario no autenticado');
        return;
      }

      // Crear el objeto del viaje para Firebase
      Map<String, dynamic> rideData = {
        'userId': _currentUser!.uid,
        'date': ride.completedAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
        'from': ride.origin,
        'to': ride.destination,
        'price': ride.price.toStringAsFixed(2),
        'status': 'Completado',
        'driverName': ride.driver?.name ?? '',
        'carModel': ride.driver?.carModel ?? '',
        'licensePlate': ride.driver?.licensePlate ?? '',
        'serviceType': ride.serviceType,
        'distance': ride.distance.toStringAsFixed(1),
        'isPriceProposal': ride.isPriceProposal,
        'paymentMethod': 'Efectivo',
        'driverRating': ride.driver?.rating ?? 0.0,
        'driverCompletedRides': ride.driver?.completedRides ?? 0,
        'timestamp': ServerValue.timestamp,
        'rideId': ride.id,
        'passengerId': ride.passengerId,
      };

      // Guardar en Firebase
      await _databaseRef.child('rides').push().set(rideData);

      print('✅ Viaje guardado en Firebase: ${ride.id}');

    } catch (e) {
      print('❌ Error al guardar en Firebase: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar el viaje: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _rejectRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    if (_availableDrivers.length > 1 && rideState.currentRide?.driver != null) {
      _availableDrivers.removeWhere((driver) => driver.id == rideState.currentRide!.driver!.id);

      if (_availableDrivers.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Conductor rechazado. Selecciona otro conductor.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );

        _showDriverList();
        return;
      }
    }

    final updatedRide = rideState.currentRide!.copyWith(
      status: RideStatus.cancelled,
    );

    rideState.setCurrentRide(updatedRide);
    rideState.setRideActive(false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Has rechazado al conductor. Buscando otros conductores...'),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 2),
      ),
    );

    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _simulateDriverSearch();
      }
    });
  }

  void _showRideAccepted() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('¡Viaje aceptado! ${rideState.currentRide!.driver!.name} viene en camino'),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _cancelRide() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    rideState.cancelCountdown();
    _stopRideTimer(); // Detener cronómetro de viaje

    final updatedRide = rideState.currentRide!.copyWith(
      status: RideStatus.cancelled,
    );

    rideState.setCurrentRide(updatedRide);
    rideState.setRideActive(false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Viaje cancelado'),
        backgroundColor: Colors.red,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showFullMap() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFF1E1E1E),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1A1A1A),
            foregroundColor: Colors.white,
            title: const Text('Seguimiento en Tiempo Real'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFFD4AF37)),
              onPressed: () => Navigator.pop(context),
            ),
            elevation: 0,
          ),
          body: MapWidget(
            showUserLocation: true,
            interactive: true,
            selectedOrigin: _selectedOrigin,
            selectedDestination: _selectedDestination,
            showRoute: true,
            onClearRoute: _clearRoute,
          ),
        ),
        fullscreenDialog: true,
      ),
    );
  }

  // ========== MÉTODOS DE INTERFAZ ==========

  Future<void> _initializeCurrentLocation() async {
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      if (_selectedOrigin == null) {
        setState(() {
          _originAddress = 'Cajamarca, Perú';
          _selectedOrigin = const LatLng(-7.161249, -78.510796);
        });
        if (widget.onLocationSelected != null) {
          widget.onLocationSelected!(_selectedOrigin!, true);
        }
      }
    } catch (e) {
      print('Error inicializando ubicación: $e');
    }
  }

  Map<String, dynamic> _getRouteInfo() {
    if (_selectedOrigin == null || _selectedDestination == null) {
      return {'distance': '--', 'time': '--', 'distanceText': '--', 'timeText': '--'};
    }

    if (widget.routeInfo != null) {
      return {
        'distance': widget.routeInfo!['distanceText'] ?? '--',
        'time': widget.routeInfo!['timeText'] ?? '--',
        'distanceText': widget.routeInfo!['distanceText'] ?? '--',
        'timeText': widget.routeInfo!['timeText'] ?? '--',
      };
    }

    double distance = _getRouteDistance();
    int time = (distance * 3).toInt();
    if (time < 2) time = 2;

    return {
      'distance': '${distance.toStringAsFixed(1)} km',
      'time': '$time min',
      'distanceText': '${distance.toStringAsFixed(1)} km',
      'timeText': '$time min',
    };
  }

  void _clearRoute() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    setState(() {
      _selectedOrigin = null;
      _selectedDestination = null;
      _originAddress = 'Seleccionar origen';
      _destinationAddress = '¿A dónde vas?';
      _calculatedPrices = List.generate(_services.length, (index) => _services[index]['minPrice']);
      _availableDrivers.clear();
      _showReviewButton = false;
    });

    if (!rideState.isRideActive) {
      rideState.clearRide();
    }

    if (widget.onClearRoute != null) {
      widget.onClearRoute!();
    }
  }

  String _formatCountdown(int seconds) {
    if (seconds <= 0) return '00:00';

    int minutes = seconds ~/ 60;
    int remainingSeconds = seconds % 60;

    if (minutes == 0) {
      return '${remainingSeconds.toString().padLeft(2, '0')}s';
    }

    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Widget _buildRideProgress() {
    final rideState = Provider.of<RideStateService>(context);
    final status = rideState.currentRide?.status ?? RideStatus.pending;

    List<Map<String, dynamic>> steps = [
      {'label': 'Aceptado', 'completed': status != RideStatus.pending},
      {'label': 'En camino', 'completed': status == RideStatus.driver_arrived || status == RideStatus.in_progress || status == RideStatus.completed},
      {'label': 'Llegada', 'completed': status == RideStatus.in_progress || status == RideStatus.completed},
      {'label': 'Completado', 'completed': status == RideStatus.completed},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Row(
            children: List.generate(steps.length, (index) {
              final step = steps[index];
              final isCompleted = step['completed'] as bool;
              final isLast = index == steps.length - 1;

              return Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCompleted ? const Color(0xFFD4AF37) : Colors.grey,
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          height: 2,
                          color: isCompleted ? const Color(0xFFD4AF37) : Colors.grey,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: steps.map((step) {
              return Text(
                step['label'],
                style: GoogleFonts.poppins(
                  color: (step['completed'] as bool) ? const Color(0xFFD4AF37) : Colors.grey,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRideTracking() {
    final rideState = Provider.of<RideStateService>(context);

    if (!rideState.isRideActive || rideState.currentRide == null) {
      return const SizedBox.shrink();
    }

    final status = rideState.currentRide!.status;
    final driver = rideState.currentRide!.driver;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _getStatusColor(status),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _getStatusText(status),
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    if (rideState.isPriceProposal)
                      Text(
                        'Oferta: S/ ${rideState.currentRide!.price.toStringAsFixed(1)}',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFFD4AF37),
                          fontSize: 14,
                        ),
                      ),
                    // Mostrar cronómetro durante el viaje
                    if (status == RideStatus.in_progress)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 8),
                          Text(
                            'Tiempo de viaje: ${_formatRideTime(_elapsedSeconds)}',
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Tiempo estimado: ${_formatRideTime(_estimatedRideTime)}',
                            style: GoogleFonts.poppins(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                          if (_showReviewButton)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.green),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle, color: Colors.green, size: 16),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '¡Hemos llegado a destino! El conductor ha finalizado el viaje.',
                                      style: GoogleFonts.poppins(
                                        color: Colors.green,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(status).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _getStatusLabel(status),
                  style: GoogleFonts.poppins(
                    color: _getStatusColor(status),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          _buildRideProgress(),

          // Mostrar información adicional del cronómetro durante el viaje
          if (status == RideStatus.in_progress)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildTimeInfoItem(
                    'Tiempo Real',
                    _formatRideTime(_elapsedSeconds),
                    Icons.timer,
                    Colors.green,
                  ),
                  _buildTimeInfoItem(
                    'Tiempo Estimado',
                    _formatRideTime(_estimatedRideTime),
                    Icons.access_time,
                    Color(0xFFD4AF37),
                  ),
                  _buildTimeInfoItem(
                    'Restante',
                    _formatRideTime(max(0, _estimatedRideTime - _elapsedSeconds)),
                    Icons.schedule,
                    _estimatedRideTime - _elapsedSeconds <= 0 ? Colors.green : Colors.orange,
                  ),
                ],
              ),
            ),

          if (driver != null && status != RideStatus.pending)
            Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        image: DecorationImage(
                          image: NetworkImage(driver.photoUrl),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            driver.name,
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            driver.carModel,
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          Row(
                            children: [
                              Icon(Icons.star, color: const Color(0xFFD4AF37), size: 12),
                              const SizedBox(width: 4),
                              Text(
                                driver.rating.toStringAsFixed(1),
                                style: GoogleFonts.poppins(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '• ${driver.completedRides} viajes',
                                style: GoogleFonts.poppins(
                                  color: Colors.white54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (status == RideStatus.accepted)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Llega en',
                              style: GoogleFonts.poppins(
                                color: const Color(0xFFD4AF37),
                                fontWeight: FontWeight.w500,
                                fontSize: 10,
                              ),
                            ),
                            Text(
                              _formatCountdown(rideState.arrivalCountdown),
                              style: GoogleFonts.poppins(
                                color: const Color(0xFFD4AF37),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),

          _buildActionButtonsByStatus(status),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case RideStatus.pending:
        return const Color(0xFFD4AF37);
      case RideStatus.accepted:
        return const Color(0xFFD4AF37);
      case RideStatus.driver_arrived:
        return Colors.green;
      case RideStatus.in_progress:
        return Colors.blue;
      case RideStatus.completed:
        return Colors.green;
      case RideStatus.cancelled:
        return Colors.red;
      default:
        return const Color(0xFFD4AF37);
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case RideStatus.pending:
        return 'Buscando conductor...';
      case RideStatus.accepted:
        return 'Conductor en camino';
      case RideStatus.driver_arrived:
        return 'Conductor ha llegado';
      case RideStatus.in_progress:
        return 'Viaje en progreso';
      case RideStatus.completed:
        return 'Viaje completado';
      case RideStatus.cancelled:
        return 'Viaje cancelado';
      default:
        return 'Estado desconocido';
    }
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case RideStatus.pending:
        return 'PENDIENTE';
      case RideStatus.accepted:
        return 'EN CAMINO';
      case RideStatus.driver_arrived:
        return 'LLEGADA';
      case RideStatus.in_progress:
        return 'EN VIAJE';
      case RideStatus.completed:
        return 'COMPLETADO';
      case RideStatus.cancelled:
        return 'CANCELADO';
      default:
        return 'PENDIENTE';
    }
  }

  Widget _buildActionButtonsByStatus(String status) {
    switch (status) {
      case RideStatus.pending:
        return Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: const Color(0xFFD4AF37).withOpacity(0.5),
                ),
                child: Text(
                  'PENDIENTE',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: _cancelRide,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: const BorderSide(color: Colors.red),
                ),
                child: Text(
                  'CANCELAR',
                  style: GoogleFonts.poppins(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        );

      case RideStatus.accepted:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _showFullMap,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: const BorderSide(color: Color(0xFFD4AF37)),
                ),
                child: Text(
                  'SEGUIR RUTA',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFD4AF37),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: _cancelRide,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  side: const BorderSide(color: Colors.red),
                ),
                child: Text(
                  'CANCELAR',
                  style: GoogleFonts.poppins(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        );

      case RideStatus.driver_arrived:
        return Column(
          children: [
            // Tarjeta principal compacta
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.directions_car, color: Colors.green, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conductor en ubicación',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          'Confirma que ya estás en el vehículo',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Botones compactos
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _startRide,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Confirmar',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _showChatNotAvailable,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Color(0xFFD4AF37),
                        side: BorderSide(color: Color(0xFFD4AF37), width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Chat',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Enlace de ayuda
            Center(
              child: TextButton(
                onPressed: _showProblemOptions,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  foregroundColor: Colors.orange,
                ),
                child: Text(
                  'Reportar problema',
                  style: GoogleFonts.poppins(
                    color: Colors.orange,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        );

    // En el método _buildActionButtonsByStatus, dentro del case RideStatus.in_progress:
    // En el método _buildActionButtonsByStatus, dentro del case RideStatus.in_progress:
      case RideStatus.in_progress:
        return Column(
          children: [
            // Ocultar "SEGUIR RUTA" cuando se muestra el botón de reseña
            if (!_showReviewButton)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _showFullMap,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: const BorderSide(color: Color(0xFFD4AF37)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.map, color: Color(0xFFD4AF37), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'SEGUIR RUTA',
                            style: GoogleFonts.poppins(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // BOTÓN DE EMERGENCIA CORREGIDO
                  Container(
                    width: 50,
                    height: 50,
                    child: OutlinedButton(
                      onPressed: _showEmergencyScreen, // CAMBIADO: Ahora llama a la función
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: const BorderSide(color: Colors.red),
                        backgroundColor: Colors.red.withOpacity(0.1),
                      ),
                      child: Icon(
                        Icons.emergency,
                        color: Colors.red,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),

            if (!_showReviewButton)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _showExitConfirmation,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: const Color(0xFF4A90E2),
                        elevation: 2,
                        shadowColor: Colors.black.withOpacity(0.15),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.exit_to_app, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'SALIR ANTES',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _completeRide,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: const Color(0xFFD4AF37),
                        elevation: 2,
                        shadowColor: Colors.black.withOpacity(0.15),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.star, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'COLOCAR RESEÑA',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
  void _showEmergencyScreen() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    final currentRide = rideState.currentRide;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EmergencyScreen(
          currentLocation: _selectedOrigin,
          destination: currentRide?.destination,
          driverName: currentRide?.driver?.name,
          carModel: currentRide?.driver?.carModel,
          licensePlate: currentRide?.driver?.licensePlate,
          ridePrice: currentRide?.price.toStringAsFixed(1),
        ),
      ),
    );
  }
  void _showChatNotAvailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('La función de chat estará disponible próximamente'),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _showProblemOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2A2A2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.report_problem, color: Colors.orange, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Reportar Problema',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            _buildProblemOptionWithIcon('Vehículo no coincide', Icons.directions_car),
            _buildProblemOptionWithIcon('Conductor incorrecto', Icons.person),
            _buildProblemOptionWithIcon('Demora excesiva', Icons.access_time),
            _buildProblemOptionWithIcon('Otro problema', Icons.more_horiz),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey.withOpacity(0.5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Cancelar',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProblemOptionWithIcon(String title, IconData icon) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      child: TextButton(
        onPressed: () {
          Navigator.pop(context);
          // Aquí iría la lógica para cada tipo de problema
        },
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          backgroundColor: Colors.grey.withOpacity(0.05),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _getIconColor(icon).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: _getIconColor(icon),
                size: 16,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 14),
          ],
        ),
      ),
    );
  }

  Color _getIconColor(IconData icon) {
    switch (icon) {
      case Icons.directions_car:
        return Colors.blue;
      case Icons.person:
        return Colors.purple;
      case Icons.access_time:
        return Colors.orange;
      case Icons.more_horiz:
        return Colors.grey;
      default:
        return Colors.white;
    }
  }

  // Método para mostrar confirmación de salir antes
  void _showExitConfirmation() {
    final rideState = Provider.of<RideStateService>(context, listen: false);
    final price = rideState.currentRide?.price ?? 0.0;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text(
          'Salir del viaje',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Estás seguro de que quieres salir antes de llegar a destino?',
              style: GoogleFonts.poppins(
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info, color: Color(0xFFD4AF37), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Si terminas el viaje antes de llegar a destino, se cobrará el mismo precio acordado al inicio: S/ ${price.toStringAsFixed(1)}',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCELAR',
              style: GoogleFonts.poppins(
                color: Colors.white70,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _completeRide(); // Usar el mismo método de completar viaje
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4A90E2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              elevation: 2,
              shadowColor: Colors.black.withOpacity(0.15),
            ),
            child: Text(
              'SALIR',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rideState = Provider.of<RideStateService>(context);
    final currentPrice = _calculatedPrices.isNotEmpty ? _calculatedPrices[_selectedService] : _services[_selectedService]['minPrice'];
    final routeInfo = _getRouteInfo();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.8),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Center(
              child: Container(
                width: 60,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              physics: const ClampingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_showPriceNegotiation) ...[
                      _buildHeader(),
                      const SizedBox(height: 20),
                      _buildLocationFields(),
                      const SizedBox(height: 24),
                      _buildServiceSelector(),
                      const SizedBox(height: 24),
                      _buildRideTracking(),
                      const SizedBox(height: 16),
                      _buildActionButtons(currentPrice, routeInfo, rideState),
                    ] else
                      ...[
                        _buildPriceNegotiationHeader(),
                        const SizedBox(height: 20),
                        _buildPremiumPriceNegotiation(currentPrice),
                      ],
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Solicitar viaje',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 24,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '¿A dónde quieres ir hoy?',
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _buildLocationFields() {
    final routeInfo = _getRouteInfo();

    return Column(
      children: [
        GestureDetector(
          onTap: () => _showMapForSelection(true),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF4CAF50).withOpacity(0.2),
                  ),
                  child: Icon(
                    Icons.circle,
                    color: const Color(0xFF4CAF50),
                    size: 12,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _originAddress,
                        style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 16
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_selectedOrigin != null)
                        Text(
                          'Origen seleccionado',
                          style: GoogleFonts.poppins(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white54,
                    size: 16
                ),
              ],
            ),
          ),
        ),

        Container(
          height: 24,
          padding: const EdgeInsets.only(left: 11),
          child: VerticalDivider(
            color: Colors.white.withOpacity(0.3),
            thickness: 1,
            width: 1,
            indent: 4,
            endIndent: 4,
          ),
        ),

        GestureDetector(
          onTap: () => _showMapForSelection(false),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFF44336).withOpacity(0.2),
                  ),
                  child: Icon(
                    Icons.place,
                    color: const Color(0xFFF44336),
                    size: 12,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _destinationAddress,
                        style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 16
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (_selectedDestination != null)
                        Text(
                          'Destino seleccionado',
                          style: GoogleFonts.poppins(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white54,
                    size: 16
                ),
              ],
            ),
          ),
        ),

        if (_selectedOrigin != null && _selectedDestination != null)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: const Color(0xFFD4AF37).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildRouteInfoItem(
                          Icons.access_time, routeInfo['time'], 'Tiempo'),
                      _buildRouteInfoItem(
                          Icons.space_dashboard, routeInfo['distance'], 'Distancia'),
                      _buildRouteInfoItem(
                          Icons.directions_car, '${routeInfo['time']} aprox.',
                          'Duración'),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _clearRoute,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRouteInfoItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFFD4AF37), size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white54,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  Widget _buildServiceSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Elige tu viaje',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 20),

        // DISEÑO OPTIMIZADO
        Column(
          children: List.generate(_services.length, (index) {
            final service = _services[index];
            final servicePrice = _calculatedPrices.isNotEmpty && _selectedOrigin != null && _selectedDestination != null
                ? _calculatedPrices[index]
                : null;
            final bool isSelected = _selectedService == index;
            final bool hasRoute = _selectedOrigin != null && _selectedDestination != null;

            return Column(
              children: [
                // Tarjeta principal del servicio
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedService = index;
                      if (servicePrice != null) {
                        _suggestedPrice = servicePrice;
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeInOut,
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          service['gradient'][0].withOpacity(0.08),  // Reducida intensidad
                          service['gradient'][1].withOpacity(0.02),  // Reducida intensidad
                        ],
                      )
                          : null,
                      color: isSelected ? null : const Color(0xFF252525),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? service['gradient'][0].withOpacity(0.6) : Colors.transparent, // Más suave
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? service['gradient'][0].withOpacity(0.15)  // Reducida intensidad
                              : Colors.black.withOpacity(0.5),
                          blurRadius: isSelected ? 15 : 10,  // Reducido blur
                          spreadRadius: isSelected ? 1 : 1,   // Reducido spread
                          offset: const Offset(0, 3),         // Offset más sutil
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Contenedor del icono con check
                              Stack(
                                children: [
                                  // Icono con efecto
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: service['gradient'],
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: service['gradient'][0].withOpacity(0.3), // Reducida intensidad
                                          blurRadius: 12,  // Reducido blur
                                          offset: const Offset(0, 4), // Offset más sutil
                                        ),
                                      ],
                                    ),
                                    child: Stack(
                                      children: [
                                        Center(
                                          child: Icon(
                                            service['icon'],
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Check de selección (abajo a la izquierda del icono)
                                  if (isSelected)
                                    Positioned(
                                      bottom: -2,
                                      left: -2,
                                      child: Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD4AF37),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFFD4AF37).withOpacity(0.6), // Reducida intensidad
                                              blurRadius: 6,  // Reducido blur
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.check,
                                          color: Colors.black,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 16),

                              // Información del servicio
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                service['name'],
                                                style: GoogleFonts.poppins(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 18,
                                                  letterSpacing: -0.5,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                service['description'],
                                                style: GoogleFonts.poppins(
                                                  color: Colors.white70,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            if (hasRoute && servicePrice != null)
                                              Text(
                                                'S/ ${servicePrice.toStringAsFixed(1)}',
                                                style: GoogleFonts.poppins(
                                                  color: const Color(0xFFD4AF37),
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 20,
                                                  letterSpacing: -0.5,
                                                ),
                                              )
                                            else
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    'Desde',
                                                    style: GoogleFonts.poppins(
                                                      color: Colors.white54,
                                                      fontWeight: FontWeight.w500,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                  Text(
                                                    'S/ ${service['minPrice']}',
                                                    style: GoogleFonts.poppins(
                                                      color: Colors.white54,
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Características
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        _buildFeatureChip(
                                          Icons.people,
                                          service['capacity'],
                                          service['gradient'][0],
                                        ),
                                        _buildFeatureChip(
                                          Icons.star,
                                          service['rating'],
                                          service['gradient'][0],
                                        ),
                                        if (service['features'] != null)
                                          ...service['features'].map((feature) =>
                                              _buildFeatureChip(
                                                Icons.check_circle,
                                                feature,
                                                service['gradient'][0],
                                              )
                                          ).take(2).toList(), // Máximo 2 características
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _buildFeatureChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),  // Reducida intensidad
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.2),  // Reducida intensidad
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color.withOpacity(0.8),  // Reducida intensidad
            size: 10,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(double currentPrice, Map<String, dynamic> routeInfo, RideStateService rideState) {
    final bool canRequestRide = _selectedOrigin != null &&
        _selectedDestination != null &&
        !rideState.isRideActive;

    return Column(
      children: [
        if (canRequestRide)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Viaje ${routeInfo['distance']}',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${routeInfo['time']} aprox. • ${_services[_selectedService]['name']}',
                      style: GoogleFonts.poppins(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'S/ ${currentPrice.toStringAsFixed(1)}',
                    style: GoogleFonts.poppins(
                      color: Colors.black,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              flex: 2,
              child: OutlinedButton(
                onPressed: canRequestRide ? () {
                  setState(() {
                    _showPriceNegotiation = true;
                    _suggestedPrice = currentPrice;
                  });
                } : null,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  side: BorderSide(
                      color: canRequestRide ? const Color(0xFFD4AF37) : Colors.grey,
                      width: 1.5
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.price_change,
                        color: canRequestRide ? const Color(0xFFD4AF37) : Colors.grey,
                        size: 20),
                    const SizedBox(width: 8),
                    Text(
                      'Ofertar',
                      style: GoogleFonts.poppins(
                        color: canRequestRide ? const Color(0xFFD4AF37) : Colors.grey,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: ElevatedButton(
                onPressed: canRequestRide ? _requestRide : null,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  backgroundColor: canRequestRide
                      ? const Color(0xFFD4AF37)
                      : Colors.grey,
                  foregroundColor: Colors.black,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Solicitar viaje',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward, size: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPriceNegotiationHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: () {
            setState(() => _showPriceNegotiation = false);
          },
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Propón tu precio',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
      ],
    );
  }

  Widget _buildPremiumPriceNegotiation(double basePrice) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Text(
                  'Precio sugerido',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'S/ $_suggestedPrice',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFD4AF37),
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Precio base: S/ ${basePrice.toStringAsFixed(1)}',
                  style: GoogleFonts.poppins(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          SliderTheme(
            data: SliderThemeData(
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 12,
                disabledThumbRadius: 12,
                elevation: 4,
              ),
              overlayShape: SliderComponentShape.noOverlay,
              activeTrackColor: const Color(0xFFD4AF37),
              inactiveTrackColor: Colors.white30,
              thumbColor: const Color(0xFFD4AF37),
            ),
            child: Slider(
              value: _suggestedPrice,
              min: 3,
              max: 50,
              divisions: 47,
              label: _suggestedPrice.toStringAsFixed(1),
              onChanged: (double value) {
                setState(() {
                  _suggestedPrice = value;
                });
              },
            ),
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('S/ 3', style: GoogleFonts.poppins(
                  color: Colors.white70, fontSize: 12)),
              Text('S/ 50', style: GoogleFonts.poppins(
                  color: Colors.white70, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: _buildQuickAdjustButton(amount: -5),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildQuickAdjustButton(amount: 5, isPositive: true),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildQuickAdjustButton(amount: -2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildQuickAdjustButton(amount: 2, isPositive: true),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildQuickAdjustButton(amount: -1),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildQuickAdjustButton(amount: 1, isPositive: true),
              ),
            ],
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                _sendPriceProposal();
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: Colors.black,
              ),
              child: Text(
                'Enviar propuesta',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAdjustButton(
      {required double amount, bool isPositive = false}) {
    return OutlinedButton(
      onPressed: () {
        double newPrice = _suggestedPrice + amount;
        if (newPrice < 3) newPrice = 3;
        if (newPrice > 50) newPrice = 50;
        setState(() {
          _suggestedPrice = newPrice;
        });
      },
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: BorderSide(
          color: isPositive ? const Color(0xFFD4AF37) : Colors.white30,
          width: 1,
        ),
        foregroundColor: isPositive ? const Color(0xFFD4AF37) : Colors.white,
      ),
      child: Text(
        '${amount > 0 ? '+' : ''}S/ ${amount.abs()}',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Future<void> _getAddressFromLatLng(LatLng position, bool isOrigin) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        String address = '${place.street ?? ''} ${place.name ?? ''}'.trim();
        if (address.isEmpty) {
          address =
          '${place.locality ?? ''}, ${place.administrativeArea ?? ''}';
        }

        setState(() {
          if (isOrigin) {
            _originAddress =
            address.isNotEmpty ? address : 'Ubicación seleccionada';
            _selectedOrigin = position;
          } else {
            _destinationAddress =
            address.isNotEmpty ? address : 'Destino seleccionado';
            _selectedDestination = position;
          }
        });

        if (widget.onLocationSelected != null) {
          widget.onLocationSelected!(position, isOrigin);
        }

        _updateAllPrices();
      }
    } catch (e) {
      print('Error obteniendo dirección: $e');
      setState(() {
        if (isOrigin) {
          _originAddress = 'Ubicación seleccionada';
          _selectedOrigin = position;
        } else {
          _destinationAddress = 'Destino seleccionado';
          _selectedDestination = position;
        }
      });

      if (widget.onLocationSelected != null) {
        widget.onLocationSelected!(position, isOrigin);
      }

      _updateAllPrices();
    }
  }

  void _showMapForSelection(bool isOrigin) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFF1E1E1E),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1A1A1A),
            foregroundColor: Colors.white,
            title: Text(
              isOrigin ? 'Seleccionar Origen' : 'Seleccionar Destino',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFFD4AF37)),
              onPressed: () => Navigator.pop(context),
            ),
            elevation: 0,
          ),
          body: MapWidget(
            showUserLocation: true,
            interactive: true,
            onLocationSelected: (LatLng position) {
              _getAddressFromLatLng(position, isOrigin);
              Navigator.pop(context);
            },
            selectedOrigin: _selectedOrigin,
            selectedDestination: _selectedDestination,
            showRoute: _selectedOrigin != null && _selectedDestination != null,
            onClearRoute: _clearRoute,
          ),
        ),
        fullscreenDialog: true,
      ),
    );
  }

}