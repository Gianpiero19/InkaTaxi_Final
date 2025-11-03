import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'welcome_screen.dart';
import 'permission_screen.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onCompleted;

  const OnboardingScreen({super.key, required this.onCompleted});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> _onboardingData = [
    {
      'title': 'Bienvenido a InKaTaxi',
      'description': 'Tu viaje seguro, tu tiempo vale oro. Disfruta de la mejor experiencia de transporte.',
      'image': '🚖',
      'color': Color(0xFFFFD700),
      'gradient': [Color(0xFFFFD700), Color(0xFFFFC400)],
    },
    {
      'title': 'Negocia tu precio',
      'description': 'Tú decides cuánto pagar. Propón el precio que consideres justo por tu viaje.',
      'image': '💰',
      'color': Color(0xFFFFB800),
      'gradient': [Color(0xFFFFB800), Color(0xFFFFA000)],
    },
    {
      'title': 'Experiencia Premium',
      'description': 'Disfruta de una interfaz elegante y un servicio de primera calidad.',
      'image': '🎨',
      'color': Color(0xFFFFC107),
      'gradient': [Color(0xFFFFC107), Color(0xFFFFA000)],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: Stack(
        children: [
          // Fondos decorativos con gradientes
          _buildBackgroundGradients(size),

          SafeArea(
            child: Column(
              children: [
                // Botón de saltar en la esquina superior derecha
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 20, top: 10),
                    child: TextButton(
                      onPressed: () {
                        widget.onCompleted();
                      },
                      child: Text(
                        'Saltar',
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),

                Expanded(
                  flex: 7,
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _onboardingData.length,
                    onPageChanged: (int page) {
                      setState(() => _currentPage = page);
                    },
                    itemBuilder: (_, index) {
                      return OnboardingPage(
                        title: _onboardingData[index]['title']!,
                        description: _onboardingData[index]['description']!,
                        image: _onboardingData[index]['image']!,
                        color: _onboardingData[index]['color']!,
                        gradient: _onboardingData[index]['gradient']!,
                      );
                    },
                  ),
                ),

                // Indicadores de página personalizados
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: _buildPageIndicator(),
                  ),
                ),

                // Botón de siguiente/comenzar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_currentPage < _onboardingData.length - 1) {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeIn,
                          );
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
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
                            _currentPage == _onboardingData.length - 1
                                ? 'Comenzar'
                                : 'Siguiente',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _currentPage == _onboardingData.length - 1
                                ? Iconsax.tick_circle
                                : Iconsax.arrow_right_2,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackgroundGradients(Size size) {
    return Stack(
      children: [
        // Gradiente circular grande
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

        // Gradiente circular más pequeño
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

        // Líneas decorativas
        _buildDecorativeLines(size),
      ],
    );
  }

  Widget _buildDecorativeLines(Size size) {
    return Stack(
      children: [
        // Línea diagonal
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

        // Línea horizontal
        Positioned(
          top: size.height * 0.5,
          left: -size.width * 0.1,
          child: Container(
            width: size.width * 1.2,
            height: 1,
            color: const Color(0xFFD4AF37).withOpacity(0.1),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPageIndicator() {
    List<Widget> indicators = [];
    for (int i = 0; i < _onboardingData.length; i++) {
      indicators.add(
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: _currentPage == i ? 24 : 8,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            color: _currentPage == i
                ? const Color(0xFFD4AF37)
                : Colors.grey.withOpacity(0.5),
          ),
        ),
      );
    }
    return indicators;
  }
}

class OnboardingPage extends StatelessWidget {
  final String title;
  final String description;
  final String image;
  final Color color;
  final List<Color> gradient;

  const OnboardingPage({
    super.key,
    required this.title,
    required this.description,
    required this.image,
    required this.color,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Ilustración/emoji con contenedor decorativo
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradient,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.4),
                  blurRadius: 20,
                  spreadRadius: 2,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Center(
              child: Text(
                image,
                style: const TextStyle(fontSize: 80),
              ),
            ),
          ),

          const SizedBox(height: 40),

          // Título
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.2,
            ),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // Descripción
          Text(
            description,
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: Colors.white70,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}