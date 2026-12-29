import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosSettingsPage extends StatefulWidget {
  const PosSettingsPage({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosSettingsPage> createState() => _PosSettingsPageState();
}

class _PosSettingsPageState extends State<PosSettingsPage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _serviceCtrl;

  // Admin password change controllers
  final _currentPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();
  bool _obscureCurrentPw = true;
  bool _obscureNewPw = true;
  bool _changingPw = false;

  // Restaurant Wi-Fi & GPS security controllers
  late final TextEditingController _wifiLabelCtrl;
  final _manualIpCtrl = TextEditingController();
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _radiusCtrl;
  bool _detectingIp = false;
  bool _capturingGps = false;

  late PosSettingsModel _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.controller.profile;
    _draft = widget.controller.settings;
    _nameCtrl = TextEditingController(text: p.brandName);
    _branchCtrl = TextEditingController(text: _draft.branchName);
    _phoneCtrl = TextEditingController(text: p.phonePrimary);
    _emailCtrl = TextEditingController(text: p.email);
    _addressCtrl = TextEditingController(text: p.address);
    _gstCtrl = TextEditingController(text: _draft.gstRate.toStringAsFixed(2));
    _serviceCtrl =
        TextEditingController(text: _draft.serviceChargeRate.toStringAsFixed(2));
    _wifiLabelCtrl = TextEditingController(text: _draft.restaurantWifiLabel);
    _latCtrl =
        TextEditingController(text: _draft.restaurantLat.toStringAsFixed(6));
    _lngCtrl =
        TextEditingController(text: _draft.restaurantLng.toStringAsFixed(6));
    _radiusCtrl =
        TextEditingController(text: _draft.allowedRadiusMeters.toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _branchCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _gstCtrl.dispose();
    _serviceCtrl.dispose();
    _currentPwCtrl.dispose();
    _newPwCtrl.dispose();
    _confirmPwCtrl.dispose();
    _wifiLabelCtrl.dispose();
    _manualIpCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? PosColors.dangerText : PosColors.emerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final parsedLat =
          double.tryParse(_latCtrl.text.trim()) ?? _draft.restaurantLat;
      final parsedLng =
          double.tryParse(_lngCtrl.text.trim()) ?? _draft.restaurantLng;
      final parsedRadius =
          (int.tryParse(_radiusCtrl.text.trim()) ?? _draft.allowedRadiusMeters)
              .clamp(25, 5000);

      final updated = _draft.copyWith(
        branchName: _branchCtrl.text.trim(),
        gstRate: double.tryParse(_gstCtrl.text.trim()) ?? _draft.gstRate,
        serviceChargeRate: double.tryParse(_serviceCtrl.text.trim()) ??
            _draft.serviceChargeRate,
        restaurantWifiLabel: _wifiLabelCtrl.text.trim().isEmpty
            ? 'Sri Tabemashou Wi-Fi'
            : _wifiLabelCtrl.text.trim(),
        restaurantLat: parsedLat,
        restaurantLng: parsedLng,
        allowedRadiusMeters: parsedRadius,
      );
      await widget.controller.saveSettings(
        settings: updated,
        brandName: _nameCtrl.text,
        phonePrimary: _phoneCtrl.text,
        email: _emailCtrl.text,
        address: _addressCtrl.text,
      );
      if (mounted) {
        setState(() => _draft = updated);
      }
      _snack(
        'Settings, Restaurant Profile & Staff Security saved to Supabase!',
      );
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _handleChangeAdminPassword() async {
    final currentPw = _currentPwCtrl.text;
    final newPw = _newPwCtrl.text;
    final confirmPw = _confirmPwCtrl.text;

    if (currentPw.isEmpty || newPw.isEmpty) {
      _snack('Enter both your current password and new password.', error: true);
      return;
    }
    if (newPw.length < 6) {
      _snack('New password must be at least 6 characters.', error: true);
      return;
    }
    if (newPw != confirmPw) {
      _snack('New password and confirmation do not match.', error: true);
      return;
    }

    setState(() => _changingPw = true);
    try {
      await widget.controller.changeOwnPassword(
        currentPassword: currentPw,
        newPassword: newPw,
      );
      _currentPwCtrl.clear();
      _newPwCtrl.clear();
      _confirmPwCtrl.clear();
      _snack('Admin password updated successfully!');
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _changingPw = false);
    }
  }

  Future<void> _detectAndAddCurrentWifiIp() async {
    setState(() => _detectingIp = true);
    try {
      final ip = await widget.controller.detectCurrentWifiIp();
      if (ip.isEmpty) {
        _snack('Could not detect public IP address right now.', error: true);
        return;
      }
      if (!_draft.allowedWifiIps.contains(ip)) {
        setState(() {
          _draft = _draft.copyWith(
            allowedWifiIps: [..._draft.allowedWifiIps, ip],
          );
        });
        _snack('Detected Restaurant Wi-Fi IP: $ip — click Save Changes to apply.');
      } else {
        _snack('Current Restaurant Wi-Fi IP ($ip) is already allowed.');
      }
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _detectingIp = false);
    }
  }

  void _addManualIp() {
    final ip = _manualIpCtrl.text.trim();
    if (ip.isEmpty) return;
    if (!_draft.allowedWifiIps.contains(ip)) {
      setState(() {
        _draft = _draft.copyWith(
          allowedWifiIps: [..._draft.allowedWifiIps, ip],
        );
      });
    }
    _manualIpCtrl.clear();
  }

  Future<void> _captureRestaurantGps() async {
    setState(() => _capturingGps = true);
    try {
      final res = await widget.controller.captureCurrentGps();
      if (!res.hasPosition) {
        _snack(
          res.errorMessage ?? 'Unable to read GPS location from browser.',
          error: true,
        );
        return;
      }
      final pos = res.position!;
      setState(() {
        _latCtrl.text = pos.latitude.toStringAsFixed(6);
        _lngCtrl.text = pos.longitude.toStringAsFixed(6);
        _draft = _draft.copyWith(
          restaurantLat: pos.latitude,
          restaurantLng: pos.longitude,
        );
      });
      _snack(
        'Captured restaurant GPS (${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}) — click Save Changes to apply.',
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _showAddStaffDialog() async {
    final fullNameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    String selectedJob = 'Cashier';
    bool obscure = false;
    bool submitting = false;
    String? err;

    const roles = [
      'Cashier',
      'Kitchen / KDS',
      'Floor Manager',
      'Waiter / Server',
      'Delivery Coordinator',
    ];

    String generateTempPassword() {
      const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789@#';
      final rng = math.Random.secure();
      return List.generate(10, (_) => chars[rng.nextInt(chars.length)]).join();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: PosColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Row(
                children: [
                  const Icon(Icons.person_add_alt_1_rounded,
                      color: PosColors.emerald),
                  const SizedBox(width: 10),
                  Text('Add Staff Account',
                      style: PosText.display(20, color: PosColors.emerald)),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Create a login email & password for your staff member. They can only sign in when on Restaurant Wi-Fi or at the restaurant GPS location.',
                        style: PosText.body(12, color: PosColors.muted),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: fullNameCtrl,
                        decoration: _deco('Staff Full Name (e.g., Arjun Kumar)'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: _deco('Staff Login Email'),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedJob,
                        decoration: _deco('Staff Role / Station'),
                        items: roles
                            .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedJob = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: pwCtrl,
                              obscureText: obscure,
                              decoration: _deco('Staff Password (min 6 chars)').copyWith(
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setDialogState(() => obscure = !obscure),
                                  icon: Icon(
                                    obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => setDialogState(
                              () => pwCtrl.text = generateTempPassword(),
                            ),
                            child: const Text('Generate'),
                          ),
                        ],
                      ),
                      if (err != null) ...[
                        const SizedBox(height: 10),
                        Text(err!,
                            style: PosText.body(12, color: PosColors.dangerText)),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          final email = emailCtrl.text.trim();
                          final pw = pwCtrl.text;
                          final name = fullNameCtrl.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            setDialogState(
                                () => err = 'Enter a valid staff email.');
                            return;
                          }
                          if (pw.length < 6) {
                            setDialogState(() =>
                                err = 'Password must be at least 6 characters.');
                            return;
                          }
                          setDialogState(() {
                            submitting = true;
                            err = null;
                          });
                          try {
                            await widget.controller.createStaffMember(
                              email: email,
                              password: pw,
                              fullName: name.isEmpty ? email.split('@').first : name,
                              jobTitle: selectedJob,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _snack(
                              'Staff created! Share login ($email) & password with staff.',
                            );
                          } catch (e) {
                            setDialogState(() {
                              submitting = false;
                              err = e.toString();
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Create Staff Login'),
                ),
              ],
            );
          },
        );
      },
    );

    fullNameCtrl.dispose();
    emailCtrl.dispose();
    pwCtrl.dispose();
  }

  Future<void> _showResetStaffPasswordDialog(PosStaffMember staff) async {
    final pwCtrl = TextEditingController();
    bool submitting = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: PosColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: Text(
                'Reset Password — ${staff.fullName}',
                style: PosText.display(18, color: PosColors.emerald),
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Set a new password for ${staff.email}. Their active sessions will be signed out.',
                      style: PosText.body(12, color: PosColors.muted),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pwCtrl,
                      decoration: _deco('New Staff Password (min 6 chars)'),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(err!,
                          style: PosText.body(12, color: PosColors.dangerText)),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.emerald,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          if (pwCtrl.text.length < 6) {
                            setDialogState(() =>
                                err = 'Password must be at least 6 characters.');
                            return;
                          }
                          setDialogState(() {
                            submitting = true;
                            err = null;
                          });
                          try {
                            await widget.controller.resetStaffPassword(
                              userId: staff.userId,
                              newPassword: pwCtrl.text,
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _snack('Password reset for ${staff.email}.');
                          } catch (e) {
                            setDialogState(() {
                              submitting = false;
                              err = e.toString();
                            });
                          }
                        },
                  child: const Text('Update Password'),
                ),
              ],
            );
          },
        );
      },
    );

    pwCtrl.dispose();
  }

  Future<void> _toggleStaffActive(PosStaffMember staff) async {
    try {
      await widget.controller.updateStaffMember(
        userId: staff.userId,
        fullName: staff.fullName,
        jobTitle: staff.jobTitle,
        isActive: !staff.isActive,
      );
      _snack(
        staff.isActive
            ? '${staff.fullName} disabled and signed out.'
            : '${staff.fullName} re-enabled.',
      );
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _confirmDeleteStaff(PosStaffMember staff) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        title: Text('Remove Staff Account?',
            style: PosText.display(18, color: PosColors.emerald)),
        content: Text(
          'Permanently delete ${staff.fullName} (${staff.email})? They will immediately lose POS access.',
          style: PosText.body(13, color: PosColors.body),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.dangerText,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.controller.deleteStaffMember(userId: staff.userId);
      _snack('Deleted staff account ${staff.email}.');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isAdmin = c.isAdmin;

    if (!isAdmin) {
      return _buildStaffReadOnlyView(c);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, constraints) {
            final cols = constraints.maxWidth < 780
                ? 1
                : (constraints.maxWidth < 1200 ? 2 : 3);
            final cardW = (constraints.maxWidth - (cols - 1) * 18) / cols;
            final wideW = cols >= 2 ? (cardW * 2 + 18) : cardW;
            return Wrap(
              spacing: 18,
              runSpacing: 18,
              children: [
                SizedBox(width: cardW, child: _adminPasswordCard(c)),
                SizedBox(width: wideW, child: _staffAccountsCard(c)),
                SizedBox(width: wideW, child: _staffSecurityCard(c)),
                SizedBox(width: cardW, child: _loginLogsCard(c)),
                SizedBox(width: cardW, child: _profileCard()),
                SizedBox(width: cardW, child: _taxCard()),
                SizedBox(width: cardW, child: _printersCard()),
                SizedBox(width: cardW, child: _paymentMethodsCard()),
                SizedBox(width: cardW, child: _generalCard()),
              ],
            );
          }),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.emerald,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: const Text(
                'Save Changes',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffReadOnlyView(PosController c) {
    final s = c.session;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PosColors.infoBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: PosColors.infoText.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined,
                    color: PosColors.infoText),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Staff Access (${s?.jobTitle ?? 'Staff'}) — ${s?.verifiedBy ?? 'Restaurant Verified'}',
                        style: PosText.body(13.5,
                            color: PosColors.infoText, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Restaurant settings, Staff logins, and Wi-Fi / GPS security rules can only be managed by Admin (${PosSupabaseConfig.defaultAdminEmail}).',
                        style: PosText.body(12, color: PosColors.infoText),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(builder: (context, constraints) {
            final cols = constraints.maxWidth < 820 ? 1 : 2;
            final cardW = (constraints.maxWidth - (cols - 1) * 18) / cols;
            return Wrap(
              spacing: 18,
              runSpacing: 18,
              children: [
                SizedBox(
                  width: cardW,
                  child: PosCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardHeader(Icons.storefront_outlined, 'Outlet Info',
                            'Read-only for staff'),
                        const SizedBox(height: 14),
                        _kvRow('Restaurant', c.profile.brandName),
                        _kvRow('Branch', c.settings.branchName),
                        _kvRow('Phone', c.profile.phonePrimary),
                        _kvRow('Address', c.profile.address),
                        _kvRow(
                          'GST',
                          c.settings.enableGst
                              ? '${c.settings.gstRate.toStringAsFixed(1)}%'
                              : 'Disabled',
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: cardW, child: _printersCard()),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _kvRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(label,
                  style: PosText.body(12,
                      color: PosColors.muted, weight: FontWeight.w600)),
            ),
            Expanded(
              child: Text(value,
                  style: PosText.body(12.5,
                      color: PosColors.ink, weight: FontWeight.w500)),
            ),
          ],
        ),
      );

  Widget _adminPasswordCard(PosController c) {
    final s = c.session;
    final pwChanged = s?.passwordChanged ?? false;

    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.admin_panel_settings_outlined,
            'Admin Account & Password',
            s?.email ?? PosSupabaseConfig.defaultAdminEmail,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              const PosStatusBadge(label: 'Admin • Anywhere'),
              PosStatusBadge(
                label: pwChanged ? 'Custom Password' : 'Default Password',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            pwChanged
                ? 'You can update your Admin login password anytime below.'
                : 'Default 1-time Admin password is active. Keep using it or set a new password anytime below.',
            style: PosText.body(11.5, color: PosColors.muted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _currentPwCtrl,
            obscureText: _obscureCurrentPw,
            decoration: _deco('Current Password').copyWith(
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscureCurrentPw = !_obscureCurrentPw),
                icon: Icon(
                  _obscureCurrentPw
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _newPwCtrl,
            obscureText: _obscureNewPw,
            decoration: _deco('New Password (min 6 chars)').copyWith(
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscureNewPw = !_obscureNewPw),
                icon: Icon(
                  _obscureNewPw
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _confirmPwCtrl,
            obscureText: _obscureNewPw,
            decoration: _deco('Confirm New Password'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.emerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _changingPw ? null : _handleChangeAdminPassword,
              icon: _changingPw
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.lock_reset_rounded, size: 17),
              label: const Text('Update Admin Password'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _staffAccountsCard(PosController c) {
    final staffList = c.staffMembers;
    final adminEmail = c.session?.email ?? PosSupabaseConfig.defaultAdminEmail;

    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _cardHeader(
                  Icons.people_outline_rounded,
                  'Staff Accounts & Roles',
                  'Create staff emails & passwords — restricted to Restaurant Wi-Fi / GPS',
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: PosColors.emerald,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _showAddStaffDialog,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                label: const Text('Add Staff'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (staffList.isEmpty) ...[
            _staffTile(
              name: 'Admin',
              email: adminEmail,
              jobTitle: 'Owner / Admin • Unrestricted Anywhere',
              badge: 'Admin',
              isAdmin: true,
              isActive: true,
            ),
            const SizedBox(height: 6),
            Text(
              'No staff accounts added yet. Tap "Add Staff" to create a staff email & password.',
              style: PosText.body(12, color: PosColors.muted),
            ),
          ] else
            ...staffList.map(
              (member) => _staffTile(
                name: member.fullName,
                email: member.email,
                jobTitle: member.isAdmin
                    ? '${member.jobTitle} • Unrestricted Anywhere'
                    : '${member.jobTitle}${member.lastLoginIp.isNotEmpty ? ' • Last IP ${member.lastLoginIp}' : ''}',
                badge: member.isAdmin
                    ? 'Admin'
                    : (member.isActive ? 'Active' : 'Disabled'),
                isAdmin: member.isAdmin,
                isActive: member.isActive,
                onResetPassword: member.isAdmin
                    ? null
                    : () => _showResetStaffPasswordDialog(member),
                onToggleActive:
                    member.isAdmin ? null : () => _toggleStaffActive(member),
                onDelete:
                    member.isAdmin ? null : () => _confirmDeleteStaff(member),
              ),
            ),
        ],
      ),
    );
  }

  Widget _staffTile({
    required String name,
    required String email,
    required String jobTitle,
    required String badge,
    required bool isAdmin,
    required bool isActive,
    VoidCallback? onResetPassword,
    VoidCallback? onToggleActive,
    VoidCallback? onDelete,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: PosColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PosColors.borderLight),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor:
                isAdmin ? PosColors.emerald : PosColors.surfaceWarm,
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'S',
              style: PosText.body(
                12,
                color: isAdmin ? PosColors.goldLight : PosColors.emerald,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name  •  $email',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(12.5,
                      color: PosColors.ink, weight: FontWeight.w600),
                ),
                Text(
                  jobTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(11, color: PosColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PosStatusBadge(label: badge),
          if (!isAdmin) ...[
            IconButton(
              tooltip: 'Reset staff password',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: onResetPassword,
              icon: const Icon(Icons.key_rounded, color: PosColors.emerald),
            ),
            IconButton(
              tooltip: isActive ? 'Disable staff access' : 'Re-enable staff',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: onToggleActive,
              icon: Icon(
                isActive
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                color: isActive ? PosColors.warningText : PosColors.successText,
              ),
            ),
            IconButton(
              tooltip: 'Delete staff account',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded,
                  color: PosColors.dangerText),
            ),
          ],
        ],
      ),
    );
  }

  Widget _staffSecurityCard(PosController c) {
    const modeOptions = [
      ('wifi_or_gps', 'Restaurant Wi-Fi OR GPS (Recommended)'),
      ('wifi_only', 'Restaurant Wi-Fi Only (Strict Wi-Fi)'),
      ('gps_only', 'Restaurant GPS Location Only'),
      ('wifi_and_gps', 'Restaurant Wi-Fi AND GPS (Maximum Security)'),
    ];

    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.wifi_lock_rounded,
            'Staff Login Security (Wi-Fi & GPS)',
            'Staff must be on Restaurant Wi-Fi / at the restaurant • Admin is always unrestricted',
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: modeOptions.any((m) => m.$1 == _draft.staffSecurityMode)
                ? _draft.staffSecurityMode
                : 'wifi_or_gps',
            decoration: _deco('Staff Verification Policy'),
            items: modeOptions
                .map((m) => DropdownMenuItem(value: m.$1, child: Text(m.$2)))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _draft = _draft.copyWith(staffSecurityMode: v));
              }
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PosColors.canvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.wifi_rounded,
                        size: 18, color: PosColors.emerald),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Restaurant Wi-Fi Authorization (Router Public IP)',
                        style: PosText.body(12.5,
                            color: PosColors.emerald, weight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _detectingIp ? null : _detectAndAddCurrentWifiIp,
                      icon: _detectingIp
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 15),
                      label: const Text('Use Current Restaurant Wi-Fi'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _wifiLabelCtrl,
                  decoration: _deco('Restaurant Wi-Fi Name (shown to staff)'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualIpCtrl,
                        onSubmitted: (_) => _addManualIp(),
                        decoration:
                            _deco('Add Allowed Wi-Fi Public IP (e.g., 49.205.x.x)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PosColors.emerald,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _addManualIp,
                      child: const Text('Add IP'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_draft.allowedWifiIps.isEmpty)
                  Text(
                    'No Restaurant Wi-Fi IP saved yet. Connect to your restaurant Wi-Fi and click "Use Current Restaurant Wi-Fi", then Save Changes.',
                    style: PosText.body(11.5, color: PosColors.warningText),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _draft.allowedWifiIps
                        .map(
                          (ip) => Chip(
                            label: Text(ip,
                                style: PosText.body(11.5,
                                    color: PosColors.emerald,
                                    weight: FontWeight.w600)),
                            backgroundColor: PosColors.successBg,
                            deleteIcon: const Icon(Icons.close_rounded, size: 15),
                            onDeleted: () {
                              setState(() {
                                _draft = _draft.copyWith(
                                  allowedWifiIps: _draft.allowedWifiIps
                                      .where((e) => e != ip)
                                      .toList(),
                                );
                              });
                            },
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PosColors.canvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 18, color: PosColors.emerald),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Restaurant GPS Geofence',
                        style: PosText.body(12.5,
                            color: PosColors.emerald, weight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _capturingGps ? null : _captureRestaurantGps,
                      icon: _capturingGps
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.gps_fixed_rounded, size: 15),
                      label: const Text('Use Current Restaurant GPS'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: _deco('Restaurant Latitude'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: _deco('Restaurant Longitude'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 140,
                      child: TextField(
                        controller: _radiusCtrl,
                        keyboardType: TextInputType.number,
                        decoration: _deco('Radius (m)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginLogsCard(PosController c) {
    final logs = c.loginLogs.take(6).toList();
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.history_toggle_off_rounded,
            'Recent Login Security Log',
            'Allowed & blocked staff attempts',
          ),
          const SizedBox(height: 12),
          if (logs.isEmpty)
            Text(
              'No login security logs yet. Every Admin and Staff sign-in attempt will appear here.',
              style: PosText.body(12, color: PosColors.muted),
            )
          else
            ...logs.map((log) {
              final dist = log.distanceMeters != null
                  ? ' • ${PosLocationService.formatDistance(log.distanceMeters!)}'
                  : '';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: log.allowed ? PosColors.canvas : PosColors.dangerBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: log.allowed
                        ? PosColors.borderLight
                        : PosColors.dangerText.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            log.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(12,
                                color: PosColors.ink, weight: FontWeight.w600),
                          ),
                        ),
                        PosStatusBadge(
                          label: log.allowed ? 'Allowed' : 'Blocked',
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${log.role.toUpperCase()} • IP ${log.clientIp.isEmpty ? 'n/a' : log.clientIp}$dist',
                      style: PosText.body(10.5, color: PosColors.muted),
                    ),
                    Text(
                      log.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(
                        11,
                        color:
                            log.allowed ? PosColors.body : PosColors.dangerText,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _profileCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.storefront_outlined, 'Restaurant Profile',
                'Synced with receipts & Web Storefront'),
            const SizedBox(height: 14),
            TextField(controller: _nameCtrl, decoration: _deco('Restaurant Name')),
            const SizedBox(height: 10),
            TextField(
                controller: _branchCtrl, decoration: _deco('Outlet / Branch')),
            const SizedBox(height: 10),
            TextField(controller: _phoneCtrl, decoration: _deco('Phone')),
            const SizedBox(height: 10),
            TextField(controller: _emailCtrl, decoration: _deco('Email')),
            const SizedBox(height: 10),
            TextField(
                controller: _addressCtrl, maxLines: 2, decoration: _deco('Address')),
          ],
        ),
      );

  Widget _taxCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.receipt_long_outlined, 'Tax & GST',
                'Configure taxes and service charges'),
            const SizedBox(height: 12),
            _toggleRow(
              'Enable GST',
              'Applied at checkout',
              _draft.enableGst,
              (v) => setState(() => _draft = _draft.copyWith(enableGst: v)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _gstCtrl,
              keyboardType: TextInputType.number,
              decoration: _deco('GST Rate (%)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _serviceCtrl,
              keyboardType: TextInputType.number,
              decoration: _deco('Service Charge (%) — Dine-In'),
            ),
            const SizedBox(height: 10),
            _toggleRow(
              'Prices include tax',
              'Show tax-inclusive menu prices',
              _draft.pricesIncludeTax,
              (v) =>
                  setState(() => _draft = _draft.copyWith(pricesIncludeTax: v)),
            ),
          ],
        ),
      );

  Widget _printersCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.print_outlined, 'Printers & Kitchen',
                'Receipt and KOT station status'),
            const SizedBox(height: 14),
            _printerTile('Receipt Printer', 'Thermal 80mm • Counter 01'),
            _printerTile('Kitchen Printer 1', 'Hot Kitchen • Burger, Pizza & Wok'),
            _printerTile('Kitchen Printer 2', 'Cold Bar • Shakes, Falooda & Drinks'),
          ],
        ),
      );

  Widget _printerTile(String title, String sub) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: PosColors.canvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PosColors.borderLight),
        ),
        child: Row(
          children: [
            const Icon(Icons.print_outlined, size: 18, color: PosColors.emerald),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: PosText.body(13,
                          color: PosColors.ink, weight: FontWeight.w600)),
                  Text(sub, style: PosText.body(11, color: PosColors.muted)),
                ],
              ),
            ),
            const PosStatusBadge(label: 'Online'),
          ],
        ),
      );

  Widget _paymentMethodsCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.credit_card_outlined, 'Payment Methods',
                'Accepted payment options at POS'),
            const SizedBox(height: 12),
            _toggleRow(
              'Credit / Debit Cards',
              'Visa, Mastercard, RuPay',
              _draft.acceptCards,
              (v) => setState(() => _draft = _draft.copyWith(acceptCards: v)),
            ),
            _toggleRow(
              'UPI / QR Payment',
              'GPay, PhonePe, Paytm',
              _draft.acceptUpiQr,
              (v) => setState(() => _draft = _draft.copyWith(acceptUpiQr: v)),
            ),
            _toggleRow(
              'Bank Transfer',
              'For catering & private dining',
              _draft.acceptBankTransfer,
              (v) =>
                  setState(() => _draft = _draft.copyWith(acceptBankTransfer: v)),
            ),
            _toggleRow(
              'Cash',
              'Accept cash payments',
              _draft.acceptCash,
              (v) => setState(() => _draft = _draft.copyWith(acceptCash: v)),
            ),
          ],
        ),
      );

  Widget _generalCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(
                Icons.tune_rounded, 'General', 'POS behaviour and preferences'),
            const SizedBox(height: 12),
            _toggleRow(
              'Receipt auto-print',
              'Print receipt after payment',
              _draft.autoPrintReceipt,
              (v) =>
                  setState(() => _draft = _draft.copyWith(autoPrintReceipt: v)),
            ),
            _toggleRow(
              'Sound on new Web order',
              'Chime on incoming online orders',
              _draft.soundOnNewOrder,
              (v) =>
                  setState(() => _draft = _draft.copyWith(soundOnNewOrder: v)),
            ),
            _toggleRow(
              'Compact mode',
              'Denser layout for POS tablets',
              _draft.compactMode,
              (v) => setState(() => _draft = _draft.copyWith(compactMode: v)),
            ),
            _toggleRow(
              'Dark KDS display',
              'High contrast for kitchen screens',
              _draft.darkKdsMode,
              (v) => setState(() => _draft = _draft.copyWith(darkKdsMode: v)),
            ),
          ],
        ),
      );

  Widget _cardHeader(IconData icon, String title, String sub) => Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: PosColors.surfaceWarm,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: PosColors.border),
            ),
            child: Icon(icon, size: 18, color: PosColors.goldDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: PosText.display(18, color: PosColors.emerald)),
                Text(sub, style: PosText.body(11, color: PosColors.muted)),
              ],
            ),
          ),
        ],
      );

  Widget _toggleRow(
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged,
  ) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w600)),
                  Text(sub, style: PosText.body(11, color: PosColors.muted)),
                ],
              ),
            ),
            Switch(
              value: value,
              activeTrackColor: PosColors.emerald,
              onChanged: onChanged,
            ),
          ],
        ),
      );

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: PosColors.canvas,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );
}
