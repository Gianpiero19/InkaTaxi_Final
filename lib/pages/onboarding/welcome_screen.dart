import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import 'permission_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Stack(
        children: [
          // Fondos decorativos con gradientes y formas
          Positioned(
            top: -size.height * 0.15,
            right: -size.width * 0.2,
            child: Container(
              width: size.width * 0.7,
              height: size.width * 0.7,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFD4AF37).withOpacity(0.15),
                    const Color(0xFF121212).withOpacity(0.01),
                  ],
                ),
                shape: BoxShape.circle,
              ),
            ),
          ),

          Positioned(
            bottom: -size.height * 0.2,
            left: -size.width * 0.3,
            child: Container(
              width: size.width * 0.8,
              height: size.width * 0.8,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF1A1A1A).withOpacity(0.8),
                    const Color(0xFF121212).withOpacity(0.01),
                  ],
                ),
                shape: BoxShape.circle,
              ),
            ),
          ),

          // Líneas largas decorativas
          _buildLongDecorativeLines(size),

          // Contenido principal
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: SizedBox(
              height: size.height,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),

                  // Card central con diseño limpio
                  Center(
                    child: Container(
                      constraints: BoxConstraints(maxWidth: 480),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A).withOpacity(0.7),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withOpacity(0.3),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF000000).withOpacity(0.6),
                            blurRadius: 20,
                            spreadRadius: 2,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Icono
                          Container(
                            padding: const EdgeInsets.all(25),
                            decoration: BoxDecoration(
                              color: const Color(0xFF121212),
                              shape: BoxShape.circle,

                            ),
                            child: const Icon(
                              Icons.local_taxi_rounded,
                              size: 60,
                              color: Color(0xFFD4AF37),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Nombre con gradiente
                          ShaderMask(
                            shaderCallback: (bounds) {
                              return const LinearGradient(
                                colors: [
                                  Color(0xFFD4AF37),
                                  Color(0xFFF5E3A9),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ).createShader(bounds);
                            },
                            blendMode: BlendMode.srcIn,
                            child: Text(
                              'InKaTaxi',
                              style: GoogleFonts.poppins(
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Subtítulo
                          Text(
                            'Tu viaje premium comienza aquí',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          const SizedBox(height: 16),

                          // Separador decorativo
                          Container(
                            height: 1,
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  const Color(0xFFD4AF37).withOpacity(0.3),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Chip Premium
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: Color(0xFFD4AF37),
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Servicio Premium',
                                  style: GoogleFonts.poppins(
                                    color: const Color(0xFFD4AF37),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Botones
                  Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (_, __, ___) => const LoginScreen(),
                                transitionsBuilder: (_, animation, __, child) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: const Color(0xFF121212),
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 5,
                            shadowColor: const Color(0xFFD4AF37).withOpacity(0.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Iniciar Sesión',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (_, __, ___) => const RegisterScreen(),
                                transitionsBuilder: (_, animation, __, child) {
                                  return SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(1, 0),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  );
                                },
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            side: const BorderSide(
                              color: Color(0xFFD4AF37),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Crear Cuenta',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                  color: const Color(0xFFD4AF37),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.person_add_alt_rounded, size: 20, color: Color(0xFFD4AF37)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 32),

                  // Términos
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PermissionScreen()),
                      );
                    },
                    child: RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        text: 'Al continuar, aceptas los ',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: 'Términos de Servicio',
                            style: GoogleFonts.poppins(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const TextSpan(text: ' y '),
                          TextSpan(
                            text: 'Política de Privacidad',
                            style: GoogleFonts.poppins(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),



                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Construye líneas decorativas largas
  Widget _buildLongDecorativeLines(Size size) {
    return Stack(
      children: [
        // Línea diagonal superior muy larga (cruzando toda la pantalla)
        Positioned(
          top: size.height * 0.2,
          left: -size.width * 0.2,
          child: Transform.rotate(
            angle: 0.4,
            child: Container(
              width: size.width * 1.4,
              height: 1,
              color: const Color(0xFFD4AF37).withOpacity(0.15),
            ),
          ),
        ),


        // Línea horizontal central larga
        Positioned(
          top: size.height * 0.5,
          left: -size.width * 0.1,
          child: Container(
            width: size.width * 1.2,
            height: 1,
            color: const Color(0xFFD4AF37).withOpacity(0.1),
          ),
        ),

        // Línea vertical izquierda larga
        Positioned(
          top: -size.height * 0.1,
          left: size.width * 0.15,
          child: Container(
            width: 1,
            height: size.height * 1.2,
            color: const Color(0xFFD4AF37).withOpacity(0.1),
          ),
        ),

        // Línea vertical derecha larga
        Positioned(
          top: -size.height * 0.1,
          right: size.width * 0.15,
          child: Container(
            width: 1,
            height: size.height * 1.2,
            color: const Color(0xFFD4AF37).withOpacity(0.1),
          ),
        ),

        // Línea diagonal secundaria superior
        Positioned(
          top: size.height * 0.35,
          left: -size.width * 0.1,
          child: Transform.rotate(
            angle: 0.2,
            child: Container(
              width: size.width * 0.8,
              height: 1,
              color: const Color(0xFFD4AF37).withOpacity(0.1),
            ),
          ),
        ),

        // Línea diagonal secundaria inferior
        Positioned(
          bottom: size.height * 0.35,
          right: -size.width * 0.1,
          child: Transform.rotate(
            angle: -0.2,
            child: Container(
              width: size.width * 0.8,
              height: 1,
              color: const Color(0xFFD4AF37).withOpacity(0.1),
            ),
          ),
        ),
      ],
    );
  }
}