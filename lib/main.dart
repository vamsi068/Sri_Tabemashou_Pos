import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'pages/login_page.dart';
import 'pages/pos_shell.dart';
import 'state/pos_controller.dart';
import 'theme/pos_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initializeFirebase();
  runApp(const SriTabemashouPosApp());
}

Future<void> _initializeFirebase() async {
  final isSupported =
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;
  if (!isSupported) return;
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    await FirebaseAnalytics.instance.logAppOpen();
  } catch (e) {
    debugPrint('Firebase initialization skipped: $e');
  }
}

class SriTabemashouPosApp extends StatefulWidget {
  const SriTabemashouPosApp({super.key, this.controller});

  final PosController? controller;

  @override
  State<SriTabemashouPosApp> createState() => _SriTabemashouPosAppState();
}

class _SriTabemashouPosAppState extends State<SriTabemashouPosApp> {
  late final PosController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? PosController();
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sri Tabemashou POS',
      navigatorObservers: Firebase.apps.isNotEmpty
          ? [FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance)]
          : const [],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: PosColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: PosColors.emerald,
          primary: PosColors.emerald,
          secondary: PosColors.gold,
          surface: PosColors.surface,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme().copyWith(
          displayLarge: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          displayMedium: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          displaySmall: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          headlineLarge: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          headlineMedium: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          headlineSmall: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
          titleLarge: GoogleFonts.lora(color: PosColors.ink, fontWeight: FontWeight.w600),
        ),
      ),
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.isRestoringSession && !_controller.isAuthenticated) {
            return const Scaffold(
              backgroundColor: PosColors.canvas,
              body: Center(
                child: CircularProgressIndicator(color: PosColors.emerald),
              ),
            );
          }
          if (!_controller.isAuthenticated) {
            return PosLoginPage(controller: _controller);
          }
          return PosShell(controller: _controller);
        },
      ),
    );
  }
}
