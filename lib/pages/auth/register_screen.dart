import 'package:app_inka_taxi/pages/auth/role_selection_modal.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'login_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import '../home/home_screen.dart';
import '../homedrive/home_driver_screen.dart';
import 'package:firebase_database/firebase_database.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  // Campos adicionales para conductores
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _carModelController = TextEditingController();
  final TextEditingController _carColorController = TextEditingController();
  final TextEditingController _carYearController = TextEditingController();
  final TextEditingController _licensePlateController = TextEditingController();

  // Campos para contactos de emergencia
  final List<TextEditingController> _emergencyContactControllers = [
    TextEditingController(),
    TextEditingController(),
  ];
  final List<TextEditingController> _emergencyPhoneControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  String? _selectedRole;
  bool _loading = false;
  bool _obscurePassword = true;
  bool _termsAccepted = false;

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

  Future<void> _register() async {
    // Validación básica
    if (_emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _nameController.text.isEmpty ||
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

    // Validación adicional para conductores
    if (_selectedRole == 'driver') {
      if (_phoneController.text.isEmpty ||
          _carModelController.text.isEmpty ||
          _carColorController.text.isEmpty ||
          _carYearController.text.isEmpty ||
          _licensePlateController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Completa toda la información del vehículo'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    // Validar que al menos un contacto de emergencia esté completo
    bool hasValidEmergencyContact = false;
    for (int i = 0; i < _emergencyContactControllers.length; i++) {
      if (_emergencyContactControllers[i].text.isNotEmpty &&
          _emergencyPhoneControllers[i].text.isNotEmpty) {
        hasValidEmergencyContact = true;
        break;
      }
    }

    if (!hasValidEmergencyContact) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Agrega al menos un contacto de emergencia completo'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      // Crear usuario en Firebase Authentication
      UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Preparar datos del usuario
      Map<String, dynamic> userData = {
        'uid': userCredential.user!.uid,
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'role': _selectedRole,
        'createdAt': ServerValue.timestamp,
      };

      // Agregar contactos de emergencia
      List<Map<String, dynamic>> emergencyContacts = [];
      for (int i = 0; i < _emergencyContactControllers.length; i++) {
        if (_emergencyContactControllers[i].text.isNotEmpty &&
            _emergencyPhoneControllers[i].text.isNotEmpty) {
          emergencyContacts.add({
            'name': _emergencyContactControllers[i].text.trim(),
            'phone': _emergencyPhoneControllers[i].text.trim(),
            'isActive': true,
          });
        }
      }

      userData['emergencyContacts'] = emergencyContacts;

      // Si es conductor, agregar información del vehículo
      if (_selectedRole == 'driver') {
        userData.addAll({
          'phone': _phoneController.text.trim(),
          'carModel': _carModelController.text.trim(),
          'carColor': _carColorController.text.trim(),
          'carYear': int.parse(_carYearController.text.trim()),
          'licensePlate': _licensePlateController.text.trim().toUpperCase(),
          'rating': 5.0,
          'completedRides': 0,
          'isVerified': false,
        });

        // Guardar en nodo de conductores
        final DatabaseReference driverRef = FirebaseDatabase.instance
            .ref()
            .child('drivers')
            .child(userCredential.user!.uid);
        await driverRef.set(userData);
      }

      // Guardar en nodo de usuarios
      final DatabaseReference userRef = FirebaseDatabase.instance
          .ref()
          .child('users')
          .child(userCredential.user!.uid);
      await userRef.set(userData);

      if (mounted) {
        // Redirigir según el rol
        if (_selectedRole == 'driver') {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => const HomeDriveScreen(role: 'driver'),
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
      if (e.code == 'email-already-in-use') message = 'El correo ya está en uso';
      if (e.code == 'weak-password') message = 'La contraseña es muy débil';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar datos: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildEmergencyContactSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),

        // Separador visual
        Row(
          children: [
            Expanded(
              child: Divider(
                color: Colors.white.withOpacity(0.2),
                thickness: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'CONTACTOS DE EMERGENCIA',
                style: GoogleFonts.montserrat(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFF6B6B),
                  letterSpacing: 1.2,
                ),
              ),
            ),
            Expanded(
              child: Divider(
                color: Colors.white.withOpacity(0.2),
                thickness: 1,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Información sobre contactos de emergencia
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFFF6B6B).withOpacity(0.3),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.emergency_outlined,
                color: const Color(0xFFFF6B6B),
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Estos contactos recibirán alertas automáticas en caso de emergencia durante tus viajes. Agrega al menos un contacto.',
                  style: GoogleFonts.montserrat(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Lista de contactos de emergencia
        ...List.generate(_emergencyContactControllers.length, (index) {
          return Column(
            children: [
              if (index > 0) const SizedBox(height: 16),
              Text(
                'CONTACTO DE EMERGENCIA ${index + 1}',
                style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _emergencyContactControllers[index],
                      style: GoogleFonts.montserrat(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Nombre del contacto',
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
                            color: Color(0xFFFF6B6B),
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                          color: const Color(0xFFFF6B6B),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _emergencyPhoneControllers[index],
                      keyboardType: TextInputType.phone,
                      style: GoogleFonts.montserrat(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Teléfono',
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
                            color: Color(0xFFFF6B6B),
                            width: 1.5,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        prefixIcon: Icon(
                          Icons.phone_outlined,
                          color: const Color(0xFFFF6B6B),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        }),

        const SizedBox(height: 16),

        // Información adicional
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: const Color(0xFFD4AF37),
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Estos contactos recibirán tu ubicación automáticamente en caso de activar el botón de emergencia.',
                  style: GoogleFonts.montserrat(
                    color: Colors.white60,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          'Crear cuenta',
          style: GoogleFonts.montserrat(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.black,
        elevation: 0,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Color(0xFFD4AF37)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(
              'Completa tus datos para comenzar',
              style: GoogleFonts.montserrat(
                fontSize: 17,
                color: Colors.white70,
                fontWeight: FontWeight.w400,
              ),
            ),
            const SizedBox(height: 32),

            // Selector de rol
            Text(
              'SELECCIONA TU ROL',
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white70,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: _showRoleSelectionModal,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D0D0D),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _selectedRole == 'driver'
                        ? const Color(0xFF4CAF50)
                        : _selectedRole == 'passenger'
                        ? const Color(0xFF6B8EFF)
                        : const Color(0xFF262626),
                    width: 1.5,
                  ),
                  boxShadow: _selectedRole != null
                      ? [
                    BoxShadow(
                      color: _selectedRole == 'driver'
                          ? const Color(0xFF4CAF50).withOpacity(0.2)
                          : const Color(0xFF6B8EFF).withOpacity(0.2),
                      blurRadius: 8,
                      spreadRadius: 1,
                      offset: const Offset(0, 2),
                    )
                  ]
                      : null,
                ),
                child: Row(
                  children: [
                    if (_selectedRole != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _selectedRole == 'driver'
                                ? [
                              const Color(0xFF4CAF50).withOpacity(0.3),
                              const Color(0xFF4CAF50).withOpacity(0.1),
                            ]
                                : [
                              const Color(0xFF6B8EFF).withOpacity(0.3),
                              const Color(0xFF6B8EFF).withOpacity(0.1),
                            ],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selectedRole == 'driver'
                                ? const Color(0xFF4CAF50).withOpacity(0.5)
                                : const Color(0xFF6B8EFF).withOpacity(0.5),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          _selectedRole == 'driver'
                              ? Icons.directions_car_rounded
                              : Icons.person_rounded,
                          color: _selectedRole == 'driver'
                              ? const Color(0xFF4CAF50)
                              : const Color(0xFF6B8EFF),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.4),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.person_outline_rounded,
                          color: Colors.grey,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedRole != null
                                ? _selectedRole == 'driver'
                                ? 'Conductor'
                                : 'Pasajero'
                                : 'Selecciona tu rol',
                            style: GoogleFonts.montserrat(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          if (_selectedRole != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              _selectedRole == 'driver'
                                  ? 'Ofrece servicios de transporte'
                                  : 'Solicita viajes fácilmente',
                              style: GoogleFonts.montserrat(
                                fontSize: 13,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _selectedRole == 'driver'
                            ? const Color(0xFF4CAF50).withOpacity(0.1)
                            : _selectedRole == 'passenger'
                            ? const Color(0xFF6B8EFF).withOpacity(0.1)
                            : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_drop_down_rounded,
                        color: _selectedRole == 'driver'
                            ? const Color(0xFF4CAF50)
                            : _selectedRole == 'passenger'
                            ? const Color(0xFF6B8EFF)
                            : const Color(0xFFD4AF37),
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Campo de nombre
            _buildTextField(
              controller: _nameController,
              label: 'NOMBRE COMPLETO',
              hint: 'Ingresa tu nombre completo',
              icon: Icons.person_outline_rounded,
            ),

            const SizedBox(height: 20),

            // Campo de email
            _buildTextField(
              controller: _emailController,
              label: 'CORREO ELECTRÓNICO',
              hint: 'tu.correo@ejemplo.com',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
            ),

            const SizedBox(height: 20),

            // Campo de contraseña
            Text(
              'CONTRASEÑA',
              style: GoogleFonts.montserrat(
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
              style: GoogleFonts.montserrat(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'Crea una contraseña segura',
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

            // ============ CONTACTOS DE EMERGENCIA ============
            _buildEmergencyContactSection(),

            // ============ CAMPOS ADICIONALES PARA CONDUCTORES ============
            if (_selectedRole == 'driver') ...[
              const SizedBox(height: 32),

              // Separador visual
              Row(
                children: [
                  Expanded(
                    child: Divider(
                      color: Colors.white.withOpacity(0.2),
                      thickness: 1,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'INFORMACIÓN DEL VEHÍCULO',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4CAF50),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Divider(
                      color: Colors.white.withOpacity(0.2),
                      thickness: 1,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              _buildTextField(
                controller: _phoneController,
                label: 'TELÉFONO',
                hint: 'Ej: 987654321',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 20),

              _buildTextField(
                controller: _carModelController,
                label: 'MODELO DEL VEHÍCULO',
                hint: 'Ej: Toyota Corolla',
                icon: Icons.directions_car_outlined,
              ),

              const SizedBox(height: 20),

              _buildTextField(
                controller: _carColorController,
                label: 'COLOR DEL VEHÍCULO',
                hint: 'Ej: Blanco',
                icon: Icons.palette_outlined,
              ),

              const SizedBox(height: 20),

              _buildTextField(
                controller: _carYearController,
                label: 'AÑO DEL VEHÍCULO',
                hint: 'Ej: 2022',
                icon: Icons.calendar_today_outlined,
                keyboardType: TextInputType.number,
              ),

              const SizedBox(height: 20),

              _buildTextField(
                controller: _licensePlateController,
                label: 'PLACA DEL VEHÍCULO',
                hint: 'Ej: ABC-123',
                icon: Icons.pin_outlined,
                textCapitalization: TextCapitalization.characters,
              ),

              const SizedBox(height: 20),

              // Información sobre verificación
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF4CAF50).withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      color: Color(0xFF4CAF50),
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tu información será verificada antes de poder comenzar a recibir viajes',
                        style: GoogleFonts.montserrat(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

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
                        style: GoogleFonts.montserrat(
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

            // Botón de crear cuenta
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_termsAccepted &&
                    _selectedRole != null &&
                    _nameController.text.isNotEmpty &&
                    _emailController.text.isNotEmpty &&
                    _passwordController.text.isNotEmpty)
                    ? _register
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
                  textStyle: GoogleFonts.montserrat(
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
                    : const Text('Crear cuenta'),
              ),
            ),

            const SizedBox(height: 24),

            // Enlace de inicio de sesión
            Center(
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: RichText(
                  text: TextSpan(
                    text: '¿Ya tienes cuenta? ',
                    style: GoogleFonts.montserrat(
                      color: Colors.white70,
                      fontSize: 15,
                    ),
                    children: [
                      TextSpan(
                        text: 'Inicia sesión',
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.words,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white70,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          style: GoogleFonts.montserrat(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w400,
          ),
          decoration: InputDecoration(
            hintText: hint,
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
                color: Color(0xFFD4AF37),
                width: 1.5,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            prefixIcon: Icon(
              icon,
              color: const Color(0xFFD4AF37),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    // Dispose de todos los controllers
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _carModelController.dispose();
    _carColorController.dispose();
    _carYearController.dispose();
    _licensePlateController.dispose();

    for (var controller in _emergencyContactControllers) {
      controller.dispose();
    }
    for (var controller in _emergencyPhoneControllers) {
      controller.dispose();
    }
    super.dispose();
  }
}