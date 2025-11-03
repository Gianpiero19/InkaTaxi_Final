import 'package:app_inka_taxi/pages/auth/role_selection_modal.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../home/home_screen.dart';
import 'package:app_inka_taxi/pages/homedrive/home_driver_screen.dart';// Importa la pantalla del conductor
import 'register_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  String? _selectedRole;
  bool _loading = false;
  bool _termsAccepted = false;
  bool _obscurePassword = true;

  void _showRoleSelectionModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RoleSelectionModal(
        currentRole: _selectedRole,
        onRoleSelected: (role) {
          setState(() => _selectedRole = role);
          Navigator.pop(context);
        },
      ),
    );
  }

  Future<void> _login() async {
    if (_emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _selectedRole == null ||
        !_termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa todos los campos y acepta los términos'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      if (mounted) {
        // Redirigir según el rol seleccionado
        if (_selectedRole == 'driver') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => HomeDriveScreen(role: _selectedRole!),
            ),
          );
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => HomeScreen(role: _selectedRole!),
            ),
          );
        }
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Ocurrió un error';
      if (e.code == 'user-not-found') message = 'Usuario no encontrado';
      if (e.code == 'wrong-password') message = 'Contraseña incorrecta';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),

            // Encabezado con título más grande (manteniendo Inter)
            Center(
              child: Column(
                children: [
                  Text(
                    'InKaTaxi',
                    style: GoogleFonts.inter(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFD4AF37),
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Inicia sesión en tu cuenta',
                    style: GoogleFonts.montserrat( // Montserrat - Profesional
                      fontSize: 16,
                      color: Colors.white70,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // Selector de rol
            Text(
              'TIPO DE USUARIO ',
              style: GoogleFonts.montserrat( // Montserrat - Profesional
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                // Tarjeta de Conductor
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedRole = 'driver');
                    },
                    child: Container(
                      height: 120,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _selectedRole == 'driver' ? const Color(0xFF1A1A1A) : const Color(0xFF0D0D0D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _selectedRole == 'driver' ? const Color(0xFF4CAF50) : const Color(0xFF262626),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _selectedRole == 'driver' ? const Color(0xFF4CAF50).withOpacity(0.1) : const Color(0xFF1A1A1A),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.directions_car_rounded,
                              color: _selectedRole == 'driver' ? const Color(0xFF4CAF50) : Colors.white70,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Conductor',
                            style: GoogleFonts.montserrat(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _selectedRole == 'driver' ? const Color(0xFF4CAF50) : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // Tarjeta de Pasajero
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedRole = 'passenger');
                    },
                    child: Container(
                      height: 120,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _selectedRole == 'passenger' ? const Color(0xFF1A1A1A) : const Color(0xFF0D0D0D),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _selectedRole == 'passenger' ? const Color(0xFF6B8EFF) : const Color(0xFF262626),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _selectedRole == 'passenger' ? const Color(0xFF6B8EFF).withOpacity(0.1) : const Color(0xFF1A1A1A),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.person_rounded,
                              color: _selectedRole == 'passenger' ? const Color(0xFF6B8EFF) : Colors.white70,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Pasajero',
                            style: GoogleFonts.montserrat(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: _selectedRole == 'passenger' ? const Color(0xFF6B8EFF) : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Campo de email
            Text(
              'CORREO ELECTRÓNICO',
              style: GoogleFonts.montserrat( // Montserrat - Profesional
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              style: GoogleFonts.montserrat( // Montserrat - Profesional
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'tu.correo@ejemplo.com',
                hintStyle: GoogleFonts.montserrat(
                  color: Colors.white54,
                  fontSize: 16,
                ),
                filled: true,
                fillColor: const Color(0xFF0D0D0D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: Color(0xFFD4AF37), width: 1.5),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 18),
                prefixIcon: const Icon(
                  Icons.email_outlined,
                  color: Color(0xFFD4AF37),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Campo de contraseña
            Text(
              'CONTRASEÑA',
              style: GoogleFonts.montserrat( // Montserrat - Profesional
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: GoogleFonts.montserrat( // Montserrat - Profesional
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'Ingresa tu contraseña',
                hintStyle: GoogleFonts.montserrat(
                  color: Colors.white54,
                  fontSize: 16,
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFFD4AF37),
                  ),
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                ),
                filled: true,
                fillColor: const Color(0xFF0D0D0D),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: Color(0xFFD4AF37), width: 1.5),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 18),
                prefixIcon: const Icon(
                  Icons.lock_outline_rounded,
                  color: Color(0xFFD4AF37),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Olvidé mi contraseña
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  // Funcionalidad de recuperación de contraseña
                },
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '¿Olvidaste tu contraseña?',
                  style: GoogleFonts.montserrat( // Montserrat - Profesional
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Términos y condiciones
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() => _termsAccepted = !_termsAccepted);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _termsAccepted
                          ? const Color(0xFFD4AF37)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: const Color(0xFFD4AF37),
                        width: 1.5,
                      ),
                    ),
                    child: _termsAccepted
                        ? const Icon(
                      Icons.check,
                      size: 18,
                      color: Colors.black,
                    )
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _termsAccepted = !_termsAccepted);
                    },
                    child: Text.rich(
                      TextSpan(
                        text: 'Acepto los ',
                        style: GoogleFonts.montserrat( // Montserrat - Profesional
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: 'términos y condiciones',
                            style: GoogleFonts.montserrat(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          const TextSpan(text: ' y la '),
                          TextSpan(
                            text: 'política de privacidad',
                            style: GoogleFonts.montserrat(
                              color: const Color(0xFFD4AF37),
                              fontWeight: FontWeight.w500,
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

            const SizedBox(height: 32),

            // Botón de inicio de sesión
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_termsAccepted &&
                    _selectedRole != null &&
                    _emailController.text.isNotEmpty &&
                    _passwordController.text.isNotEmpty)
                    ? _login
                    : null,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  backgroundColor: const Color(0xFFD4AF37),
                  foregroundColor: Colors.black,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  textStyle: GoogleFonts.montserrat( // Montserrat - Profesional
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.black,
                  ),
                )
                    : const Text('Iniciar sesión'),
              ),
            ),

            const SizedBox(height: 24),

            // Enlace de registro
            Center(
              child: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const RegisterScreen()),
                  );
                },
                child: RichText(
                  text: TextSpan(
                    text: '¿No tienes cuenta? ',
                    style: GoogleFonts.montserrat( // Montserrat - Profesional
                      color: Colors.white70,
                      fontSize: 15,
                    ),
                    children: [
                      TextSpan(
                        text: 'Regístrate',
                        style: GoogleFonts.montserrat(
                          color: const Color(0xFFD4AF37),
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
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
    );
  }
}