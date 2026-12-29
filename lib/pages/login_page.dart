import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosLoginPage extends StatefulWidget {
  const PosLoginPage({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosLoginPage> createState() => _PosLoginPageState();
}

class _PosLoginPageState extends State<PosLoginPage> {
  final _emailCtrl =
      TextEditingController(text: PosSupabaseConfig.defaultAdminEmail);
  final _passCtrl = TextEditingController();
  bool _isAdminTab = true;
  bool _obscure = true;
  bool _busy = false;
  String? _statusMessage;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  bool get _looksLikeAdmin =>
      _emailCtrl.text.trim().toLowerCase() ==
      PosSupabaseConfig.defaultAdminEmail;

  void _selectMode(bool adminMode) {
    if (_isAdminTab == adminMode) return;
    setState(() {
      _isAdminTab = adminMode;
      _error = null;
      _statusMessage = null;
      if (adminMode) {
        _emailCtrl.text = PosSupabaseConfig.defaultAdminEmail;
      } else if (_emailCtrl.text.trim().toLowerCase() ==
          PosSupabaseConfig.defaultAdminEmail) {
        _emailCtrl.clear();
      }
      _passCtrl.clear();
    });
  }

  Future<void> _handleLogin() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = 'Please enter both email and password.');
      return;
    }

    final isAdminEmail =
        email.toLowerCase() == PosSupabaseConfig.defaultAdminEmail;
    setState(() {
      _busy = true;
      _error = null;
      _statusMessage = isAdminEmail
          ? 'Signing in as Admin (unrestricted access)…'
          : 'Verifying Restaurant Wi-Fi & GPS location…';
    });

    try {
      await widget.controller.signIn(email: email, password: pass);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _statusMessage = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final adminModeActive = _isAdminTab || _looksLikeAdmin;

    return Scaffold(
      backgroundColor: PosColors.canvas,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              decoration: BoxDecoration(
                color: PosColors.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: PosColors.border),
                boxShadow: [
                  BoxShadow(
                    color: PosColors.emerald.withValues(alpha: 0.12),
                    blurRadius: 42,
                    offset: const Offset(0, 20),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 26, horizontal: 24),
                    color: PosColors.sidebarDeep,
                    child: Column(
                      children: [
                        const PosLotusMark(size: 54),
                        const SizedBox(height: 10),
                        Text(
                          'SRI TABEMASHOU',
                          style: PosText.display(
                            24,
                            color: Colors.white,
                            weight: FontWeight.w600,
                          ).copyWith(letterSpacing: 1.5),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'POS RESTAURANT SYSTEM  •  VIJAYAWADA',
                          style: PosText.body(
                            10,
                            color: PosColors.goldLight,
                            weight: FontWeight.w600,
                            letterSpacing: 2.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Staff Sign In',
                          style: PosText.display(26, color: PosColors.emerald),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Admin can sign in from anywhere. Staff logins are protected by Restaurant Wi-Fi & GPS verification.',
                          style: PosText.body(12.5, color: PosColors.muted),
                        ),
                        const SizedBox(height: 16),
                        _roleToggle(),
                        const SizedBox(height: 14),
                        _securityNoticeBanner(adminModeActive),
                        const SizedBox(height: 18),
                        Text(
                          adminModeActive ? 'Admin Email' : 'Staff Email',
                          style: PosText.body(
                            12,
                            color: PosColors.emerald,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _handleLogin(),
                          decoration: _inputDeco(
                            adminModeActive
                                ? PosSupabaseConfig.defaultAdminEmail
                                : 'staff@sritabemashou.com',
                            Icons.mail_outline_rounded,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Password',
                          style: PosText.body(
                            12,
                            color: PosColors.emerald,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _passCtrl,
                          obscureText: _obscure,
                          onSubmitted: (_) => _handleLogin(),
                          decoration: _inputDeco(
                            adminModeActive
                                ? 'Enter admin password'
                                : 'Enter staff password from Admin',
                            Icons.lock_outline_rounded,
                          ).copyWith(
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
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
                        if (_statusMessage != null && _busy) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: PosColors.infoBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: PosColors.infoText,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _statusMessage!,
                                    style: PosText.body(
                                      12,
                                      color: PosColors.infoText,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: PosColors.dangerBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    PosColors.dangerText.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.gpp_bad_outlined,
                                    size: 18,
                                    color: PosColors.dangerText,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: PosText.body(
                                      12.5,
                                      color: PosColors.dangerText,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: PosColors.emerald,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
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
                              : Text(
                                  adminModeActive
                                      ? 'Sign In as Admin  →'
                                      : 'Verify & Open POS Terminal  →',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PosColors.surfaceWarm,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PosColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _roleChip(
              label: 'Admin Login',
              icon: Icons.admin_panel_settings_outlined,
              selected: _isAdminTab,
              onTap: () => _selectMode(true),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _roleChip(
              label: 'Staff Login',
              icon: Icons.badge_outlined,
              selected: !_isAdminTab,
              onTap: () => _selectMode(false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _roleChip({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _busy ? null : onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? PosColors.emerald : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? PosColors.goldLight : PosColors.muted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: PosText.body(
                12.5,
                color: selected ? Colors.white : PosColors.ink,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _securityNoticeBanner(bool adminModeActive) {
    if (adminModeActive) {
      return Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: PosColors.successBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: PosColors.successText.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.public_rounded,
              size: 17,
              color: PosColors.successText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Admin can log in from anywhere with no Wi-Fi or GPS restrictions. Change your password anytime inside Settings.',
                style: PosText.body(
                  11.5,
                  color: PosColors.successText,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: PosColors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PosColors.warningText.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.wifi_lock_rounded,
            size: 17,
            color: PosColors.warningText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Staff Security: You must be connected to the Restaurant Wi-Fi or physically at the restaurant (GPS allowed) to sign in.',
              style: PosText.body(
                11.5,
                color: PosColors.warningText,
                weight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, size: 18, color: PosColors.goldDark),
        filled: true,
        fillColor: PosColors.canvas,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: PosColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: PosColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: PosColors.gold),
        ),
      );
}
