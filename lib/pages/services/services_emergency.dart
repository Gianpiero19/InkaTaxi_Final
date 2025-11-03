import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

class EmergencyScreen extends StatefulWidget {
  final LatLng? currentLocation;
  final String? destination;
  final String? driverName;
  final String? carModel;
  final String? licensePlate;
  final String? ridePrice;

  const EmergencyScreen({
    super.key,
    this.currentLocation,
    this.destination,
    this.driverName,
    this.carModel,
    this.licensePlate,
    this.ridePrice,
  });

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rotateAnimation;

  Position? _currentPosition;
  bool _isLoadingLocation = false;
  bool _emergencyActivated = false;
  bool _hasWhatsAppContacts = false;
  List<Map<String, dynamic>> _emergencyContactsList = [];
  bool _isLoadingContacts = false;
  EmergencyType? _selectedEmergencyType;

  final List<EmergencyContact> _officialEmergencyContacts = [
    EmergencyContact(
      name: 'Policía Nacional',
      number: '105',
      type: EmergencyType.police,
      icon: Icons.local_police_rounded,
      color: Color(0xFF3B82F6),
      whatsapp: '105',
    ),
    EmergencyContact(
      name: 'Ambulancia',
      number: '106',
      type: EmergencyType.ambulance,
      icon: Icons.medical_services_rounded,
      color: Color(0xFFEF4444),
      whatsapp: '106',
    ),
    EmergencyContact(
      name: 'Bomberos',
      number: '116',
      type: EmergencyType.fire,
      icon: Icons.fire_truck_rounded,
      color: Color(0xFFF59E0B),
      whatsapp: '116',
    ),
    EmergencyContact(
      name: 'Emergencias Médicas',
      number: '107',
      type: EmergencyType.medical,
      icon: Icons.health_and_safety_rounded,
      color: Color(0xFF10B981),
      whatsapp: '107',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _getCurrentLocation();
    _checkEmergencyContacts();
  }

  void _initializeAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _rotateAnimation = Tween<double>(begin: 0.0, end: 0.015).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  Future<void> _checkEmergencyContacts() async {
    setState(() {
      _isLoadingContacts = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final DatabaseReference userRef = FirebaseDatabase.instance
            .ref()
            .child('users')
            .child(user.uid);

        final snapshot = await userRef.get();
        if (snapshot.exists) {
          final userData = snapshot.value as Map<dynamic, dynamic>;
          if (userData['emergencyContacts'] != null) {
            final emergencyContacts = List<Map<dynamic, dynamic>>.from(userData['emergencyContacts']);

            setState(() {
              _emergencyContactsList = emergencyContacts.map((contact) {
                return {
                  'name': contact['name']?.toString() ?? 'Contacto',
                  'phone': contact['phone']?.toString() ?? '',
                  'isActive': contact['isActive'] ?? true,
                };
              }).toList();
              _hasWhatsAppContacts = _emergencyContactsList.isNotEmpty;
            });
            setState(() { _isLoadingContacts = false; });
            return;
          }
        }
      }

      var status = await Permission.contacts.status;
      if (status.isDenied) {
        status = await Permission.contacts.request();
      }

      if (status.isGranted) {
        final contacts = await FlutterContacts.getContacts(withProperties: true);
        setState(() {
          _emergencyContactsList = contacts.where((contact) {
            return contact.phones.isNotEmpty;
          }).map((contact) {
            return {
              'name': contact.displayName,
              'phone': contact.phones.first.number,
              'isActive': true,
            };
          }).toList();
          _hasWhatsAppContacts = _emergencyContactsList.isNotEmpty;
        });
      }
    } catch (e) {
      print('Error obteniendo contactos: $e');
    } finally {
      setState(() {
        _isLoadingContacts = false;
      });
    }
  }

  String _cleanPhoneNumber(String phone) {
    if (phone.isEmpty) return '';
    String cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    while (cleaned.startsWith('0')) {
      cleaned = cleaned.substring(1);
    }
    if (cleaned.startsWith('9') && cleaned.length == 9) {
      cleaned = '+51$cleaned';
    } else if (cleaned.startsWith('51') && cleaned.length == 11) {
      cleaned = '+$cleaned';
    } else if (cleaned.startsWith('1') && cleaned.length == 10) {
      cleaned = '+51${cleaned.substring(1)}';
    } else if (!cleaned.startsWith('+') && cleaned.length >= 9) {
      cleaned = '+51$cleaned';
    }
    if (!cleaned.startsWith('+')) {
      cleaned = '+$cleaned';
    }
    return cleaned;
  }

  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoadingLocation = true;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showLocationError('El servicio de ubicación está desactivado');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showLocationError('Permiso de ubicación denegado');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showLocationError('Permiso de ubicación permanentemente denegado');
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
        _isLoadingLocation = false;
      });
    } catch (e) {
      _showLocationError('Error obteniendo ubicación: $e');
    }
  }

  void _showLocationError(String message) {
    setState(() {
      _isLoadingLocation = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _getGoogleMapsUrl() {
    final lat = _currentPosition?.latitude ?? widget.currentLocation?.latitude ?? -12.0464;
    final lng = _currentPosition?.longitude ?? widget.currentLocation?.longitude ?? -77.0428;
    return 'https://www.google.com/maps?q=$lat,$lng';
  }

  String _getNormalEmergencyMessage() {
    String locationUrl = _getGoogleMapsUrl();
    String message = '🚨 *EMERGENCIA - INKA TAXI* 🚨\n\n';
    message += '📍 *Mi ubicación actual:*\n';
    message += '$locationUrl\n\n';
    if (widget.destination != null) {
      message += '🎯 *Destino del viaje:* ${widget.destination}\n\n';
    }
    if (widget.driverName != null) {
      message += '👨‍💼 *Información del conductor:*\n';
      message += '• Nombre: ${widget.driverName}\n';
      if (widget.carModel != null) message += '• Vehículo: ${widget.carModel}\n';
      if (widget.licensePlate != null) message += '• Placa: ${widget.licensePlate}\n\n';
    }
    message += '⏰ *Hora del reporte:* ${DateTime.now().toString()}\n\n';
    message += '⚠️ *Necesito ayuda inmediata*';
    return message;
  }

  String _getAccidentEmergencyMessage() {
    String locationUrl = _getGoogleMapsUrl();
    String message = '🚨 *ACCIDENTE DE TRÁNSITO - INKA TAXI* 🚨\n\n';
    message += '🚗 *¡REPORTE DE ACCIDENTE!* 🚗\n\n';
    message += '📍 *Ubicación del accidente:*\n';
    message += '$locationUrl\n\n';
    if (widget.destination != null) {
      message += '🎯 *Destino del viaje:* ${widget.destination}\n\n';
    }
    if (widget.driverName != null) {
      message += '👨‍💼 *Información del conductor:*\n';
      message += '• Nombre: ${widget.driverName}\n';
      if (widget.carModel != null) message += '• Vehículo: ${widget.carModel}\n';
      if (widget.licensePlate != null) message += '• Placa: ${widget.licensePlate}\n\n';
    }
    message += '⏰ *Hora del accidente:* ${DateTime.now().toString()}\n\n';
    message += '🆘 *INFORMACIÓN CRÍTICA:*\n';
    message += '• He sufrido un accidente de tránsito\n';
    message += '• Requiero asistencia médica URGENTE\n';
    message += '• Necesito apoyo policial inmediato\n';
    message += '• Posibles heridos en el vehículo\n\n';
    message += '🚑 *ENVIAR AMBULANCIA Y POLICÍA*';
    return message;
  }

  Future<void> _shareLocation({bool isAccident = false}) async {
    try {
      final message = isAccident ? _getAccidentEmergencyMessage() : _getNormalEmergencyMessage();
      await Share.share(
        message,
        subject: isAccident ? 'Accidente - INKA TAXI' : 'Emergencia - INKA TAXI',
      );
    } catch (e) {
      _showErrorSnackBar('Error compartiendo ubicación: $e');
    }
  }

  Future<void> _callEmergency(String number) async {
    final Uri url = Uri.parse('tel:$number');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    } else {
      _showErrorSnackBar('No se puede realizar la llamada a $number');
    }
  }

  Future<void> _sendWhatsAppToContact(String number, String message) async {
    try {
      final cleanedNumber = _cleanPhoneNumber(number);
      final encodedMessage = Uri.encodeComponent(message);
      final Uri url = Uri.parse('https://wa.me/$cleanedNumber?text=$encodedMessage');

      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      } else {
        final Uri alternateUrl = Uri.parse('whatsapp://send?phone=$cleanedNumber&text=$encodedMessage');
        if (await canLaunchUrl(alternateUrl)) {
          await launchUrl(alternateUrl);
        } else {
          _showErrorSnackBar('No se pudo abrir WhatsApp. Verifica que esté instalado.');
        }
      }
    } catch (e) {
      _showErrorSnackBar('Error al abrir WhatsApp: $e');
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showEmergencyTypeSelection() {
    if (!_hasWhatsAppContacts) {
      _showNoContactsDialog();
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1A2E),
              Color(0xFF16213E),
            ],
          ),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            SizedBox(height: 16),
            Text(
              'Tipo de Emergencia',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 20,
              ),
            ),
            SizedBox(height: 20),
            _buildEmergencyTypeOption(
              '🚨 Emergencia Normal',
              'Necesito ayuda inmediata',
              EmergencyType.normal,
              Color(0xFFFF6B6B),
            ),
            SizedBox(height: 12),
            _buildEmergencyTypeOption(
              '🚗 Accidente de Tránsito',
              'He sufrido un accidente',
              EmergencyType.accident,
              Color(0xFFFF8C42),
            ),
            SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyTypeOption(String title, String subtitle, EmergencyType type, Color color) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [
            color.withOpacity(0.15),
            color.withOpacity(0.05),
          ],
        ),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            _activateEmergencyMode(type);
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(0.4),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    type == EmergencyType.accident ? Icons.car_crash_rounded : Icons.warning_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showWhatsAppContactSelection({bool isAccident = false}) {
    if (!_hasWhatsAppContacts) {
      _showNoContactsDialog();
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1A2E),
              Color(0xFF16213E),
            ],
          ),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: EdgeInsets.all(20),
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            SizedBox(height: 16),
            Text(
              'Seleccionar Contacto',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            SizedBox(height: 4),
            Text(
              isAccident ? 'Enviar reporte de accidente' : 'Enviar alerta de emergencia',
              style: GoogleFonts.poppins(
                color: Colors.white60,
                fontSize: 12,
              ),
            ),
            SizedBox(height: 16),
            Expanded(
              child: _isLoadingContacts
                  ? Center(child: CircularProgressIndicator(color: Color(0xFF25D366)))
                  : ListView.builder(
                itemCount: _emergencyContactsList.length,
                itemBuilder: (context, index) {
                  final contact = _emergencyContactsList[index];
                  final phone = _cleanPhoneNumber(contact['phone'] ?? '');
                  return Container(
                    margin: EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF25D366).withOpacity(0.1),
                          Colors.transparent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Color(0xFF25D366).withOpacity(0.2)),
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Color(0xFF25D366),
                        radius: 18,
                        child: Icon(Icons.person_rounded, color: Colors.white, size: 16),
                      ),
                      title: Text(
                        contact['name'] ?? 'Sin nombre',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        phone,
                        style: GoogleFonts.poppins(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Icon(Icons.send_rounded, color: Color(0xFF25D366), size: 18),
                      onTap: () {
                        Navigator.pop(context);
                        final message = isAccident ? _getAccidentEmergencyMessage() : _getNormalEmergencyMessage();
                        _sendWhatsAppToContact(contact['phone'] ?? '', message);
                      },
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

  void _showNoContactsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.contact_support_rounded, color: Color(0xFFFFB74D), size: 24),
            SizedBox(width: 8),
            Text(
              'Sin Contactos',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: Text(
          'No se encontraron contactos de emergencia. Por favor, agrega contactos en tu perfil para poder enviar mensajes de emergencia.',
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 13,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'ENTENDIDO',
              style: GoogleFonts.poppins(
                color: Color(0xFFFFB74D),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _activateEmergencyMode(EmergencyType type) {
    if (!_hasWhatsAppContacts) {
      _showNoContactsForEmergencyDialog();
      return;
    }

    setState(() {
      _emergencyActivated = true;
      _selectedEmergencyType = type;
    });

    _animationController.repeat(reverse: true);
    _showEmergencyAlert(type);
    _sendToAllContacts(type);
  }

  void _sendToAllContacts(EmergencyType type) {
    final message = type == EmergencyType.accident ? _getAccidentEmergencyMessage() : _getNormalEmergencyMessage();
    for (final contact in _emergencyContactsList.take(3)) {
      final phone = contact['phone'] ?? '';
      if (phone.isNotEmpty) {
        _sendWhatsAppToContact(phone, message);
      }
    }
  }

  void _showNoContactsForEmergencyDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Color(0xFFFFB74D), size: 24),
            SizedBox(width: 8),
            Text(
              'Contactos Requeridos',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: Text(
          'Para activar el modo emergencia necesitas tener contactos de emergencia registrados. Ve a tu perfil y agrega al menos un contacto.',
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 13,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'ENTENDIDO',
              style: GoogleFonts.poppins(
                color: Color(0xFFFFB74D),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showEmergencyAlert(EmergencyType type) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFF6B6B),
                Color(0xFFEE5A6F),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Color(0xFFFF6B6B).withOpacity(0.5),
                blurRadius: 20,
                spreadRadius: 3,
              ),
            ],
          ),
          padding: EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.emergency_rounded, color: Colors.white, size: 40),
              ),
              SizedBox(height: 16),
              Text(
                type == EmergencyType.accident ? 'ACCIDENTE REPORTADO' : 'EMERGENCIA ACTIVADA',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12),
              Text(
                type == EmergencyType.accident
                    ? '¡Se ha reportado un accidente! Tu ubicación e información del viaje están siendo compartidas con tus contactos y autoridades. Mantén la calma y espera ayuda.'
                    : 'Se ha activado el modo emergencia. Tu ubicación e información del viaje están siendo compartidas con tus contactos. Mantén la calma y contacta a las autoridades.',
                style: GoogleFonts.poppins(
                  color: Colors.white.withOpacity(0.95),
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    setState(() {
                      _emergencyActivated = false;
                      _selectedEmergencyType = null;
                      _animationController.stop();
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Color(0xFFFF6B6B),
                    padding: EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'DESACTIVAR EMERGENCIA',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyButton() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _pulseAnimation.value,
            child: Transform.rotate(
              angle: _rotateAnimation.value,
              child: GestureDetector(
                onTap: _hasWhatsAppContacts ? _showEmergencyTypeSelection : null,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: _hasWhatsAppContacts
                          ? [
                        Color(0xFFFF6B6B),
                        Color(0xFFEE5A6F),
                        Color(0xFFD84A5C),
                      ]
                          : [
                        Colors.grey.shade600,
                        Colors.grey.shade700,
                        Colors.grey.shade800,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_hasWhatsAppContacts ? Color(0xFFFF6B6B) : Colors.grey).withOpacity(0.5),
                        blurRadius: 25,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Container(
                    margin: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.emergency_rounded,
                          color: Colors.white,
                          size: 50,
                        ),
                        SizedBox(height: 8),
                        Text(
                          _hasWhatsAppContacts ? 'SOS' : 'BLOQUEADO',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickActions() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Acciones Rápidas',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.3,
            children: [
              _buildQuickActionCard(
                'Compartir\nUbicación',
                Icons.my_location_rounded,
                Color(0xFF3B82F6),
                    () => _shareLocation(isAccident: false),
              ),
              _buildQuickActionCard(
                'WhatsApp\nContactos',
                Icons.chat_rounded,
                Color(0xFF25D366),
                    () => _showWhatsAppContactSelection(isAccident: false),
                isEnabled: _hasWhatsAppContacts,
              ),
              _buildQuickActionCard(
                'Reportar\nAccidente',
                Icons.car_crash_rounded,
                Color(0xFFFF8C42),
                    () => _showWhatsAppContactSelection(isAccident: true),
                isEnabled: _hasWhatsAppContacts,
              ),
              _buildQuickActionCard(
                'Llamar\nPolicía',
                Icons.local_police_rounded,
                Color(0xFF8B5CF6),
                    () => _callEmergency('105'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionCard(String title, IconData icon, Color color, VoidCallback onTap, {bool isEnabled = true}) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isEnabled
              ? [
            color.withOpacity(0.2),
            color.withOpacity(0.05),
          ]
              : [
            Colors.grey.withOpacity(0.2),
            Colors.grey.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isEnabled ? color.withOpacity(0.3) : Colors.grey.withOpacity(0.2),
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isEnabled ? onTap : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isEnabled ? color : Colors.grey,
                    shape: BoxShape.circle,
                    boxShadow: isEnabled
                        ? [
                      BoxShadow(
                        color: color.withOpacity(0.4),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ]
                        : [],
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                SizedBox(height: 8),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: isEnabled ? Colors.white : Colors.grey,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyContacts() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Contactos de Emergencia',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          SizedBox(height: 12),
          ..._officialEmergencyContacts.map((contact) => _buildEmergencyContactCard(contact)),
        ],
      ),
    );
  }

  Widget _buildEmergencyContactCard(EmergencyContact contact) {
    return Container(
      margin: EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            contact.color.withOpacity(0.15),
            Colors.transparent,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: contact.color.withOpacity(0.3), width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _callEmergency(contact.number),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: contact.color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: contact.color.withOpacity(0.4),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(contact.icon, color: Colors.white, size: 18),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        contact.number,
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (contact.whatsapp != null)
                      Container(
                        margin: EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: Color(0xFF25D366).withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: () => _sendWhatsAppToContact(contact.whatsapp!, _getNormalEmergencyMessage()),
                          icon: Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 16),
                          iconSize: 16,
                          padding: EdgeInsets.all(6),
                        ),
                      ),
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: contact.color,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.phone_rounded, color: Colors.white, size: 14),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRideInfo() {
    if (widget.driverName == null && widget.destination == null) {
      return SizedBox.shrink();
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Información del Viaje',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFF8C42).withOpacity(0.15),
                  Color(0xFFFF8C42).withOpacity(0.05),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Color(0xFFFF8C42).withOpacity(0.3), width: 1.5),
            ),
            child: Column(
              children: [
                if (widget.driverName != null) ...[
                  _buildInfoRow('Conductor', widget.driverName!, Icons.person_rounded, Color(0xFFFF8C42)),
                  SizedBox(height: 12),
                ],
                if (widget.carModel != null) ...[
                  _buildInfoRow('Vehículo', widget.carModel!, Icons.directions_car_rounded, Color(0xFFFF8C42)),
                  SizedBox(height: 12),
                ],
                if (widget.licensePlate != null) ...[
                  _buildInfoRow('Placa', widget.licensePlate!, Icons.badge_rounded, Color(0xFFFF8C42)),
                  SizedBox(height: 12),
                ],
                if (widget.destination != null) ...[
                  _buildInfoRow('Destino', widget.destination!, Icons.place_rounded, Color(0xFFFF8C42)),
                  SizedBox(height: 12),
                ],
                if (widget.ridePrice != null) ...[
                  _buildInfoRow('Tarifa', 'S/ ${widget.ridePrice!}', Icons.payments_rounded, Color(0xFFFF8C42)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  color: Colors.white60,
                  fontSize: 11,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFF0F0F1E),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1A1A2E),
              Color(0xFF0F0F1E),
            ],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                floating: true,
                leading: IconButton(
                  icon: Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                title: Text(
                  'Emergencia',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                actions: [
                  if (_isLoadingLocation)
                    Container(
                      padding: EdgeInsets.all(6),
                      margin: EdgeInsets.only(right: 8),
                      child: CircularProgressIndicator(
                        color: Color(0xFFFF6B6B),
                        strokeWidth: 2,
                      ),
                    ),
                ],
              ),
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    SizedBox(height: 8),
                    Text(
                      'Presiona en caso de\nemergencia',
                      style: GoogleFonts.poppins(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 8),
                    Center(child: _buildEmergencyButton()),
                    if (!_hasWhatsAppContacts)
                      Container(
                        margin: EdgeInsets.symmetric(horizontal: 20),
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Color(0xFFFFB74D).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Color(0xFFFFB74D).withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Color(0xFFFFB74D), size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Agrega contactos de emergencia en tu perfil',
                                style: GoogleFonts.poppins(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(height: 20),
                    _buildQuickActions(),
                    SizedBox(height: 24),
                    _buildEmergencyContacts(),
                    SizedBox(height: 24),
                    _buildRideInfo(),
                    SizedBox(height: 24),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'En caso de emergencia real, mantén la calma y contacta inmediatamente a las autoridades. Tu seguridad es lo más importante.',
                        style: GoogleFonts.poppins(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 10,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmergencyContact {
  final String name;
  final String number;
  final EmergencyType type;
  final IconData icon;
  final Color color;
  final String? whatsapp;

  EmergencyContact({
    required this.name,
    required this.number,
    required this.type,
    required this.icon,
    required this.color,
    this.whatsapp,
  });
}

enum EmergencyType {
  normal,
  accident,
  police,
  ambulance,
  fire,
  medical,
}