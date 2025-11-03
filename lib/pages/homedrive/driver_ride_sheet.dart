import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DriverRideSheet extends StatefulWidget {
  final ScrollController scrollController;
  final bool isOnline;
  final bool hasActiveRide;
  final Map<String, dynamic>? currentRide;
  final VoidCallback onToggleOnline;
  final Function(Map<String, dynamic>) onRideAccepted;
  final VoidCallback onRideCompleted;
  final Function(String) onRideStatusChanged;

  const DriverRideSheet({
    super.key,
    required this.scrollController,
    required this.isOnline,
    required this.hasActiveRide,
    this.currentRide,
    required this.onToggleOnline,
    required this.onRideAccepted,
    required this.onRideCompleted,
    required this.onRideStatusChanged,
  });

  @override
  State<DriverRideSheet> createState() => _DriverRideSheetState();
}

class _DriverRideSheetState extends State<DriverRideSheet> {
  String _currentRideStatus = 'pending';
  int _estimatedArrivalTime = 0;
  bool _showTimeInput = false;
  final TextEditingController _timeController = TextEditingController();
  Timer? _rideTimer;
  int _rideDuration = 0;
  Timer? _arrivalTimer;

  @override
  void initState() {
    super.initState();
    if (widget.hasActiveRide) {
      _currentRideStatus = widget.currentRide?['status'] ?? 'pending';
      if (_currentRideStatus == 'accepted') {
        _estimatedArrivalTime = widget.currentRide?['estimatedArrival'] ?? 5;
        _startArrivalCountdown();
      } else if (_currentRideStatus == 'in_progress') {
        _startRideTimer();
      }
    }
  }

  Future<void> _saveDriverRideToFirebase() async {
    try {
      final User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null || widget.currentRide == null) return;

      final ride = widget.currentRide!;
      final priceValue = ride['priceValue'] ?? 12.00;
      final commission = priceValue * 0.15; // 15% de comisión
      final driverEarnings = priceValue - commission;

      final driverRideData = {
        'driverId': currentUser.uid,
        'date': DateTime.now().toIso8601String(),
        'from': ride['origin'],
        'to': ride['destination'],
        'price': 'S/ ${priceValue.toStringAsFixed(2)}',
        'status': 'Completado',
        'passengerName': ride['passengerName'],
        'passengerRating': ride['passengerRating'],
        'passengerPhone': ride['passengerPhone'] ?? '+51 999 999 999',
        'carModel': 'Toyota Corolla 2022', // Esto debería venir del perfil del conductor
        'licensePlate': 'ABC-123', // Esto debería venir del perfil del conductor
        'serviceType': ride['serviceType'] ?? 'Taxi Ejecutivo',
        'distance': ride['distance'],
        'duration': ride['duration'],
        'isPriceProposal': ride['isPriceProposal'] ?? false,
        'paymentMethod': ride['paymentMethod'] ?? 'Efectivo',
        'driverEarnings': driverEarnings,
        'commission': commission,
        'timestamp': ServerValue.timestamp,
        'rideId': ride['id'],
        'paymentStatus': 'Pagado',
        'completedAt': DateTime.now().toIso8601String(),
      };

      final DatabaseReference databaseRef = FirebaseDatabase.instance.ref();
      await databaseRef.child('driver_rides').push().set(driverRideData);

      print('✅ Viaje de conductor guardado en Firebase: ${ride['id']}');
    } catch (e) {
      print('❌ Error al guardar viaje de conductor: $e');
    }
  }


  void _startRideTimer() {
    _rideTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _rideDuration++;
      });
    });
  }

  void _showArrivalTimeDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text(
          'Tiempo de llegada estimado',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '¿En cuántos minutos aproximadamente llegarás al punto de recogida?',
              style: GoogleFonts.poppins(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _timeController,
              keyboardType: TextInputType.number,
              style: GoogleFonts.poppins(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Minutos',
                labelStyle: GoogleFonts.poppins(color: Colors.white70),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                ),
                suffixText: 'min',
                suffixStyle: GoogleFonts.poppins(color: Colors.white70),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'CANCELAR',
              style: GoogleFonts.poppins(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (_timeController.text.isNotEmpty) {
                final minutes = int.tryParse(_timeController.text) ?? 5;
                if (minutes > 0) {
                  setState(() {
                    _estimatedArrivalTime = minutes;
                    _showTimeInput = false;
                  });
                  Navigator.pop(context);
                  _acceptRideWithTime();
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4AF37),
            ),
            child: Text(
              'CONFIRMAR',
              style: GoogleFonts.poppins(
                color: Colors.black,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _acceptRideWithTime() {
    setState(() {
      _currentRideStatus = 'accepted';
    });
    widget.onRideStatusChanged('accepted');

    if (widget.currentRide != null) {
      final updatedRide = Map<String, dynamic>.from(widget.currentRide!);
      updatedRide['estimatedArrival'] = _estimatedArrivalTime;
      updatedRide['status'] = 'accepted';
      widget.onRideAccepted(updatedRide);
    }

    _startArrivalCountdown();
  }

  void _startArrivalCountdown() {
    _arrivalTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_estimatedArrivalTime > 0) {
        setState(() {
          _estimatedArrivalTime--;
        });
      } else {
        timer.cancel();
        _setDriverArrived();
      }
    });
  }

  void _setDriverArrived() {
    setState(() {
      _currentRideStatus = 'arrived';
    });
    widget.onRideStatusChanged('arrived');
  }

  void _startRide() {
    setState(() {
      _currentRideStatus = 'in_progress';
    });
    widget.onRideStatusChanged('in_progress');
    _startRideTimer();
  }

  void _completeRide() {
    _rideTimer?.cancel();
    _arrivalTimer?.cancel();
    setState(() {
      _currentRideStatus = 'completed';
    });
    widget.onRideStatusChanged('completed');

    // Guardar en Firebase
    _saveDriverRideToFirebase();

    Future.delayed(const Duration(seconds: 2), () {
      widget.onRideCompleted();
    });
  }

  void _rejectRide() {
    _rideTimer?.cancel();
    _arrivalTimer?.cancel();
    widget.onRideCompleted();
  }

  void _simulateRideRequest() {
    final distance = 2.5;
    final basePrice = 5.0;
    final pricePerKm = 2.0;
    final calculatedPrice = basePrice + (distance * pricePerKm);

    final ride = {
      'id': 'ride_${DateTime.now().millisecondsSinceEpoch}',
      'passengerName': 'María García',
      'passengerRating': 4.8,
      'passengerPhoto': 'https://images.unsplash.com/photo-1494790108755-2616b612b786?w=150&h=150&fit=crop&crop=face',
      'origin': 'Av. Arequipa 123, Miraflores',
      'destination': 'Jockey Plaza, Santiago de Surco',
      'distance': '${distance.toStringAsFixed(1)} km',
      'distanceValue': distance,
      'duration': '8 min',
      'price': 'S/ ${calculatedPrice.toStringAsFixed(1)}',
      'priceValue': calculatedPrice,
      'estimatedEarnings': calculatedPrice * 0.85,
      'paymentMethod': 'Efectivo',
      'passengerNotes': 'Llevo 2 maletas',
      'status': 'pending',
      'requestTime': DateTime.now(),
    };
    widget.onRideAccepted(ride);
    setState(() {
      _currentRideStatus = 'pending';
      _showTimeInput = false;
      _timeController.clear();
    });
  }

  Widget _buildOnlineStatus() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(
                widget.isOnline ? Icons.directions_car : Icons.car_repair,
                color: widget.isOnline ? const Color(0xFF4CAF50) : Colors.grey,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                widget.isOnline ? 'Modo Conductor Activo' : 'Estás Offline',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.isOnline
                    ? 'Recibiendo solicitudes de viaje'
                    : 'Activa el modo conductor para comenzar',
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: widget.onToggleOnline,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.isOnline ? const Color(0xFFF44336) : const Color(0xFF4CAF50),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    widget.isOnline ? 'DESACTIVAR' : 'ACTIVAR MODO CONDUCTOR',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (widget.isOnline) ...[
          const SizedBox(height: 20),
          _buildStatistics(),
        ],
      ],
    );
  }

  Widget _buildStatistics() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('12', 'Viajes hoy', Icons.emoji_events),
          _buildStatItem('S/ 86', 'Ganancias', Icons.attach_money),
          _buildStatItem('4.9', 'Rating', Icons.star),
        ],
      ),
    );
  }

  Widget _buildStatItem(String value, String label, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFFD4AF37), size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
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

  Widget _buildRideRequest() {
    final ride = widget.currentRide;
    if (ride == null) return const SizedBox();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD4AF37)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundImage: NetworkImage(ride['passengerPhoto']),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ride['passengerName'],
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Color(0xFFD4AF37), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '${ride['passengerRating']}',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 14,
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
                  color: const Color(0xFFD4AF37),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  ride['price'],
                  style: GoogleFonts.poppins(
                    color: Colors.black,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _buildRideDetailItem(Icons.near_me, 'Recoger en', ride['origin']),
          _buildRideDetailItem(Icons.location_on, 'Destino', ride['destination']),
          _buildRideDetailItem(Icons.av_timer, 'Distancia', '${ride['distance']} • ${ride['duration']}'),
          _buildRideDetailItem(Icons.payment, 'Pago', ride['paymentMethod']),

          if (ride['passengerNotes'] != null)
            _buildRideDetailItem(Icons.note, 'Notas', ride['passengerNotes']),

          const SizedBox(height: 16),

          if (_showTimeInput)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿En cuántos minutos llegarás?',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _timeController,
                          keyboardType: TextInputType.number,
                          style: GoogleFonts.poppins(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Ej: 5',
                            hintStyle: GoogleFonts.poppins(color: Colors.white54),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37)),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'minutos',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _showTimeInput = false;
                              _timeController.clear();
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70,
                            side: const BorderSide(color: Colors.white70),
                          ),
                          child: const Text('CANCELAR'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            if (_timeController.text.isNotEmpty) {
                              final minutes = int.tryParse(_timeController.text) ?? 5;
                              if (minutes > 0) {
                                setState(() {
                                  _estimatedArrivalTime = minutes;
                                  _showTimeInput = false;
                                });
                                _acceptRideWithTime();
                              }
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                          ),
                          child: Text(
                            'CONFIRMAR',
                            style: GoogleFonts.poppins(
                              color: Colors.black,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _rejectRide,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'RECHAZAR',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _showTimeInput = true;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'ACEPTAR',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildActiveRide() {
    final ride = widget.currentRide;
    if (ride == null) return const SizedBox();

    return Column(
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
                _getStatusTitle(),
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _getStatusSubtitle(),
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 14,
                ),
                textAlign: TextAlign.center,
              ),

              if (_currentRideStatus == 'accepted') ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD4AF37)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.access_time, color: Color(0xFFD4AF37)),
                      const SizedBox(width: 8),
                      Text(
                        'Llegas en: $_estimatedArrivalTime min',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFFD4AF37),
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (_currentRideStatus == 'in_progress') ...[
                const SizedBox(height: 16),
                Text(
                  'Tiempo de viaje: ${_formatDuration(_rideDuration)}',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFD4AF37),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundImage: NetworkImage(ride['passengerPhoto']),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ride['passengerName'],
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Color(0xFFD4AF37), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '${ride['passengerRating']}',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_currentRideStatus == 'arrived' || _currentRideStatus == 'in_progress')
                IconButton(
                  onPressed: () {
                    // Lógica para llamar al pasajero
                  },
                  icon: const Icon(Icons.phone, color: Color(0xFF4CAF50)),
                ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _buildRideDetailItem(Icons.near_me, 'Origen', ride['origin']),
              _buildRideDetailItem(Icons.location_on, 'Destino', ride['destination']),
              _buildRideDetailItem(Icons.attach_money, 'Precio', ride['price']),
              _buildRideDetailItem(Icons.payment, 'Método de pago', ride['paymentMethod']),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _buildActionButtons(),
      ],
    );
  }

  Widget _buildActionButtons() {
    switch (_currentRideStatus) {
      case 'accepted':
        return Column(
          children: [
            ElevatedButton(
              onPressed: _setDriverArrived,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD4AF37),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'LLEGUÉ AL PUNTO',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _rejectRide,
              child: Text(
                'Cancelar viaje',
                style: GoogleFonts.poppins(
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );

      case 'arrived':
        return ElevatedButton(
          onPressed: _startRide,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4CAF50),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'INICIAR VIAJE',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        );

      case 'in_progress':
        return ElevatedButton(
          onPressed: _completeRide,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4CAF50),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            'FINALIZAR VIAJE',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        );

      default:
        return const SizedBox();
    }
  }

  Widget _buildRideDetailItem(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFD4AF37), size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getStatusTitle() {
    switch (_currentRideStatus) {
      case 'accepted': return 'En camino al punto de recogida';
      case 'arrived': return 'Has llegado';
      case 'in_progress': return 'Viaje en curso';
      case 'completed': return 'Viaje completado';
      default: return 'Solicitud de viaje';
    }
  }

  String _getStatusSubtitle() {
    switch (_currentRideStatus) {
      case 'accepted': return 'El pasajero te está esperando';
      case 'arrived': return 'El pasajero debe subir al vehículo';
      case 'in_progress': return 'Llevando al pasajero a su destino';
      case 'completed': return 'Viaje finalizado exitosamente';
      default: return 'Nueva solicitud de viaje disponible';
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Widget _buildWaitingForRides() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            Icons.search,
            color: const Color(0xFFD4AF37),
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            'Buscando viajes cercanos',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Te notificaremos cuando encuentremos un viaje para ti',
            style: GoogleFonts.poppins(
              color: Colors.white70,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          CircularProgressIndicator(
            color: const Color(0xFFD4AF37),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _rideTimer?.cancel();
    _arrivalTimer?.cancel();
    _timeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white30,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: ListView(
              controller: widget.scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              children: [
                if (!widget.hasActiveRide) ...[
                  _buildOnlineStatus(),
                  const SizedBox(height: 20),
                  if (widget.isOnline) ...[
                    _buildWaitingForRides(),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _simulateRideRequest,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Simular Nueva Carrera (Testing)'),
                    ),
                  ],
                ] else ...[
                  if (_currentRideStatus == 'pending')
                    _buildRideRequest()
                  else
                    _buildActiveRide(),
                ],
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }
}