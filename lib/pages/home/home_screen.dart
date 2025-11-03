import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/services_screen.dart';
import '../activity/activity_screen.dart';
import '../account/account_screen.dart';
import '../../widgets/custom_bottom_nav.dart';
import 'map_widget.dart';
import 'ride_request_sheet.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:app_inka_taxi/pages/services/ride_state_service.dart';

class HomeScreen extends StatefulWidget {
  final String role;
  const HomeScreen({super.key, required this.role});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final DraggableScrollableController _sheetController = DraggableScrollableController();

  LatLng? _selectedOrigin;
  LatLng? _selectedDestination;
  bool _showRoute = false;
  Map<String, dynamic>? _routeInfo;

  late List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _updateScreens();
  }

  void _onRouteInfoUpdated(Map<String, dynamic> routeInfo) {
    setState(() {
      _routeInfo = routeInfo;
    });
  }

  void _updateScreens() {
    _screens = [
      MapScreen(
        selectedOrigin: _selectedOrigin,
        selectedDestination: _selectedDestination,
        showRoute: _showRoute,
        onClearRoute: _clearRoute,
        onRouteInfoUpdated: _onRouteInfoUpdated,
        routeInfo: _routeInfo,
      ),
      const ServicesScreen(),
      const ActivityScreen(),
      const AccountScreen(),
    ];
  }

  void _clearRoute() {
    final rideState = Provider.of<RideStateService>(context, listen: false);

    setState(() {
      _selectedOrigin = null;
      _selectedDestination = null;
      _showRoute = false;
      _routeInfo = null;
      _updateScreens();
    });

    // Limpiar el estado del viaje solo si no hay viaje activo
    if (!rideState.isRideActive) {
      rideState.clearRide();
    }
  }

  void _onLocationSelected(LatLng position, bool isOrigin) {
    setState(() {
      if (isOrigin) {
        _selectedOrigin = position;
      } else {
        _selectedDestination = position;
      }

      _showRoute = _selectedOrigin != null && _selectedDestination != null;

      // Forzar recálculo de ruta
      if (_showRoute) {
        _routeInfo = null;
      }

      _updateScreens();
    });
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
              initialChildSize: 0.41,
              minChildSize: 0.15,
              maxChildSize: 0.7,
              builder: (context, scrollController) {
                return RideRequestSheet(
                  scrollController: scrollController,
                  selectedOrigin: _selectedOrigin,
                  selectedDestination: _selectedDestination,
                  onLocationSelected: _onLocationSelected,
                  onClearRoute: _clearRoute,
                  routeInfo: _routeInfo,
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
//  MAP SCREEN
// ---------------------------------------------------------------------------

class MapScreen extends StatefulWidget {
  final LatLng? selectedOrigin;
  final LatLng? selectedDestination;
  final bool showRoute;
  final VoidCallback? onClearRoute;
  final Function(Map<String, dynamic>)? onRouteInfoUpdated;
  final Map<String, dynamic>? routeInfo;

  const MapScreen({
    super.key,
    this.selectedOrigin,
    this.selectedDestination,
    this.showRoute = false,
    this.onClearRoute,
    this.onRouteInfoUpdated,
    this.routeInfo,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _isMapLoading = true;
  Map<String, dynamic>? _currentRouteInfo;

  @override
  void initState() {
    super.initState();
    _currentRouteInfo = widget.routeInfo;
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.routeInfo != oldWidget.routeInfo) {
      _currentRouteInfo = widget.routeInfo;
    }
  }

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
              'Mapa Completo',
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
            selectedOrigin: widget.selectedOrigin,
            selectedDestination: widget.selectedDestination,
            showRoute: widget.showRoute,
            onClearRoute: widget.onClearRoute,
            onRouteInfoUpdated: widget.onRouteInfoUpdated,
            routeInfo: _currentRouteInfo,
            key: ValueKey('full_map_${widget.selectedOrigin}_${widget.selectedDestination}_${_currentRouteInfo != null}'),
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
        MapWidget(
          showUserLocation: true,
          interactive: true,
          selectedOrigin: widget.selectedOrigin,
          selectedDestination: widget.selectedDestination,
          showRoute: widget.showRoute,
          onClearRoute: widget.onClearRoute,
          onRouteInfoUpdated: widget.onRouteInfoUpdated,
          routeInfo: _currentRouteInfo,
          key: ValueKey('main_map_${widget.selectedOrigin}_${widget.selectedDestination}_${_currentRouteInfo != null}'),
          onLoadingStateChanged: (isLoading) {
            if (mounted) {
              setState(() {
                _isMapLoading = isLoading;
              });
            }
          },
        ),

        if (!_isMapLoading)
          Positioned(
            top: 169,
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
      ],
    );
  }
}