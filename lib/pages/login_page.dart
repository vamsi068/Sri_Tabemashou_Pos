import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';

class PosLoginPage extends StatefulWidget {
  const PosLoginPage({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosLoginPage> createState() => _PosLoginPageState();
}

class _PosLoginPageState extends State<PosLoginPage> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _rememberMe = true;
  bool _busy = false;
  String? _error;

  static const String _leftArtworkAsset = 'assets/logo/login_panel_bg.jpg';
  static const String _fullBackdropAsset = 'assets/logo/login_backdrop.jpg';

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please enter both email and password.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.controller.signIn(email: email, password: pass);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showForgotPasswordHelp() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Password Help',
            style: PosText.display(20, color: PosColors.ink)),
        content: Text(
          'Need a password reset? Please contact your restaurant administrator to reset your login credentials.',
          style: PosText.body(13, color: PosColors.body),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 860;

    // Warm twilight dusk color-grade matrix: shifts background away from
    // pine-teal into a contrasting deep indigo-plum & warm sunset amber palette
    // so the pine-teal + Washi cream login card pops with dramatic depth.
    const duskColorMatrix = <double>[
      0.92, 0.22, 0.08, 0, 14, // R: warm sunset rose/amber lift
      0.06, 0.56, 0.22, 0, 2,  // G: soften teal dominance
      0.16, 0.18, 0.88, 0, 24, // B: rich twilight indigo depth
      0,    0,    0,    1, 0,
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF141526),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Softly blurred, twilight color-graded scenic Japanese backdrop (optical depth-of-field)
          ClipRect(
            child: Transform.scale(
              scale: 1.06,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 6.5, sigmaY: 6.5),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(duskColorMatrix),
                  child: Image.asset(
                    _fullBackdropAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    errorBuilder: (_, _, _) =>
                        Container(color: const Color(0xFF141526)),
                  ),
                ),
              ),
            ),
          ),
          // 2. Warm dusk atmosphere & edge vignette for strong foreground separation
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF2B182E).withValues(alpha: 0.42),
                  const Color(0xFF161930).withValues(alpha: 0.28),
                  const Color(0xFF3E2226).withValues(alpha: 0.46),
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.0,
                colors: [
                  const Color(0xFFF3B778).withValues(alpha: 0.10),
                  const Color(0xFF0A0B16).withValues(alpha: 0.56),
                ],
              ),
            ),
          ),
          // 3. Elevated 3D floating login card
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 1040 : 480),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        PosColors.goldLight.withValues(alpha: 0.65),
                        Colors.white.withValues(alpha: 0.22),
                        PosColors.gold.withValues(alpha: 0.45),
                      ],
                    ),
                    boxShadow: [
                      // Tight dark contact shadow
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.52),
                        blurRadius: 20,
                        spreadRadius: -4,
                        offset: const Offset(0, 12),
                      ),
                      // Deep mid-field 3D elevation shadow
                      BoxShadow(
                        color: const Color(0xFF080A14).withValues(alpha: 0.58),
                        blurRadius: 58,
                        spreadRadius: 4,
                        offset: const Offset(0, 28),
                      ),
                      // Wide subtle golden-amber ambient glow behind the card
                      BoxShadow(
                        color: PosColors.gold.withValues(alpha: 0.16),
                        blurRadius: 90,
                        spreadRadius: 2,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: PosColors.surface,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: isWide
                        ? IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                    flex: 5,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minHeight: 540),
                                      child: _buildLeftArtwork(isWide: true),
                                    )),
                                Expanded(
                                    flex: 5, child: _buildRightWashiForm()),
                              ],
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                height: 310,
                                child: _buildLeftArtwork(isWide: false),
                              ),
                              _buildRightWashiForm(),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftArtwork({required bool isWide}) {
    return Semantics(
      label: 'Sri Tabemashou Restaurant POS',
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: PosColors.sidebarDeep),
          Positioned.fill(
            child: Image.asset(
              _leftArtworkAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [PosColors.sidebarDeep, PosColors.emerald],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Sri Tabemashou',
                  style: PosText.display(28, color: Colors.white),
                ),
              ),
            ),
          ),
          // Subtle inner depth shadow along the seam & edges so artwork feels inset
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: 18,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Colors.black.withValues(alpha: 0.24),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Keep accessible brand text for screen readers / tests without altering artwork
          const Positioned(
            left: -9999,
            child: Text('Sri Tabemashou'),
          ),
        ],
      ),
    );
  }

  Widget _buildRightWashiForm() {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        // Subtle warm Washi cream paper with delicate Sakura petals & Seigaiha waves
        Positioned.fill(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFAF4),
                  Color(0xFFFFF6EC),
                ],
              ),
            ),
            child: CustomPaint(painter: _WashiSakuraPainter()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 42, vertical: 34),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'WELCOME BACK',
                style: PosText.body(
                  11,
                  color: PosColors.emerald,
                  weight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 30,
                  height: 2,
                  decoration: BoxDecoration(
                    color: PosColors.dangerText,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Sign In',
                style: PosText.display(32,
                    color: PosColors.ink, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              RichText(
                text: TextSpan(
                  style: PosText.body(13, color: PosColors.muted),
                  children: [
                    const TextSpan(text: 'Enter your '),
                    TextSpan(
                      text: 'email',
                      style: PosText.body(13,
                          color: PosColors.ink, weight: FontWeight.w600),
                    ),
                    const TextSpan(
                        text: ' and password to open the POS terminal.'),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Email',
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: PosText.body(13.5, color: PosColors.ink),
                decoration: _inputDeco(
                  'Enter your email',
                  Icons.mail_outline_rounded,
                  focusedBorderAccent: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Password',
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                onSubmitted: (_) => _handleLogin(),
                style: PosText.body(13.5, color: PosColors.ink),
                decoration: _inputDeco(
                  'Enter your password',
                  Icons.lock_outline_rounded,
                ).copyWith(
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: PosColors.muted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => setState(() => _rememberMe = !_rememberMe),
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: _rememberMe,
                            activeColor: PosColors.emerald,
                            side: const BorderSide(color: PosColors.tealBorder),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            onChanged: (v) =>
                                setState(() => _rememberMe = v ?? true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Remember me',
                          style: PosText.body(12, color: PosColors.body),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _showForgotPasswordHelp,
                    child: Text(
                      'Forgot password?',
                      style: PosText.body(12,
                          color: PosColors.emerald, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PosColors.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: PosColors.dangerText.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.gpp_bad_outlined,
                            size: 18, color: PosColors.dangerText),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: PosText.body(12.5,
                              color: PosColors.dangerText,
                              weight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [PosColors.emeraldLight, PosColors.sidebarDeep],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: PosColors.emerald.withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: _busy ? null : _handleLogin,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Sign In  →',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Need help? Contact your ',
                      style: PosText.body(12, color: PosColors.muted)),
                  InkWell(
                    onTap: _showForgotPasswordHelp,
                    child: Text(
                      'administrator',
                      style: PosText.body(12,
                          color: PosColors.emerald, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 24, height: 1, color: PosColors.border),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.spa_outlined,
                        size: 13, color: PosColors.emerald),
                  ),
                  Container(width: 24, height: 1, color: PosColors.border),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDeco(
    String hint,
    IconData icon, {
    bool focusedBorderAccent = false,
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle: PosText.body(13, color: PosColors.muted),
        prefixIcon: Icon(icon, size: 18, color: PosColors.emerald),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.85),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(
            color: focusedBorderAccent ? PosColors.tealBorder : PosColors.border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(
            color: focusedBorderAccent
                ? PosColors.emerald.withValues(alpha: 0.55)
                : PosColors.border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: PosColors.emerald, width: 1.5),
        ),
      );
}

/// Delicate Sakura petals (top-right / bottom-right) & Seigaiha wave lines (bottom-left)
/// matching the warm Washi right-hand panel of the login screen.
class _WashiSakuraPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Soft sakura blossom glow top-right
    final petalPaint = Paint()
      ..color = PosColors.sakuraAccent.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    void drawBlossom(Offset center, double r) {
      for (var i = 0; i < 5; i++) {
        final angle = (i * 2 * math.pi / 5) - math.pi / 2;
        final p = Offset(
          center.dx + math.cos(angle) * r * 0.55,
          center.dy + math.sin(angle) * r * 0.55,
        );
        canvas.drawCircle(p, r * 0.45, petalPaint);
      }
      canvas.drawCircle(
        center,
        r * 0.18,
        Paint()..color = PosColors.gold.withValues(alpha: 0.18),
      );
    }

    drawBlossom(Offset(size.width - 28, 42), 20);
    drawBlossom(Offset(size.width - 72, 22), 14);
    drawBlossom(Offset(size.width - 18, 86), 13);
    drawBlossom(Offset(size.width - 52, 74), 11);

    // Floating fallen petals
    canvas.save();
    canvas.translate(size.width - 42, size.height - 86);
    canvas.rotate(0.4);
    canvas.drawOval(
        const Rect.fromLTWH(-7, -4, 14, 8), petalPaint);
    canvas.restore();

    canvas.save();
    canvas.translate(size.width - 26, size.height - 46);
    canvas.rotate(-0.5);
    canvas.drawOval(
        const Rect.fromLTWH(-6, -3.5, 12, 7), petalPaint);
    canvas.restore();

    // Subtle Seigaiha concentric wave arcs bottom-left
    final wavePaint = Paint()
      ..color = PosColors.emerald.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 4; col++) {
        final cx = col * 34.0 + (row.isOdd ? 17.0 : 0.0);
        final cy = size.height - row * 18.0 + 8.0;
        for (final r in const [8.0, 14.0, 20.0]) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(cx, cy), radius: r),
            math.pi,
            math.pi,
            false,
            wavePaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
