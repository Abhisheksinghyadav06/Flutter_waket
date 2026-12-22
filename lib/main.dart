import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:waket/data/models/event_model.dart';
import 'package:waket/features/auth/screens/login_screen.dart';
import 'package:waket/features/vendor/screens/assign_waiters_screen.dart';
import 'package:waket/features/vendor/screens/create_event_screen.dart';
import 'package:waket/features/vendor/screens/vendor_main_screen.dart';
import 'package:waket/features/waiter/screens/waiter_main_screen.dart';
import 'package:waket/providers/auth_provider.dart';
import 'package:waket/providers/vendor_provider.dart';
import 'package:waket/providers/waiter_event_provider.dart';
import 'package:waket/providers/waiter_provider.dart';

import 'core/theme/app_theme.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (kDebugMode && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await FirebaseAuth.instance.setSettings(
        appVerificationDisabledForTesting: false,
        forceRecaptchaFlow: true,
      );

      debugPrint('WAKET: reCAPTCHA verification enabled');
    } catch (error) {
      debugPrint('WAKET: reCAPTCHA configuration error: $error');
    }
  }

  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: kReleaseMode
          ? AndroidProvider.playIntegrity
          : AndroidProvider.debug,
      appleProvider: AppleProvider.debug,
    );
  } catch (error) {
    debugPrint('Firebase App Check initialization warning: $error');
  }

  runApp(const WaketApp());
}

class WaketApp extends StatelessWidget {
  const WaketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => WaiterEventProvider()),
        ChangeNotifierProvider(create: (_) => VendorProvider()),
        ChangeNotifierProvider(create: (_) => WaiterProvider()),
      ],
      child: MaterialApp(
        title: 'WAKET - Smart Hospitality WMS',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        routes: {
          '/createEvent': (_) => const CreateEventScreen(),
          '/assignWaiter': (context) {
            final event =
                ModalRoute.of(context)!.settings.arguments as EventModel;
            return AssignWaitersScreen(event: event);
          },
        },
        home: const AppInitializationWrapper(),
      ),
    );
  }
}

class AppInitializationWrapper extends StatefulWidget {
  const AppInitializationWrapper({super.key});

  @override
  State<AppInitializationWrapper> createState() =>
      _AppInitializationWrapperState();
}

class _AppInitializationWrapperState extends State<AppInitializationWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _fadeAnimation;
  Timer? _navigationTimer;
  bool _navigationStarted = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );
    _animationController.forward();
    _checkAuthAndNavigate();
  }

  Future<void> _checkAuthAndNavigate() async {
    _navigationTimer = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted || _navigationStarted) return;
      _navigationStarted = true;

      final profile = await context.read<AuthProvider>().restoreSession();
      if (!mounted) return;

      final Widget destination;
      if (profile?.role == 'vendor') {
        destination = const VendorMainScreen();
      } else if (profile?.role == 'waiter') {
        destination = const WaiterMainScreen();
      } else {
        destination = const LoginScreen();
      }

      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => destination));
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.work_history,
                  size: 64,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'WAKET',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Smart Hospitality WMS',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.textVariant,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 48),
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
