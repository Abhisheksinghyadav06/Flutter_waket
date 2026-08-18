import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:waket/features/vendor/screens/assign_waiters_screen.dart';
import 'package:waket/features/vendor/screens/create_event_screen.dart';
import 'package:waket/features/vendor/screens/vendor_main_screen.dart';
import 'package:waket/features/waiter/screens/waiter_main_screen.dart';
import 'package:waket/providers/waiter_event_provider.dart';
import 'package:waket/providers/waiter_provider.dart';
import 'firebase_options.dart';
import 'package:waket/data/models/event_model.dart';

import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/vendor_provider.dart';
import 'features/auth/screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase once using platform-specific options
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check Initialization (Safe catch to prevent crashes on shared test devices)
  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: kReleaseMode
          ? AndroidProvider.playIntegrity
          : AndroidProvider.debug,
      appleProvider: AppleProvider.debug,
    );
  } catch (e) {
    debugPrint("App Check initialization error: $e");
  }

  runApp(const WaketApp());
}

class WaketApp extends StatelessWidget {
  const WaketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => WaiterEventProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => VendorProvider()),
        ChangeNotifierProvider(create: (_) => WaiterProvider()),
      ],
      child: MaterialApp(
        title: 'WAKET - Smart Hospitality WMS',
        routes: {
          "/createEvent": (context) => const CreateEventScreen(),
          "/assignWaiter": (context) {
            final event =
                ModalRoute.of(context)!.settings.arguments as EventModel;
            return AssignWaitersScreen(event: event);
          },
        },
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AppInitializationWrapper(),
      ),
    );
  }
}

/// A smooth, transitional screen that mimics the Splash/Init phase and checks authentication state.
class AppInitializationWrapper extends StatefulWidget {
  const AppInitializationWrapper({super.key});

  @override
  State<AppInitializationWrapper> createState() =>
      _AppInitializationWrapperState();
}

class _AppInitializationWrapperState extends State<AppInitializationWrapper>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _animationController.forward();
    _checkAuthAndNavigate();
  }

  void _checkAuthAndNavigate() async {
    _navigationTimer = Timer(const Duration(milliseconds: 2200), () async {
      if (!mounted) return;

      final User? currentUser = FirebaseAuth.instance.currentUser;

      if (currentUser == null) {
        _navigateTo(const LoginScreen());
        return;
      }

      try {
        // Check if user is a Vendor
        final vendorDoc = await FirebaseFirestore.instance
            .collection('vendors')
            .doc(currentUser.uid)
            .get();

        if (!mounted) return;
        if (vendorDoc.exists) {
          _navigateTo(const VendorMainScreen());
          return;
        }

        // Check if user is a Waiter
        final waiterDoc = await FirebaseFirestore.instance
            .collection('waiters')
            .doc(currentUser.uid)
            .get();

        if (!mounted) return;
        if (waiterDoc.exists) {
          _navigateTo(const WaiterMainScreen());
          return;
        }

        // Fallback profile missing case
        _navigateTo(const LoginScreen());
      } catch (e) {
        if (!mounted) return;
        _navigateTo(const LoginScreen());
      }
    });
  }

  void _navigateTo(Widget screen) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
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
                      color: AppColors.primary.withValues(alpha: 0.3),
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
