import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../../widgets/ride_history_card.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final DatabaseReference _databaseRef = FirebaseDatabase.instance.ref();
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  List<Map<String, dynamic>> _rides = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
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
      // Si ya está formateado como string
      if (price.contains('S/')) return price;

      // Intentar parsear el string a double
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
        .child('rides')
        .orderByChild('userId')
        .equalTo(_currentUser!.uid)
        .onValue
        .listen((event) {
      _processRideData(event.snapshot.value);
    }, onError: (error) {
      setState(() {
        _error = 'Error en tiempo real: $error';
        _isLoading = false;
      });
    });
  }

  void _processRideData(dynamic data) {
    if (data != null && data is Map) {
      final Map<dynamic, dynamic> ridesData = data;
      List<Map<String, dynamic>> ridesList = [];

      ridesData.forEach((key, value) {
        final rideData = Map<String, dynamic>.from(value);

        // ✅ PROCESAR TODOS LOS NUEVOS CAMPOS QUE GUARDAMOS
        ridesList.add({
          'id': key,
          'rideId': rideData['rideId'] ?? key,
          'date': _formatDate(rideData['date'] ?? ''),
          'from': rideData['from'] ?? 'Origen no disponible',
          'to': rideData['to'] ?? 'Destino no disponible',
          'price': _formatPrice(rideData['price']),
          'status': rideData['status'] ?? 'Completado',
          'driverName': rideData['driverName'] ?? 'Conductor no disponible',
          'carModel': rideData['carModel'] ?? 'Vehículo no disponible',
          'licensePlate': rideData['licensePlate'] ?? '',
          'serviceType': rideData['serviceType'] ?? 'Taxi',
          'distance': rideData['distance'] ?? '0.0',
          'isPriceProposal': rideData['isPriceProposal'] ?? false,
          'paymentMethod': rideData['paymentMethod'] ?? 'Efectivo',
          'driverRating': rideData['driverRating'] ?? 0.0,
          'driverCompletedRides': rideData['driverCompletedRides'] ?? 0,
          'timestamp': rideData['timestamp'] ?? 0,
          'passengerId': rideData['passengerId'] ?? '',
          'paymentStatus': rideData['paymentStatus'] ?? 'Pagado',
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

  Future<void> _loadRideHistory() async {
    try {
      if (_currentUser == null) {
        setState(() {
          _error = 'Usuario no autenticado';
          _isLoading = false;
        });
        return;
      }

      final snapshot = await _databaseRef
          .child('rides')
          .orderByChild('userId')
          .equalTo(_currentUser!.uid)
          .once();

      _processRideData(snapshot.snapshot.value);

    } catch (e) {
      setState(() {
        _error = 'Error al cargar los viajes: $e';
        _isLoading = false;
      });
    }
  }

  // Método para mostrar estadísticas rápidas - CORREGIDO
  Widget _buildStatistics() {
    if (_rides.isEmpty) return const SizedBox.shrink();

    final totalRides = _rides.length;

    // Calcular el total gastado de forma segura
    double totalSpent = 0.0;
    for (final ride in _rides) {
      try {
        final priceString = ride['price']?.toString() ?? '0';
        // Extraer solo los números del string del precio
        final numericString = priceString.replaceAll(RegExp(r'[^0-9.]'), '');
        final priceValue = double.tryParse(numericString) ?? 0.0;
        totalSpent += priceValue;
      } catch (e) {
        // Si hay error en algún precio, continuar con los demás
        print('Error procesando precio del viaje: $e');
      }
    }

    // Obtener el servicio más común
    String mostCommonService = 'Taxi';
    if (_rides.isNotEmpty) {
      final serviceCount = <String, int>{};
      for (final ride in _rides) {
        final service = ride['serviceType']?.toString() ?? 'Taxi';
        serviceCount[service] = (serviceCount[service] ?? 0) + 1;
      }

      if (serviceCount.isNotEmpty) {
        mostCommonService = serviceCount.entries
            .reduce((a, b) => a.value > b.value ? a : b)
            .key;
      }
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
          _buildStatItem('Viajes', totalRides.toString()),
          _buildStatItem('Total gastado', 'S/ ${totalSpent.toStringAsFixed(2)}'),
          _buildStatItem('Servicio', mostCommonService),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            color: const Color(0xFFD4AF37),
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  void _showRideDetails(Map<String, dynamic> ride) {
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
              _buildDetailSection(
                'Información del Viaje',
                [
                  _buildDetailRow('Fecha:', ride['date']),
                  _buildDetailRow('Servicio:', ride['serviceType']),
                  _buildDetailRow('Distancia:', '${ride['distance']} km'),
                  _buildDetailRow('Precio:', ride['price']),
                  if (ride['isPriceProposal'] == true)
                    _buildDetailRow('Tipo:', 'Oferta de precio', isHighlighted: true),
                ],
              ),

              const SizedBox(height: 20),

              // Ruta
              _buildDetailSection(
                'Ruta',
                [
                  _buildDetailRow('Origen:', ride['from']),
                  _buildDetailRow('Destino:', ride['to']),
                ],
              ),

              const SizedBox(height: 20),

              // Información del conductor
              _buildDetailSection(
                'Conductor',
                [
                  _buildDetailRow('Nombre:', ride['driverName']),
                  _buildDetailRow('Vehículo:', ride['carModel']),
                  if (ride['licensePlate']?.isNotEmpty == true)
                    _buildDetailRow('Placa:', ride['licensePlate']),
                  if (ride['driverRating'] > 0)
                    _buildDetailRow('Calificación:', '${ride['driverRating']} ⭐'),
                  if (ride['driverCompletedRides'] > 0)
                    _buildDetailRow('Viajes completados:', '${ride['driverCompletedRides']}'),
                ],
              ),

              const SizedBox(height: 20),

              // Información de pago
              _buildDetailSection(
                'Pago',
                [
                  _buildDetailRow('Método:', ride['paymentMethod']),
                  _buildDetailRow('Estado:', ride['paymentStatus'] ?? 'Pagado'),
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

  Widget _buildDetailSection(String title, List<Widget> children) {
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

  Widget _buildDetailRow(String label, String value, {bool isHighlighted = false}) {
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
          'Mi Actividad',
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
            onPressed: _loadRideHistory,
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
              'Revisa todos tus viajes anteriores',
              style: GoogleFonts.poppins(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 20),

            // Estadísticas
            _buildStatistics(),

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
                        onPressed: _loadRideHistory,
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
                          Icons.history_toggle_off,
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
                          'Tu historial de viajes aparecerá aquí\ncuando completes tu primer viaje',
                          style: GoogleFonts.poppins(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 30),
                        ElevatedButton(
                          onPressed: () {
                            // Navegar a la pantalla principal para solicitar un viaje
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          child: Text(
                            'Solicitar mi primer viaje',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
                        onTap: () => _showRideDetails(ride),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: RideHistoryCard(
                            date: ride['date'],
                            from: ride['from'],
                            to: ride['to'],
                            price: ride['price'],
                            status: ride['status'],
                            driverName: ride['driverName'],
                            serviceType: ride['serviceType'],
                            onTap: () => _showRideDetails(ride),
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