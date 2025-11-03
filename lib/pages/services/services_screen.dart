// services_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/service_card.dart';

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      body: SafeArea(
        child: Column(
          children: [
            // Header fijo
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Servicios Disponibles',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4AF37).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFFD4AF37),
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),

            // Contenido principal
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Título principal
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Elige tu servicio',
                          style: GoogleFonts.poppins(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Selecciona la opción que mejor se adapte a tu viaje',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.white70,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Lista de servicios
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            ServiceCard(
                              icon: Icons.directions_car_rounded,
                              title: 'InKaTaxi',
                              description: 'Viaje estándar seguro y confiable',
                              price: 'S/ 25',
                              color: const Color(0xFFD4AF37),
                            ),
                            ServiceCard(
                              icon: Icons.airline_seat_recline_extra_rounded,
                              title: 'InKaTaxi Plus',
                              description: 'Experiencia premium con mayor comodidad',
                              price: 'S/ 40',
                              color: const Color(0xFF6C63FF),
                            ),
                            ServiceCard(
                              icon: Icons.group_rounded,
                              title: 'InKaTaxi Group',
                              description: 'Ideal para grupos de 4 personas',
                              price: 'S/ 60',
                              color: const Color(0xFF00B4D8),
                            ),
                            ServiceCard(
                              icon: Icons.luggage_rounded,
                              title: 'InKaTaxi Cargo',
                              description: 'Especializado para paquetes y encomiendas',
                              price: 'S/ 35',
                              color: const Color(0xFF4CAF50),
                            ),
                            ServiceCard(
                              icon: Icons.two_wheeler_rounded,
                              title: 'InKaMoto',
                              description: 'Rápido, económico y ágil en el tráfico',
                              price: 'S/ 18',
                              color: const Color(0xFFFF6B35),
                            ),
                            ServiceCard(
                              icon: Icons.airport_shuttle_rounded,
                              title: 'InKaVan',
                              description: 'Capacidad para 6 personas con equipaje',
                              price: 'S/ 75',
                              color: const Color(0xFF9C27B0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}