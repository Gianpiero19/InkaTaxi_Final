import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';

// Páginas principales
import 'pages/onboarding/onboarding_screen.dart';
import 'pages/auth/login_screen.dart';
import 'pages/home/home_screen.dart';
import 'package:app_inka_taxi/pages/services/ride_state_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializa Firebase
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ✅ Instancia de Realtime Database con URL definida correctamente
  FirebaseDatabase database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: "https://appinka-taxi-default-rtdb.firebaseio.com",
  );

  // ✅ Mantener sincronizados los datos importantes
  database.ref().keepSynced(true);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => RideStateService()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Inka Taxi',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
          useMaterial3: true,
        ),
        home: const InitialScreen(),
      ),
    );
  }
}

/// Pantalla inicial que decide si mostrar el Onboarding o la autenticación
class InitialScreen extends StatefulWidget {
  const InitialScreen({super.key});

  @override
  State<InitialScreen> createState() => _InitialScreenState();
}

class _InitialScreenState extends State<InitialScreen> {
  bool _showOnboarding = true;

  @override
  Widget build(BuildContext context) {
    // Si se debe mostrar el onboarding, se muestra
    if (_showOnboarding) {
      return OnboardingScreen(
        onCompleted: () {
          setState(() {
            _showOnboarding = false;
          });
        },
      );
    }

    // Si ya completamos el onboarding, pasamos al login o home
    return const AuthGate();
  }
}

/// Controla si el usuario está logueado o no
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Mientras se conecta a Firebase Auth
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // Si el usuario ya inició sesión
        if (snapshot.hasData) {
          return const HomeScreen(role: 'Usuario');
        }

        // Si el usuario no está autenticado
        return const LoginScreen();
      },
    );
  }
}