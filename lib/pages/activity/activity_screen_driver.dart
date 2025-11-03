import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:app_inka_taxi/widgets/ride_history_card_drive.dart';

class DriverActivityScreen extends StatefulWidget {
  const DriverActivityScreen({super.key});

  @override
  State<DriverActivityScreen> createState() => _DriverActivityScreenState();
}

class _DriverActivityScreenState extends State<DriverActivityScreen> {
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  List<Map<String, dynamic>> _rides = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDriverRideHistory();
    _setupRealtimeListener();
  }

  // Formatear fecha para mostrar de manera más amigable
  String _formatDate(String dateString) {
    try {
      final dateTime = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final dateDay = DateTime(dateTime.year, dateTime.month, dateTime.day);

      if (dateDay == today) {
        return 'Hoy, ${DateFormat('HH:mm').format(dateTime)}';
      } else if (dateDay == yesterday) {
        return 'Ayer, ${DateFormat('HH:mm').format(dateTime)}';
      } else {
        return DateFormat('dd MMM yyyy, HH:mm').format(dateTime);
      }
    } catch (e) {
      return dateString;
    }
  }

  // Formatear precio para mostrar consistentemente
  String _formatPrice(dynamic price) {
    if (price == null) return 'S/ 0.00';

    if (price is String) {
      if (price.contains('S/')) return price;
      final numericValue = double.tryParse(price) ?? 0.0;
      return 'S/ ${numericValue.toStringAsFixed(2)}';
    } else if (price is double) {
      return 'S/ ${price.toStringAsFixed(2)}';
    } else if (price is int) {
      return 'S/ ${price.toDouble().toStringAsFixed(2)}';
    }

    return 'S/ 0.00';
  }

  void _setupRealtimeListener() {
    if (_currentUser == null) return;

    _databaseRef
        .child('driver_rides') // Nueva colección para conductores
        .orderByChild('driverId')
        .equalTo(_currentUser!.uid)
        .onValue
        .listen((event) {
      _processDriverRideData(event.snapshot.value);
    }, onError: (error) {
      setState(() {
        _error = 'Error en tiempo real: $error';
        _isLoading = false;
      });
    });
  }

  void _processDriverRideData(dynamic data) {
    if (data != null && data is Map) {
      final Map<dynamic, dynamic> ridesData = data;
      List<Map<String, dynamic>> ridesList = [];

      ridesData.forEach((key, value) {
        final rideData = Map<String, dynamic>.from(value);

        ridesList.add({
          'id': key,
          'rideId': rideData['rideId'] ?? key,
          'date': _formatDate(rideData['date'] ?? ''),
          'from': rideData['from'] ?? 'Origen no disponible',
          'to': rideData['to'] ?? 'Destino no disponible',
          'price': _formatPrice(rideData['price']),
          'status': rideData['status'] ?? 'Completado',
          'passengerName': rideData['passengerName'] ?? 'Pasajero no disponible',
          'passengerRating': rideData['passengerRating'] ?? 0.0,
          'carModel': rideData['carModel'] ?? 'Vehículo no disponible',
          'licensePlate': rideData['licensePlate'] ?? '',
          'serviceType': rideData['serviceType'] ?? 'Taxi',
          'distance': rideData['distance'] ?? '0.0',
          'isPriceProposal': rideData['isPriceProposal'] ?? false,
          'paymentMethod': rideData['paymentMethod'] ?? 'Efectivo',
          'driverEarnings': rideData['driverEarnings'] ?? 0.0,
          'commission': rideData['commission'] ?? 0.0,
          'duration': rideData['duration'] ?? '0 min',
          'passengerPhone': rideData['passengerPhone'] ?? '',
          'timestamp': rideData['timestamp'] ?? 0,
          'driverId': rideData['driverId'] ?? '',
          'paymentStatus': rideData['paymentStatus'] ?? 'Pagado',
          'completedAt': rideData['completedAt'] ?? '',
        });
      });

      // Ordenar por timestamp (más reciente primero)
      ridesList.sort((a, b) {
        final timestampA = a['timestamp'] ?? 0;
        final timestampB = b['timestamp'] ?? 0;
        return timestampB.compareTo(timestampA);
      });

      setState(() {
        _rides = ridesList;
        _isLoading = false;
      });
    } else {
      setState(() {
        _rides = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _loadDriverRideHistory() async {
    try {
      if (_currentUser == null) {
        setState(() {
          _error = 'Usuario no autenticado';
          _isLoading = false;
        });
        return;
      }

      final snapshot = await _databaseRef
          .child('driver_rides')
          .orderByChild('driverId')
          .equalTo(_currentUser!.uid)
          .once();

      _processDriverRideData(snapshot.snapshot.value);

    } catch (e) {
      setState(() {
        _error = 'Error al cargar los viajes: $e';
        _isLoading = false;
      });
    }
  }

  // Método para guardar un viaje completado en Firebase
  Future<void> _saveDriverRideToFirebase(Map<String, dynamic> rideData) async {
    try {
      if (_currentUser == null) {
        print('❌ Conductor no autenticado');
        return;
      }

      await _databaseRef.child('driver_rides').push().set(rideData);
      print('✅ Viaje de conductor guardado en Firebase');

    } catch (e) {
      print('❌ Error al guardar viaje de conductor: $e');
    }
  }

  // Método para mostrar estadísticas del conductor
  Widget _buildDriverStatistics() {
    if (_rides.isEmpty) return const SizedBox.shrink();

    final totalRides = _rides.length;

    // Calcular ganancias totales
    double totalEarnings = 0.0;
    double totalCommission = 0.0;
    for (final ride in _rides) {
      try {
        final earnings = ride['driverEarnings'] ?? 0.0;
        final commission = ride['commission'] ?? 0.0;

        if (earnings is String) {
          final numericString = earnings.replaceAll(RegExp(r'[^0-9.]'), '');
          totalEarnings += double.tryParse(numericString) ?? 0.0;
        } else {
          totalEarnings += earnings.toDouble();
        }

        if (commission is String) {
          final numericString = commission.replaceAll(RegExp(r'[^0-9.]'), '');
          totalCommission += double.tryParse(numericString) ?? 0.0;
        } else {
          totalCommission += commission.toDouble();
        }
      } catch (e) {
        print('Error procesando ganancias del viaje: $e');
      }
    }

    // Calcular rating promedio de pasajeros
    double averagePassengerRating = 0.0;
    if (_rides.isNotEmpty) {
      double totalRating = 0.0;
      int ratedRides = 0;

      for (final ride in _rides) {
        final rating = ride['passengerRating'] ?? 0.0;
        if (rating > 0) {
          totalRating += rating.toDouble();
          ratedRides++;
        }
      }

      averagePassengerRating = ratedRides > 0 ? totalRating / ratedRides : 0.0;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFD4AF37).withOpacity(0.3),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildDriverStatItem('Viajes', totalRides.toString(), Icons.directions_car),
          _buildDriverStatItem('Ganancias', 'S/ ${totalEarnings.toStringAsFixed(0)}', Icons.attach_money),
          _buildDriverStatItem('Rating', averagePassengerRating.toStringAsFixed(1), Icons.star),
        ],
      ),
    );
  }

  Widget _buildDriverStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFFD4AF37), size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: const Color(0xFFD4AF37),
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 10,
          ),
        ),
      ],
    );
  }

  void _showDriverRideDetails(Map<String, dynamic> ride) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          border: Border.all(
            color: const Color(0xFFD4AF37).withOpacity(0.3),
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Center(
                child: Container(
                  width: 60,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Detalles del Viaje',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _getStatusColor(ride['status']).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ride['status']?.toString().toUpperCase() ?? 'COMPLETADO',
                      style: GoogleFonts.poppins(
                        color: _getStatusColor(ride['status']),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Información básica del viaje
              _buildDriverDetailSection(
                'Información del Viaje',
                [
                  _buildDriverDetailRow('Fecha:', ride['date']),
                  _buildDriverDetailRow('Servicio:', ride['serviceType']),
                  _buildDriverDetailRow('Distancia:', '${ride['distance']} km'),
                  _buildDriverDetailRow('Duración:', ride['duration']),
                  _buildDriverDetailRow('Precio total:', ride['price']),
                  _buildDriverDetailRow('Ganancia:', 'S/ ${_getDriverEarnings(ride)}'),
                  _buildDriverDetailRow('Comisión:', 'S/ ${_getCommission(ride)}'),
                  if (ride['isPriceProposal'] == true)
                    _buildDriverDetailRow('Tipo:', 'Oferta de precio', isHighlighted: true),
                ],
              ),

              const SizedBox(height: 20),

              // Ruta
              _buildDriverDetailSection(
                'Ruta',
                [
                  _buildDriverDetailRow('Origen:', ride['from']),
                  _buildDriverDetailRow('Destino:', ride['to']),
                ],
              ),

              const SizedBox(height: 20),

              // Información del pasajero
              _buildDriverDetailSection(
                'Pasajero',
                [
                  _buildDriverDetailRow('Nombre:', ride['passengerName']),
                  if (ride['passengerRating'] > 0)
                    _buildDriverDetailRow('Calificación:', '${ride['passengerRating']} ⭐'),
                  if (ride['passengerPhone']?.isNotEmpty == true)
                    _buildDriverDetailRow('Teléfono:', ride['passengerPhone']),
                ],
              ),

              const SizedBox(height: 20),

              // Información del vehículo
              _buildDriverDetailSection(
                'Vehículo',
                [
                  _buildDriverDetailRow('Modelo:', ride['carModel']),
                  if (ride['licensePlate']?.isNotEmpty == true)
                    _buildDriverDetailRow('Placa:', ride['licensePlate']),
                ],
              ),

              const SizedBox(height: 20),

              // Información de pago
              _buildDriverDetailSection(
                'Pago',
                [
                  _buildDriverDetailRow('Método:', ride['paymentMethod']),
                  _buildDriverDetailRow('Estado:', ride['paymentStatus'] ?? 'Pagado'),
                  _buildDriverDetailRow('Completado:', ride['completedAt'] ?? ride['date']),
                ],
              ),

              const SizedBox(height: 30),

              // Botón de cerrar
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: Colors.black,
                  ),
                  child: Text(
                    'Cerrar',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDriverDetailSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            color: const Color(0xFFD4AF37),
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF252525),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  Widget _buildDriverDetailRow(String label, String value, {bool isHighlighted = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: Colors.white70,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                color: isHighlighted ? const Color(0xFFD4AF37) : Colors.white,
                fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w400,
                fontSize: 14,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  String _getDriverEarnings(Map<String, dynamic> ride) {
    final earnings = ride['driverEarnings'] ?? 0.0;
    if (earnings is String) {
      final numericString = earnings.replaceAll(RegExp(r'[^0-9.]'), '');
      return (double.tryParse(numericString) ?? 0.0).toStringAsFixed(2);
    }
    return earnings.toStringAsFixed(2);
  }

  String _getCommission(Map<String, dynamic> ride) {
    final commission = ride['commission'] ?? 0.0;
    if (commission is String) {
      final numericString = commission.replaceAll(RegExp(r'[^0-9.]'), '');
      return (double.tryParse(numericString) ?? 0.0).toStringAsFixed(2);
    }
    return commission.toStringAsFixed(2);
  }

  Color _getStatusColor(String status) {
    switch (status?.toLowerCase()) {
      case 'completado':
        return Colors.green;
      case 'en progreso':
        return Colors.blue;
      case 'cancelado':
        return Colors.red;
      case 'pendiente':
        return Colors.orange;
      default:
        return const Color(0xFFD4AF37);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text(
          'Mis Viajes Conductor',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: const Color(0xFF1A1A1A),
        elevation: 0,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDriverRideHistory,
            tooltip: 'Recargar',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Historial de Viajes',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Revisa todos los viajes que has completado',
              style: GoogleFonts.poppins(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),

            // Estadísticas del conductor
            _buildDriverStatistics(),

            const SizedBox(height: 16),

            if (_isLoading)
              const Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Cargando viajes...',
                        style: TextStyle(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: GoogleFonts.poppins(
                          color: Colors.grey.shade400,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadDriverRideHistory,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD4AF37),
                          foregroundColor: Colors.black,
                        ),
                        child: Text(
                          'Reintentar',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_rides.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.directions_car_outlined,
                          size: 80,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'No hay viajes registrados',
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade400,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tu historial de viajes aparecerá aquí\ncuando completes tu primer viaje como conductor',
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    itemCount: _rides.length,
                    itemBuilder: (context, index) {
                      final ride = _rides[index];
                      return GestureDetector(
                        onTap: () => _showDriverRideDetails(ride),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: DriverRideHistoryCard(
                            date: ride['date'],
                            from: ride['from'],
                            to: ride['to'],
                            price: ride['price'],
                            status: ride['status'],
                            passengerName: ride['passengerName'],
                            serviceType: ride['serviceType'],
                            driverEarnings: 'S/ ${_getDriverEarnings(ride)}',
                            passengerRating: ride['passengerRating'],
                            onTap: () => _showDriverRideDetails(ride),
                          ),
                        ),
                      );
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }
}