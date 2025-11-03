import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/services_screen.dart';
import '../activity/activity_screen_driver.dart';
import 'package:app_inka_taxi/pages/account/account_screen_driver.dart';
import '../../widgets/custom_bottom_nav.dart';
import 'driver_map_widget.dart';
import 'driver_ride_sheet.dart';

class HomeDriveScreen extends StatefulWidget {
  final String role;
  const HomeDriveScreen({super.key, required this.role});

  @override
  State<HomeDriveScreen> createState() => _HomeDriveScreenState();
}

class _HomeDriveScreenState extends State<HomeDriveScreen> {
  int _currentIndex = 0;
  final DraggableScrollableController _sheetController = DraggableScrollableController();

  // Estado del conductor
  bool _isOnline = false;
  bool _hasActiveRide = false;
  Map<String, dynamic>? _currentRide;

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _updateScreens();
  }

  void _updateScreens() {
    _screens = [
      DriverMapScreen(
        isOnline: _isOnline,
        hasActiveRide: _hasActiveRide,
        currentRide: _currentRide,
        onToggleOnline: _toggleOnlineStatus,
        onRideAccepted: _acceptRide,
        onRideCompleted: _completeRide,
        onRideStatusChanged: _updateRideStatus,
      ),
      const ServicesScreen(),
      const DriverActivityScreen(),
      const DriverAccountScreen(),
    ];
  }

  void _toggleOnlineStatus() {
    setState(() {
      _isOnline = !_isOnline;
      if (!_isOnline) {
        _hasActiveRide = false;
        _currentRide = null;
      }
      _updateScreens();
    });
  }

  void _acceptRide(Map<String, dynamic> ride) {
    setState(() {
      _hasActiveRide = true;
      _currentRide = ride;
      _updateScreens();
    });
  }

  void _completeRide() {
    setState(() {
      _hasActiveRide = false;
      _currentRide = null;
      _updateScreens();
    });
  }

  void _updateRideStatus(String status) {
    if (_currentRide != null) {
      setState(() {
        _currentRide?['status'] = status;
      });
    }
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Stack(
        children: [
          _screens[_currentIndex],
          if (_currentIndex == 0)
            DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: _hasActiveRide ? 0.5 : 0.25,
              minChildSize: _hasActiveRide ? 0.3 : 0.15,
              maxChildSize: _hasActiveRide ? 0.8 : 0.5,
              builder: (context, scrollController) {
                return DriverRideSheet(
                  scrollController: scrollController,
                  isOnline: _isOnline,
                  hasActiveRide: _hasActiveRide,
                  currentRide: _currentRide,
                  onToggleOnline: _toggleOnlineStatus,
                  onRideAccepted: _acceptRide,
                  onRideCompleted: _completeRide,
                  onRideStatusChanged: _updateRideStatus,
                );
              },
            ),
        ],
      ),
      bottomNavigationBar: CustomBottomNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
//  DRIVER MAP SCREEN
// ---------------------------------------------------------------------------

class DriverMapScreen extends StatefulWidget {
  final bool isOnline;
  final bool hasActiveRide;
  final Map<String, dynamic>? currentRide;
  final VoidCallback onToggleOnline;
  final Function(Map<String, dynamic>) onRideAccepted;
  final VoidCallback onRideCompleted;
  final Function(String) onRideStatusChanged;

  const DriverMapScreen({
    super.key,
    required this.isOnline,
    required this.hasActiveRide,
    this.currentRide,
    required this.onToggleOnline,
    required this.onRideAccepted,
    required this.onRideCompleted,
    required this.onRideStatusChanged,
  });

  @override
  State<DriverMapScreen> createState() => _DriverMapScreenState();
}

class _DriverMapScreenState extends State<DriverMapScreen> {
  bool _isMapLoading = true;

  void _showFullMap(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xFF1E1E1E),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1A1A1A),
            foregroundColor: Colors.white,
            title: Text(
              'Mapa Conductor',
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
          body: DriverMapWidget(
            isOnline: widget.isOnline,
            hasActiveRide: widget.hasActiveRide,
            currentRide: widget.currentRide,
            onToggleOnline: widget.onToggleOnline,
            onRideAccepted: widget.onRideAccepted,
            onRideCompleted: widget.onRideCompleted,
            onRideStatusChanged: widget.onRideStatusChanged,
            key: ValueKey('driver_full_map_${widget.isOnline}_${widget.hasActiveRide}'),
          ),
        ),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        DriverMapWidget(
          isOnline: widget.isOnline,
          hasActiveRide: widget.hasActiveRide,
          currentRide: widget.currentRide,
          onToggleOnline: widget.onToggleOnline,
          onRideAccepted: widget.onRideAccepted,
          onRideCompleted: widget.onRideCompleted,
          onRideStatusChanged: widget.onRideStatusChanged,
          key: ValueKey('driver_main_map_${widget.isOnline}_${widget.hasActiveRide}'),
          onLoadingStateChanged: (isLoading) {
            if (mounted) {
              setState(() {
                _isMapLoading = isLoading;
              });
            }
          },
        ),

        // Botón para mapa completo
        if (!_isMapLoading)
          Positioned(
            top: 60,
            right: 20,
            child: GestureDetector(
              onTap: () => _showFullMap(context),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.map_outlined,
                  color: Color(0xFFD4AF37),
                  size: 28,
                ),
              ),
            ),
          ),

        // Indicador de estado (Online/Offline)
        if (!_isMapLoading)
          Positioned(
            top: 60,
            left: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: widget.isOnline ? const Color(0xFF4CAF50) : const Color(0xFFF44336),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isOnline ? 'EN LÍNEA' : 'OFFLINE',
                    style: GoogleFonts.montserrat(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}