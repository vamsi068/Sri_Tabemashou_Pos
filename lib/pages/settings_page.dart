import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/dish_image_picker_stub.dart'
    if (dart.library.js_interop) '../widgets/dish_image_picker_web.dart';
import '../widgets/pos_widgets.dart';

class PosSettingsPage extends StatefulWidget {
  const PosSettingsPage({
    super.key,
    required this.controller,
    this.initialSection = 'All',
  });

  final PosController controller;
  final String initialSection;

  @override
  State<PosSettingsPage> createState() => _PosSettingsPageState();
}

class _PosSettingsPageState extends State<PosSettingsPage> {
  late String _section;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _branchCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _gstCtrl;
  late final TextEditingController _serviceCtrl;
  late final TextEditingController _packagingCtrl;
  late final TextEditingController _gstRegCtrl;
  late final TextEditingController _receiptHeaderCtrl;
  late final TextEditingController _weekdayHoursCtrl;
  late final TextEditingController _weekendHoursCtrl;
  late final TextEditingController _lastOrderCtrl;

  // Admin password change
  final _currentPwCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();
  bool _obscureCurrentPw = true;
  bool _obscureNewPw = true;
  bool _changingPw = false;

  // Restaurant Wi-Fi & GPS security
  late final TextEditingController _wifiLabelCtrl;
  final _manualIpCtrl = TextEditingController();
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _radiusCtrl;
  bool _detectingIp = false;
  bool _capturingGps = false;
  bool _uploadingLogo = false;

  late PosSettingsModel _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    final p = widget.controller.profile;
    _draft = widget.controller.settings;
    _nameCtrl = TextEditingController(text: p.brandName);
    _branchCtrl = TextEditingController(text: _draft.branchName);
    _phoneCtrl = TextEditingController(text: p.phonePrimary);
    _emailCtrl = TextEditingController(text: p.email);
    _websiteCtrl = TextEditingController(text: _draft.websiteUrl);
    _addressCtrl = TextEditingController(text: p.address);
    _gstCtrl = TextEditingController(text: _draft.gstRate.toStringAsFixed(2));
    _serviceCtrl =
        TextEditingController(text: _draft.serviceChargeRate.toStringAsFixed(2));
    _packagingCtrl = TextEditingController(
      text: _draft.takeawayPackagingFee.toStringAsFixed(2),
    );
    _gstRegCtrl = TextEditingController(text: _draft.gstRegistrationNo);
    _receiptHeaderCtrl = TextEditingController(text: _draft.receiptHeader);
    _weekdayHoursCtrl = TextEditingController(text: _draft.openingHoursWeekday);
    _weekendHoursCtrl = TextEditingController(text: _draft.openingHoursWeekend);
    _lastOrderCtrl = TextEditingController(text: _draft.kitchenLastOrder);
    _wifiLabelCtrl = TextEditingController(text: _draft.restaurantWifiLabel);
    _latCtrl =
        TextEditingController(text: _draft.restaurantLat.toStringAsFixed(6));
    _lngCtrl =
        TextEditingController(text: _draft.restaurantLng.toStringAsFixed(6));
    _radiusCtrl =
        TextEditingController(text: _draft.allowedRadiusMeters.toString());
  }

  @override
  void didUpdateWidget(covariant PosSettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _section = widget.initialSection;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _branchCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _websiteCtrl.dispose();
    _addressCtrl.dispose();
    _gstCtrl.dispose();
    _serviceCtrl.dispose();
    _packagingCtrl.dispose();
    _gstRegCtrl.dispose();
    _receiptHeaderCtrl.dispose();
    _weekdayHoursCtrl.dispose();
    _weekendHoursCtrl.dispose();
    _lastOrderCtrl.dispose();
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
        websiteUrl: _websiteCtrl.text.trim(),
        gstRate: double.tryParse(_gstCtrl.text.trim()) ?? _draft.gstRate,
        serviceChargeRate: double.tryParse(_serviceCtrl.text.trim()) ??
            _draft.serviceChargeRate,
        takeawayPackagingFee: double.tryParse(_packagingCtrl.text.trim()) ??
            _draft.takeawayPackagingFee,
        gstRegistrationNo: _gstRegCtrl.text.trim(),
        receiptHeader: _receiptHeaderCtrl.text.trim(),
        openingHoursWeekday: _weekdayHoursCtrl.text.trim(),
        openingHoursWeekend: _weekendHoursCtrl.text.trim(),
        kitchenLastOrder: _lastOrderCtrl.text.trim(),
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
      if (mounted) setState(() => _draft = updated);
      _snack('All settings saved to Supabase!');
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _handleUploadLogo() async {
    setState(() => _uploadingLogo = true);
    try {
      final picked = await pickDishImageFile();
      if (picked == null) return;
      final url = await widget.controller.uploadDishImage(
        bytes: picked.bytes,
        fileName: 'logo_${picked.fileName}',
        contentType: picked.contentType,
      );
      setState(() => _draft = _draft.copyWith(logoUrl: url));
      _snack('Logo uploaded to Supabase Storage! Click Save changes to apply.');
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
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
        _snack('Detected Restaurant Wi-Fi IP: $ip — click Save changes to apply.');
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
        'Captured restaurant GPS (${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}) — click Save changes.',
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _showAddPrinterDialog() async {
    final nameCtrl = TextEditingController();
    final modelCtrl = TextEditingController(text: 'Epson TM-T88');
    final connCtrl = TextEditingController(text: 'IP 192.168.1.30');
    String station = 'Hot Kitchen';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add Printer',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: nameCtrl,
                    decoration: _deco('Printer Name (e.g., Bar Printer)')),
                const SizedBox(height: 10),
                TextField(
                    controller: modelCtrl,
                    decoration: _deco('Model (e.g., Epson TM-T88)')),
                const SizedBox(height: 10),
                TextField(
                    controller: connCtrl,
                    decoration: _deco('Connection (IP / USB / Bluetooth)')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: station,
                  decoration: _deco('Station'),
                  items: const ['Counter', 'Hot Kitchen', 'Cold Bar', 'Delivery']
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => station = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await widget.controller.savePrinter(PosPrinterModel(
                  id: 'PRN-${DateTime.now().millisecondsSinceEpoch % 10000}',
                  name: nameCtrl.text.trim(),
                  model: modelCtrl.text.trim(),
                  connectionInfo: connCtrl.text.trim(),
                  station: station,
                  isOnline: true,
                  sortOrder: widget.controller.printers.length + 1,
                ));
                if (ctx.mounted) Navigator.of(ctx).pop();
                _snack('Printer saved to Supabase!');
              },
              child: const Text('Save Printer'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    modelCtrl.dispose();
    connCtrl.dispose();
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
      const chars =
          'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789@#';
      final rng = math.Random.secure();
      return List.generate(10, (_) => chars[rng.nextInt(chars.length)]).join();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add Staff Account',
              style: PosText.display(19, color: PosColors.ink)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create a login email & password for your staff member. Staff can only log in when verified on Restaurant Wi-Fi or restaurant GPS.',
                    style: PosText.body(12, color: PosColors.muted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: fullNameCtrl,
                    decoration: _deco('Staff Full Name'),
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
                    decoration: _deco('Role'),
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
                          decoration:
                              _deco('Staff Password (min 6 chars)').copyWith(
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
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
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
                          fullName:
                              name.isEmpty ? email.split('@').first : name,
                          jobTitle: selectedJob,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _snack('Staff account created ($email)! Share credentials with staff.');
                      } catch (e) {
                        setDialogState(() {
                          submitting = false;
                          err = e.toString();
                        });
                      }
                    },
              child: const Text('Create Staff Login'),
            ),
          ],
        ),
      ),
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
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: PosColors.surface,
          title: Text('Reset Password — ${staff.fullName}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pwCtrl,
                  decoration: _deco('New Password (min 6 chars)'),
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
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
              onPressed: submitting
                  ? null
                  : () async {
                      if (pwCtrl.text.length < 6) {
                        setDialogState(() =>
                            err = 'Password must be at least 6 characters.');
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        await widget.controller.resetStaffPassword(
                          userId: staff.userId,
                          newPassword: pwCtrl.text,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _snack('Password updated for ${staff.email}.');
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
        ),
      ),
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
      _snack(staff.isActive
          ? '${staff.fullName} disabled.'
          : '${staff.fullName} re-enabled.');
    } catch (e) {
      _snack(e.toString(), error: true);
    }
  }

  Future<void> _confirmDeleteStaff(PosStaffMember staff) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        title: Text('Remove Staff?',
            style: PosText.display(18, color: PosColors.ink)),
        content: Text('Permanently delete ${staff.fullName} (${staff.email})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.dangerText),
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
    if (!c.isAdmin) return _buildStaffReadOnlyView(c);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Horizontal Icon Tab Bar matching Image 3 (Settings)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _navSections.map((item) {
                    final sel = _section == item.$1;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        onTap: () => setState(() => _section = item.$1),
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: sel ? PosColors.emerald : PosColors.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color:
                                  sel ? PosColors.emerald : PosColors.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(item.$3,
                                  size: 16,
                                  color:
                                      sel ? Colors.white : PosColors.emerald),
                              const SizedBox(width: 7),
                              Text(
                                item.$2,
                                style: PosText.body(12,
                                    color: sel ? Colors.white : PosColors.ink,
                                    weight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: PosColors.emerald,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check_rounded, size: 17),
                label: const Text('Save All Settings',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSettingsContent(c),
        ],
      ),
    );
  }

  static const _navSections = [
    ('All', 'Restaurant', Icons.storefront_outlined),
    ('Printers', 'Receipts & Printer', Icons.print_outlined),
    ('Tax', 'Tax & GST', Icons.percent_rounded),
    ('Staff', 'Staff & Roles', Icons.people_outline_rounded),
    ('Security', 'Wi-Fi & Password', Icons.wifi_lock_rounded),
    ('Payments', 'Devices & POS', Icons.devices_outlined),
  ];

  Widget _buildSettingsContent(PosController c) {
    bool show(String key) => _section == 'All' || _section == key;

    // 3-Column Bento Grid on desktop when viewing "Restaurant / All" (pin-to-pin Settings mockup!)
    if (_section == 'All') {
      return LayoutBuilder(builder: (context, box) {
        final isThreeCol = box.maxWidth >= 1060;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isThreeCol)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _restaurantProfileCard(c),
                        const SizedBox(height: 16),
                        _openingHoursCard(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 11,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _printersCard(c),
                        const SizedBox(height: 16),
                        _taxCard(),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _staffAccountsCard(c),
                        const SizedBox(height: 16),
                        _systemAndDevicesBanner(c),
                      ],
                    ),
                  ),
                ],
              )
            else ...[
              _restaurantProfileCard(c),
              const SizedBox(height: 16),
              _openingHoursCard(),
              const SizedBox(height: 16),
              _printersCard(c),
              const SizedBox(height: 16),
              _taxCard(),
              const SizedBox(height: 16),
              _staffAccountsCard(c),
              const SizedBox(height: 16),
              _systemAndDevicesBanner(c),
            ],
            const SizedBox(height: 16),
            _preferencesAndPaymentsCard(),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, secBox) {
              if (secBox.maxWidth >= 820) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 4, child: _adminPasswordCard(c)),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: _staffSecurityCard(c)),
                  ],
                );
              }
              return Column(
                children: [
                  _adminPasswordCard(c),
                  const SizedBox(height: 16),
                  _staffSecurityCard(c),
                ],
              );
            }),
            const SizedBox(height: 16),
            _loginLogsCard(c),
          ],
        );
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (show('Tax') || show('Printers'))
          LayoutBuilder(builder: (context, box) {
            final twoCol =
                box.maxWidth >= 780 && show('Tax') && show('Printers');
            if (twoCol) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _taxCard()),
                  const SizedBox(width: 16),
                  Expanded(child: _printersCard(c)),
                ],
              );
            }
            return Column(
              children: [
                if (show('Tax')) _taxCard(),
                if (show('Tax') && show('Printers')) const SizedBox(height: 16),
                if (show('Printers')) _printersCard(c),
              ],
            );
          }),
        if (show('Tax') || show('Printers')) const SizedBox(height: 16),
        if (show('Staff') || show('Payments'))
          LayoutBuilder(builder: (context, box) {
            final twoCol =
                box.maxWidth >= 780 && show('Staff') && show('Payments');
            if (twoCol) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _staffAccountsCard(c)),
                  const SizedBox(width: 16),
                  Expanded(child: _preferencesAndPaymentsCard()),
                ],
              );
            }
            return Column(
              children: [
                if (show('Staff')) _staffAccountsCard(c),
                if (show('Staff') && show('Payments'))
                  const SizedBox(height: 16),
                if (show('Payments')) ...[
                  _systemAndDevicesBanner(c),
                  const SizedBox(height: 16),
                  _preferencesAndPaymentsCard(),
                ],
              ],
            );
          }),
        if (show('Staff') || show('Payments')) const SizedBox(height: 16),
        if (show('Security')) ...[
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth >= 820) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: _adminPasswordCard(c)),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: _staffSecurityCard(c)),
                ],
              );
            }
            return Column(
              children: [
                _adminPasswordCard(c),
                const SizedBox(height: 16),
                _staffSecurityCard(c),
              ],
            );
          }),
          const SizedBox(height: 16),
          _loginLogsCard(c),
        ],
      ],
    );
  }

  Widget _restaurantProfileCard(PosController c) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.storefront_outlined,
                        size: 19, color: PosColors.emerald),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text('Restaurant Profile',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.display(16, color: PosColors.ink)),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _draft.isOpenForService
                            ? PosColors.successText
                            : PosColors.dangerText,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _draft.isOpenForService ? 'Open' : 'Closed',
                      style: PosText.body(11.5,
                          color: PosColors.ink, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 6),
                    Switch(
                      value: _draft.isOpenForService,
                      activeTrackColor: PosColors.emerald,
                      onChanged: (v) => setState(
                          () => _draft = _draft.copyWith(isOpenForService: v)),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 22, color: PosColors.borderLight),
            LayoutBuilder(builder: (context, box) {
              final narrow = box.maxWidth < 660;
              final logoSection = Column(
                children: [
                  PosBrandLogo(
                    size: 108,
                    logoUrl: _draft.logoUrl,
                    radius: 20,
                  ),
                  const SizedBox(height: 10),
                  Text(_nameCtrl.text.isEmpty ? 'Sri Tabemashou' : _nameCtrl.text,
                      style: PosText.display(15, color: PosColors.ink)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _uploadingLogo ? null : _handleUploadLogo,
                    icon: _uploadingLogo
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_outlined, size: 16),
                    label: const Text('Change logo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      side: const BorderSide(color: PosColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              );

              final fields = Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _nameCtrl,
                              onChanged: (_) => setState(() {}),
                              decoration: _deco('Restaurant name'))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: TextField(
                              controller: _phoneCtrl,
                              decoration: _deco('Phone'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _emailCtrl,
                              decoration: _deco('Email'))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: TextField(
                              controller: _websiteCtrl,
                              decoration: _deco('Website'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _addressCtrl,
                              decoration: _deco('Address'))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: TextField(
                              controller: _branchCtrl,
                              decoration: _deco('Branch / Outlet'))),
                    ],
                  ),
                ],
              );

              if (narrow) {
                return Column(
                  children: [
                    logoSection,
                    const SizedBox(height: 16),
                    fields,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 165, child: logoSection),
                  const SizedBox(width: 20),
                  Expanded(child: fields),
                ],
              );
            }),
          ],
        ),
      );

  Widget _taxCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.receipt_long_outlined, 'Tax & Fees',
                'Synced to Billing & Supabase pos_settings'),
            const SizedBox(height: 12),
            _feeRow(
              'GST / Sales Tax (%)',
              'Applied on bill subtotal',
              _gstCtrl,
              _draft.enableGst,
              (v) => setState(() => _draft = _draft.copyWith(enableGst: v)),
            ),
            _feeRow(
              'Service Charge (%)',
              'For dine-in orders',
              _serviceCtrl,
              _draft.enableServiceCharge,
              (v) => setState(
                  () => _draft = _draft.copyWith(enableServiceCharge: v)),
            ),
            _feeRow(
              'Takeaway Packaging (₹)',
              'For takeaway orders',
              _packagingCtrl,
              _draft.enablePackagingFee,
              (v) => setState(
                  () => _draft = _draft.copyWith(enablePackagingFee: v)),
            ),
            _toggleRow(
              'Prices include tax',
              'Show tax-inclusive menu prices',
              _draft.pricesIncludeTax,
              (v) =>
                  setState(() => _draft = _draft.copyWith(pricesIncludeTax: v)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _gstRegCtrl,
              decoration: _deco('GST Registration No. (optional)'),
            ),
          ],
        ),
      );

  Widget _openingHoursCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.schedule_outlined, 'Opening Hours',
                'Displayed on receipts & Web Storefront'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weekdayHoursCtrl,
                    decoration: _deco('Monday – Thursday'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _weekendHoursCtrl,
                    decoration: _deco('Friday – Sunday'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _lastOrderCtrl,
                    decoration: _deco('Kitchen Last Order'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _toggleRow(
              'Open on Public Holidays',
              'Accept Dine-In & Web orders on holidays',
              _draft.openOnHolidays,
              (v) =>
                  setState(() => _draft = _draft.copyWith(openOnHolidays: v)),
            ),
          ],
        ),
      );

  Widget _feeRow(
    String title,
    String sub,
    TextEditingController ctrl,
    bool enabled,
    ValueChanged<bool> onToggle,
  ) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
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
            SizedBox(
              width: 82,
              child: TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.right,
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w700),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: PosColors.canvas,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: PosColors.border),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: enabled,
              activeTrackColor: PosColors.emerald,
              onChanged: onToggle,
            ),
          ],
        ),
      );

  Widget _printersCard(PosController c) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _cardHeader(Icons.print_outlined, 'Printers',
                      'Live from Supabase pos_printers'),
                ),
                TextButton.icon(
                  onPressed: _showAddPrinterDialog,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add printer'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Auto-detected local device printer banner (WebUSB / WebSerial / OS Default)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: PosColors.tealSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.tealBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: PosColors.emerald,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(Icons.usb_rounded,
                        size: 17, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.activeLocalPrinter.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(12,
                              color: PosColors.sidebarDeep,
                              weight: FontWeight.w700),
                        ),
                        Text(
                          '${c.activeLocalPrinter.transport} • Auto-connected',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(10.5, color: PosColors.body),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.sidebarDeep,
                      backgroundColor: PosColors.surface,
                      side: const BorderSide(color: PosColors.tealBorder),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () async {
                      final paired = await c.pairLocalHardwarePrinter();
                      _snack(paired != null
                          ? 'Connected local printer: ${paired.name}'
                          : 'Auto-detected local printer ready: ${c.activeLocalPrinter.name}');
                    },
                    child: const Text('Detect / Pair',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            if (c.printers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No printers saved in Supabase yet. Tap "+ Add printer" or run pos_schema_and_rls.sql.',
                  style: PosText.body(12, color: PosColors.muted),
                ),
              )
            else
              for (final p in c.printers)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: PosColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PosColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: PosColors.tealSoft,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(Icons.print_outlined,
                            size: 17, color: PosColors.emerald),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name,
                                style: PosText.body(12.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w600)),
                            Text('${p.model} • ${p.connectionInfo}',
                                style:
                                    PosText.body(11, color: PosColors.muted)),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => c.savePrinter(
                          p.copyWith(isOnline: !p.isOnline),
                        ),
                        borderRadius: BorderRadius.circular(999),
                        child: PosStatusBadge(
                          label: p.isOnline ? 'Online' : 'Offline',
                          showDot: true,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete printer',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => c.deletePrinter(p.id),
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: PosColors.dangerText),
                      ),
                    ],
                  ),
                ),
            const Divider(height: 20, color: PosColors.borderLight),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Paper Size: ',
                        style: PosText.body(12,
                            color: PosColors.ink, weight: FontWeight.w600)),
                    for (final sz in const ['58mm', '80mm'])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(sz),
                          selected: _draft.receiptPaperSize == sz,
                          selectedColor: PosColors.emerald,
                          labelStyle: PosText.body(11.5,
                              color: _draft.receiptPaperSize == sz
                                  ? Colors.white
                                  : PosColors.ink,
                              weight: FontWeight.w600),
                          onSelected: (_) => setState(() => _draft =
                              _draft.copyWith(receiptPaperSize: sz)),
                        ),
                      ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Copies: ',
                        style: PosText.body(12,
                            color: PosColors.ink, weight: FontWeight.w600)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _draft.printCopies > 1
                          ? () => setState(() => _draft = _draft.copyWith(
                              printCopies: _draft.printCopies - 1))
                          : null,
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                    ),
                    Text('${_draft.printCopies}',
                        style: PosText.body(13,
                            color: PosColors.ink, weight: FontWeight.w700)),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _draft.printCopies < 5
                          ? () => setState(() => _draft = _draft.copyWith(
                              printCopies: _draft.printCopies + 1))
                          : null,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _receiptHeaderCtrl,
              decoration: _deco('Header on Receipt'),
            ),
          ],
        ),
      );

  Widget _staffAccountsCard(PosController c) {
    final staffList = c.staffMembers;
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
                  'Manage Supabase staff emails & passwords',
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: PosColors.emerald,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _showAddStaffDialog,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 15),
                label: const Text('Add Staff'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (staffList.isEmpty)
            Text(
              'No staff accounts yet. Tap "Add Staff" to create credentials.',
              style: PosText.body(12, color: PosColors.muted),
            )
          else
            for (final member in staffList)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: PosColors.canvas,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: PosColors.borderLight),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: member.isAdmin
                          ? PosColors.emerald
                          : PosColors.tealSoft,
                      child: Text(
                        member.fullName.isNotEmpty
                            ? member.fullName[0].toUpperCase()
                            : 'S',
                        style: PosText.body(11.5,
                            color: member.isAdmin
                                ? Colors.white
                                : PosColors.emerald,
                            weight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.fullName,
                              style: PosText.body(12.5,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                          Text('${member.email} • ${member.jobTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.body(11, color: PosColors.muted)),
                        ],
                      ),
                    ),
                    PosStatusBadge(
                      label: member.isAdmin
                          ? 'Admin'
                          : (member.isActive ? 'Active' : 'Disabled'),
                      showDot: true,
                    ),
                    if (!member.isAdmin) ...[
                      IconButton(
                        tooltip: 'Reset password',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _showResetStaffPasswordDialog(member),
                        icon: const Icon(Icons.key_rounded,
                            color: PosColors.emerald),
                      ),
                      IconButton(
                        tooltip: member.isActive ? 'Disable' : 'Enable',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _toggleStaffActive(member),
                        icon: Icon(
                          member.isActive
                              ? Icons.pause_circle_outline_rounded
                              : Icons.play_circle_outline_rounded,
                          color: member.isActive
                              ? PosColors.warningText
                              : PosColors.successText,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete staff',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _confirmDeleteStaff(member),
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: PosColors.dangerText),
                      ),
                    ],
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _preferencesAndPaymentsCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _cardHeader(Icons.tune_rounded, 'POS Preferences & Payments',
                'Accepted payment modes & terminal behavior'),
            const SizedBox(height: 10),
            _toggleRow(
              'Order sound',
              'Play chime on new Web/POS orders',
              _draft.soundOnNewOrder,
              (v) =>
                  setState(() => _draft = _draft.copyWith(soundOnNewOrder: v)),
            ),
            _toggleRow(
              'Auto-print receipt',
              'Print receipt after payment',
              _draft.autoPrintReceipt,
              (v) =>
                  setState(() => _draft = _draft.copyWith(autoPrintReceipt: v)),
            ),
            _toggleRow(
              'Accept Cash / Cards / UPI',
              'UPI & QR payments enabled at Billing',
              _draft.acceptUpiQr,
              (v) => setState(() => _draft = _draft.copyWith(acceptUpiQr: v)),
            ),
            _toggleRow(
              'Card Payments',
              'Visa, Mastercard, RuPay',
              _draft.acceptCards,
              (v) => setState(() => _draft = _draft.copyWith(acceptCards: v)),
            ),
            _toggleRow(
              'Compact tablet mode',
              'Denser layout for smaller counters',
              _draft.compactMode,
              (v) => setState(() => _draft = _draft.copyWith(compactMode: v)),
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              const PosStatusBadge(label: 'Admin • Anywhere'),
              PosStatusBadge(
                  label: pwChanged ? 'Custom Password' : 'Default Password'),
            ],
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
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.emerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11)),
              ),
              onPressed: _changingPw ? null : _handleChangeAdminPassword,
              icon: _changingPw
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.lock_reset_rounded, size: 17),
              label: const Text('Update Admin Password'),
            ),
          ),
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
            'Admin can always sign in anywhere • Staff verified via Supabase',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: modeOptions.any((m) => m.$1 == _draft.staffSecurityMode)
                ? _draft.staffSecurityMode
                : 'wifi_or_gps',
            isExpanded: true,
            decoration: _deco('Staff Verification Policy'),
            items: modeOptions
                .map((m) => DropdownMenuItem(
                      value: m.$1,
                      child: Text(m.$2, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _draft = _draft.copyWith(staffSecurityMode: v));
              }
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _detectingIp ? null : _detectAndAddCurrentWifiIp,
                icon: const Icon(Icons.wifi_rounded, size: 15),
                label: const Text('Use Current Restaurant Wi-Fi'),
              ),
              OutlinedButton.icon(
                onPressed: _capturingGps ? null : _captureRestaurantGps,
                icon: const Icon(Icons.gps_fixed_rounded, size: 15),
                label: const Text('Use Current Restaurant GPS'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                    controller: _wifiLabelCtrl,
                    decoration: _deco('Wi-Fi Label')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _manualIpCtrl,
                  onSubmitted: (_) => _addManualIp(),
                  decoration: _deco('Add Wi-Fi IP'),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                style:
                    FilledButton.styleFrom(backgroundColor: PosColors.emerald),
                onPressed: _addManualIp,
                child: const Text('Add'),
              ),
            ],
          ),
          if (_draft.allowedWifiIps.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _draft.allowedWifiIps
                  .map(
                    (ip) => Chip(
                      label: Text(ip,
                          style: PosText.body(11.5,
                              color: PosColors.emerald,
                              weight: FontWeight.w600)),
                      backgroundColor: PosColors.tealSoft,
                      onDeleted: () => setState(() {
                        _draft = _draft.copyWith(
                          allowedWifiIps: _draft.allowedWifiIps
                              .where((e) => e != ip)
                              .toList(),
                        );
                      }),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                    controller: _latCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _deco('Latitude')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                    controller: _lngCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _deco('Longitude')),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 110,
                child: TextField(
                    controller: _radiusCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _deco('Radius (m)')),
              ),
            ],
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
          _cardHeader(Icons.history_toggle_off_rounded,
              'Recent Login Security Log', 'Live from Supabase pos_login_logs'),
          const SizedBox(height: 10),
          if (logs.isEmpty)
            Text('No login attempts logged yet.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (final log in logs)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: log.allowed ? PosColors.canvas : PosColors.dangerBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${log.email} (${log.role.toUpperCase()}) • IP ${log.clientIp.isEmpty ? 'n/a' : log.clientIp}${log.distanceMeters != null ? ' • ${PosLocationService.formatDistance(log.distanceMeters!)}' : ''}',
                            style: PosText.body(12,
                                color: PosColors.ink, weight: FontWeight.w600),
                          ),
                          Text(log.reason,
                              style: PosText.body(11,
                                  color: log.allowed
                                      ? PosColors.muted
                                      : PosColors.dangerText)),
                        ],
                      ),
                    ),
                    PosStatusBadge(label: log.allowed ? 'Allowed' : 'Blocked'),
                  ],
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
              color: PosColors.tealSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PosColors.tealBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined,
                    color: PosColors.emerald),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Staff Access (${s?.jobTitle ?? 'Staff'}) — ${s?.verifiedBy ?? 'Restaurant Verified'}',
                        style: PosText.body(13.5,
                            color: PosColors.ink, weight: FontWeight.w700),
                      ),
                      Text(
                        'Settings, Printers, Staff accounts, and Wi-Fi / GPS security can only be changed by Admin (${PosSupabaseConfig.defaultAdminEmail}).',
                        style: PosText.body(12, color: PosColors.body),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PosCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PosBrandLogo(size: 56, logoUrl: c.settings.logoUrl),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.profile.brandName,
                            style: PosText.display(20, color: PosColors.ink)),
                        Text(c.settings.branchName,
                            style: PosText.body(12.5, color: PosColors.muted)),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 22, color: PosColors.borderLight),
                Text('Phone: ${c.profile.phonePrimary}',
                    style: PosText.body(13, color: PosColors.ink)),
                const SizedBox(height: 4),
                Text('Address: ${c.profile.address}',
                    style: PosText.body(13, color: PosColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _systemAndDevicesBanner(PosController c) {
    final onlinePrinters = c.printers.where((p) => p.isOnline).length;
    final syncLabel = c.lastSyncedAt != null
        ? 'Synced live • Auto'
        : 'Connected • Auto';
    return PosIllustratedBanner(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('System & Devices',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.display(16, color: Colors.white)),
              ),
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.goldLight,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(() => _section = 'Payments'),
                child: const Text('Manage →', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _deviceStatusRow(
            Icons.point_of_sale_outlined,
            'POS Terminals',
            '${c.staffMembers.where((s) => s.isActive).length} active accounts',
          ),
          const SizedBox(height: 10),
          _deviceStatusRow(
            Icons.soup_kitchen_outlined,
            'Kitchen Display & Printers',
            '$onlinePrinters / ${c.printers.length} online',
            showGreenDot: true,
          ),
          const SizedBox(height: 10),
          _deviceStatusRow(
            Icons.cloud_done_outlined,
            'Backup & Sync',
            syncLabel,
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.surface,
                foregroundColor: PosColors.sidebarDeep,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
              ),
              onPressed: _saving ? null : _save,
              child: const Text('Save All Settings  →',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _deviceStatusRow(
    IconData icon,
    String title,
    String sub, {
    bool showGreenDot = false,
  }) =>
      Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: PosColors.goldLight),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: PosText.body(12.5,
                        color: Colors.white, weight: FontWeight.w600)),
                Row(
                  children: [
                    if (showGreenDot) ...[
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: Color(0xFF4ADE80)),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(10.5,
                              color: Colors.white.withValues(alpha: 0.78))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );

  Widget _cardHeader(IconData icon, String title, String sub) => Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: PosColors.tealSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: PosColors.emerald),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PosText.display(16, color: PosColors.ink)),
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
