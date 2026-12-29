import 'package:flutter/material.dart';
import 'pages/login_page.dart';
import 'pages/pos_shell.dart';
import 'state/pos_controller.dart';
import 'theme/pos_theme.dart';

void main() => runApp(const SriTabemashouPosApp());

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
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: PosColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: PosColors.emerald,
          primary: PosColors.emerald,
          secondary: PosColors.gold,
          surface: PosColors.surface,
        ),
      ),
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (!_controller.isAuthenticated) {
            return PosLoginPage(controller: _controller);
          }
          return PosShell(controller: _controller);
        },
      ),
    );
  }
}
