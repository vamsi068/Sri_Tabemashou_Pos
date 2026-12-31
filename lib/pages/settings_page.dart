import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../services/pos_printer_service.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/dish_image_picker_stub.dart'
    if (dart.library.js_interop) '../widgets/dish_image_picker_web.dart';
import '../widgets/pos_widgets.dart';

class PosSettingsPage extends StatefulWidget {
  const PosSettingsPage({
    super.key,
    required this.controller,
    this.initialSection = 'Restaurant',
    this.onManageStaff,
  });

  final PosController controller;
  final String initialSection;
  final VoidCallback? onManageStaff;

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
  String _roundingMode = 'To Nearest 1.00';

  late PosSettingsModel _draft;
  bool _saving = false;
  bool _resetting = false;
  bool _undoing = false;

  static const _navSections = [
    ('Restaurant', 'Restaurant', Icons.storefront_outlined),
    ('Printers', 'Receipts & Printer', Icons.print_outlined),
    ('Tax', 'Tax & GST', Icons.percent_rounded),
    ('Staff', 'Staff & Roles', Icons.people_outline_rounded),
    ('Devices', 'Devices', Icons.desktop_windows_outlined),
    ('General', 'General', Icons.settings_outlined),
  ];

  static const _timezones = [
    'Asia/Kolkata (GMT+5:30)',
    'Asia/Kuala Lumpur (GMT+8)',
    'Asia/Singapore (GMT+8)',
    'Asia/Tokyo (GMT+9)',
    'UTC',
  ];

  static const _roundingOptions = [
    'To Nearest 1.00',
    'To Nearest 0.05',
    'No Rounding',
  ];

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection == 'All'
        ? 'Restaurant'
        : widget.initialSection;
    _loadDraftFromController();
  }

  void _loadDraftFromController() {
    final p = widget.controller.profile;
    _draft = widget.controller.settings;
    _nameCtrl = TextEditingController(text: p.brandName);
    _branchCtrl = TextEditingController(text: _draft.branchName);
    _phoneCtrl = TextEditingController(text: p.phonePrimary);
    _emailCtrl = TextEditingController(text: p.email);
    _websiteCtrl = TextEditingController(text: _draft.websiteUrl);
    _addressCtrl = TextEditingController(text: p.address);
    _gstCtrl = TextEditingController(text: _draft.gstRate.toStringAsFixed(0));
    _serviceCtrl =
        TextEditingController(text: _draft.serviceChargeRate.toStringAsFixed(0));
    _packagingCtrl = TextEditingController(
      text: _draft.takeawayPackagingFee.toStringAsFixed(0),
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

  void _discardChanges() {
    final p = widget.controller.profile;
    final s = widget.controller.settings;
    setState(() {
      _draft = s;
      _nameCtrl.text = p.brandName;
      _branchCtrl.text = s.branchName;
      _phoneCtrl.text = p.phonePrimary;
      _emailCtrl.text = p.email;
      _websiteCtrl.text = s.websiteUrl;
      _addressCtrl.text = p.address;
      _gstCtrl.text = s.gstRate.toStringAsFixed(0);
      _serviceCtrl.text = s.serviceChargeRate.toStringAsFixed(0);
      _packagingCtrl.text = s.takeawayPackagingFee.toStringAsFixed(0);
      _gstRegCtrl.text = s.gstRegistrationNo;
      _receiptHeaderCtrl.text = s.receiptHeader;
      _weekdayHoursCtrl.text = s.openingHoursWeekday;
      _weekendHoursCtrl.text = s.openingHoursWeekend;
      _lastOrderCtrl.text = s.kitchenLastOrder;
      _wifiLabelCtrl.text = s.restaurantWifiLabel;
      _latCtrl.text = s.restaurantLat.toStringAsFixed(6);
      _lngCtrl.text = s.restaurantLng.toStringAsFixed(6);
      _radiusCtrl.text = s.allowedRadiusMeters.toString();
    });
    _snack('Unsaved changes discarded.');
  }

  @override
  void didUpdateWidget(covariant PosSettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _section = widget.initialSection == 'All'
          ? 'Restaurant'
          : widget.initialSection;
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
      _snack('All settings saved successfully!');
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
      _snack('Logo uploaded! Click Save Changes to apply.');
    } catch (e) {
      _snack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _runTestPrint(String printerLabel) async {
    final c = widget.controller;
    final sample = PosPrintBillData(
      brandName:
          _nameCtrl.text.trim().isEmpty ? c.profile.brandName : _nameCtrl.text.trim(),
      address: _addressCtrl.text.trim().isEmpty
          ? c.profile.address
          : _addressCtrl.text.trim(),
      phone: _phoneCtrl.text.trim().isEmpty
          ? c.profile.phonePrimary
          : _phoneCtrl.text.trim(),
      gstin: _gstRegCtrl.text.trim(),
      receiptHeader: _receiptHeaderCtrl.text.trim(),
      paperSize: _draft.receiptPaperSize,
      copies: 1,
      orderNumber: '#TEST-001',
      orderType: 'Dine-In',
      tableLabel: 'T1',
      guestCount: 2,
      customerName: 'Test Print',
      customerPhone: '',
      notes: 'Printer Test — $printerLabel',
      paymentMethod: 'Cash',
      isPaid: true,
      createdAt: DateTime.now(),
      items: const [
        PosPrintLineItem(
          name: 'Test Print Item',
          qty: 1,
          unitPrice: 100,
          lineTotal: 100,
        ),
      ],
      subtotal: 100,
      serviceCharge: 0,
      packagingFee: 0,
      taxAmount: _draft.enableGst ? _draft.gstRate : 0,
      discountAmount: 0,
      grandTotal: 100 + (_draft.enableGst ? _draft.gstRate : 0),
      cashierName: c.session?.displayName ?? 'Admin',
      gstRate: _draft.enableGst ? _draft.gstRate : 0,
      serviceChargeRate: 0,
    );
    final res = await PosPrinterService.printCustomerBillOnly(sample);
    _snack(res.message, error: !res.success);
  }

  Future<void> _showReceiptPreviewDialog() async {
    final brand = _nameCtrl.text.trim().isEmpty
        ? widget.controller.profile.brandName
        : _nameCtrl.text.trim();
    final addr = _addressCtrl.text.trim().isEmpty
        ? widget.controller.profile.address
        : _addressCtrl.text.trim();
    final phone = _phoneCtrl.text.trim().isEmpty
        ? widget.controller.profile.phonePrimary
        : _phoneCtrl.text.trim();
    final gstRate = double.tryParse(_gstCtrl.text.trim()) ?? _draft.gstRate;
    final svcRate =
        double.tryParse(_serviceCtrl.text.trim()) ?? _draft.serviceChargeRate;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.receipt_long_outlined,
                color: PosColors.emerald, size: 20),
            const SizedBox(width: 8),
            Text('Receipt Preview (${_draft.receiptPaperSize})',
                style: PosText.display(18, color: PosColors.ink)),
          ],
        ),
        content: Container(
          width: 310,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PosColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(brand.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: PosText.body(14,
                      color: PosColors.ink, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(addr,
                  textAlign: TextAlign.center,
                  style: PosText.body(10.5, color: PosColors.body)),
              Text('Ph: $phone',
                  textAlign: TextAlign.center,
                  style: PosText.body(10.5, color: PosColors.body)),
              if (_gstRegCtrl.text.trim().isNotEmpty)
                Text('GSTIN: ${_gstRegCtrl.text.trim()}',
                    textAlign: TextAlign.center,
                    style: PosText.body(10.5, color: PosColors.body)),
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Bill No: #ST-1001',
                      style: PosText.body(11, color: PosColors.ink)),
                  Text('Dine-In • T1',
                      style: PosText.body(11,
                          color: PosColors.ink, weight: FontWeight.w700)),
                ],
              ),
              const Divider(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('1x Sample Dish',
                      style: PosText.body(11.5, color: PosColors.ink)),
                  Text('₹250.00',
                      style: PosText.body(11.5, color: PosColors.ink)),
                ],
              ),
              const Divider(height: 14),
              if (_draft.enableServiceCharge)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Service (${svcRate.toStringAsFixed(0)}%)',
                        style: PosText.body(11, color: PosColors.body)),
                    Text('₹${(250 * svcRate / 100).toStringAsFixed(2)}',
                        style: PosText.body(11, color: PosColors.body)),
                  ],
                ),
              if (_draft.enableGst)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('GST (${gstRate.toStringAsFixed(0)}%)',
                        style: PosText.body(11, color: PosColors.body)),
                    Text('₹${(250 * gstRate / 100).toStringAsFixed(2)}',
                        style: PosText.body(11, color: PosColors.body)),
                  ],
                ),
              const Divider(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Grand Total',
                      style: PosText.body(13,
                          color: PosColors.ink, weight: FontWeight.w800)),
                  Text(
                    '₹${(250 + (_draft.enableServiceCharge ? 250 * svcRate / 100 : 0) + (_draft.enableGst ? 250 * gstRate / 100 : 0)).toStringAsFixed(2)}',
                    style: PosText.body(13,
                        color: PosColors.ink, weight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Thank You Please Visit Again',
                textAlign: TextAlign.center,
                style: PosText.body(11,
                    color: PosColors.body, weight: FontWeight.w600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
            onPressed: () {
              Navigator.of(ctx).pop();
              _runTestPrint('Preview Test');
            },
            icon: const Icon(Icons.print_outlined, size: 16),
            label: const Text('Test Print'),
          ),
        ],
      ),
    );
  }

  Future<void> _showManageHoursDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Manage Opening Hours',
            style: PosText.display(18, color: PosColors.ink)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _weekdayHoursCtrl,
                decoration: _deco('Monday – Thursday'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _weekendHoursCtrl,
                decoration: _deco('Friday – Sunday'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _lastOrderCtrl,
                decoration: _deco('Kitchen Last Order'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
            onPressed: () {
              setState(() {});
              Navigator.of(ctx).pop();
              _save();
            },
            child: const Text('Save Hours'),
          ),
        ],
      ),
    );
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
        _snack(
            'Detected Restaurant Wi-Fi IP: $ip — click Save Changes to apply.');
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
        'Captured restaurant GPS (${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}) — click Save Changes.',
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _showAddPrinterDialog() async {
    final nameCtrl = TextEditingController();
    final modelCtrl = TextEditingController(text: 'POS-80 Thermal');
    final connCtrl = TextEditingController(text: 'USB • 80mm');
    String station = 'Counter';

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
                    decoration: _deco('Printer Name (e.g., Counter Receipt Printer)')),
                const SizedBox(height: 10),
                TextField(
                    controller: modelCtrl,
                    decoration: _deco('Model (e.g., POS-80 / Epson TM-T88)')),
                const SizedBox(height: 10),
                TextField(
                    controller: connCtrl,
                    decoration: _deco('Connection (USB / IP / Bluetooth)')),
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
                _snack('Printer saved!');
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
      'Supervisor',
      'Kitchen',
      'Waiter',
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
          title: Text('Add New Staff',
              style: PosText.display(19, color: PosColors.ink)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Create a login email & password for your staff member. Staff login is protected by your Restaurant Wi-Fi & GPS policy.',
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
                        _snack('Staff account created ($email)!');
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

  Future<void> _showResetDataDialog() async {
    bool saveToUndo = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: PosColors.dangerBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.warning_amber_rounded,
                    color: PosColors.dangerText, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Reset All POS Data',
                    style: PosText.display(19, color: PosColors.ink)),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'This will completely reset all POS operational data (Orders, Menu Items, Tables, Inventory, Customers, Printers, and Login Logs) and restart order numbers from #ST-1001.',
                  style: PosText.body(12.5, color: PosColors.body),
                ),
                const SizedBox(height: 6),
                Text(
                  'Admin & Staff accounts and Restaurant Settings will be preserved.',
                  style: PosText.body(11.5, color: PosColors.muted),
                ),
                const SizedBox(height: 16),
                // Mandatory choice box: Select Undo to store backup, otherwise data is permanently lost!
                InkWell(
                  onTap: () => setDlg(() => saveToUndo = !saveToUndo),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: saveToUndo
                          ? PosColors.tealSoft.withValues(alpha: 0.72)
                          : PosColors.dangerBg.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: saveToUndo
                            ? PosColors.emerald
                            : PosColors.dangerText.withValues(alpha: 0.45),
                        width: 1.3,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: saveToUndo,
                            activeColor: PosColors.emerald,
                            onChanged: (v) =>
                                setDlg(() => saveToUndo = v ?? false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Save data in Undo (Allow restore later)',
                                style: PosText.body(13,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                saveToUndo
                                    ? 'Undo selected: All current POS data will be safely stored in Undo. Click "Undo Reset" anytime to bring everything back.'
                                    : 'Undo NOT selected: All POS data will be permanently lost and cannot be restored!',
                                style: PosText.body(
                                  11.5,
                                  color: saveToUndo
                                      ? PosColors.sidebarDeep
                                      : PosColors.dangerText,
                                  weight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.dangerText,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.restart_alt_rounded, size: 17),
              label: Text(saveToUndo ? 'Reset & Save Undo' : 'Reset Permanently'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _resetting = true);
    try {
      final count =
          await widget.controller.resetAllPosData(saveUndo: saveToUndo);
      _snack(
        saveToUndo
            ? 'All POS data reset ($count record(s) saved in Undo — press "Undo Reset" to restore).'
            : 'All POS data permanently reset ($count record(s) cleared, no Undo backup saved).',
      );
    } catch (e) {
      _snack('Reset failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  Future<void> _handleUndoReset() async {
    final c = widget.controller;
    if (!c.hasUndoBackup) return;
    setState(() => _undoing = true);
    try {
      final restored = await c.undoLastReset();
      _snack('Undo complete! Restored $restored record(s) back to your POS.');
    } catch (e) {
      _snack('Undo failed: $e', error: true);
    } finally {
      if (mounted) setState(() => _undoing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (!c.isAdmin) return _buildStaffReadOnlyView(c);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Bar: 6 Settings Tabs + Reset Data & Undo Reset buttons right beside them
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _navSections.map((item) {
                  final sel = _section == item.$1;
                  return InkWell(
                    onTap: () => setState(() => _section = item.$1),
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: sel
                            ? PosColors.sidebar
                            : PosColors.surface.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sel ? PosColors.sidebar : PosColors.border,
                        ),
                        boxShadow: sel
                            ? [
                                BoxShadow(
                                  color: PosColors.sidebarDeep
                                      .withValues(alpha: 0.18),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(item.$3,
                              size: 16,
                              color: sel ? Colors.white : PosColors.ink),
                          const SizedBox(width: 7),
                          Text(
                            item.$2,
                            style: PosText.body(
                              12.5,
                              color: sel ? Colors.white : PosColors.ink,
                              weight: sel ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              // Reset Data + Undo Reset Buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.dangerText,
                      backgroundColor: PosColors.dangerBg.withValues(alpha: 0.65),
                      side: BorderSide(
                          color: PosColors.dangerText.withValues(alpha: 0.35)),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11)),
                    ),
                    onPressed:
                        (_resetting || _undoing) ? null : _showResetDataDialog,
                    icon: _resetting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: PosColors.dangerText,
                            ),
                          )
                        : const Icon(Icons.restart_alt_rounded, size: 17),
                    label: Text(
                      _resetting ? 'Resetting...' : 'Reset Data',
                      style: PosText.body(12.5,
                          color: PosColors.dangerText, weight: FontWeight.w700),
                    ),
                  ),
                  Tooltip(
                    message: c.hasUndoBackup
                        ? 'Restore ${c.undoBackupRecordCount} backed-up record(s) from your last Reset'
                        : 'No Undo backup saved (select Undo during Reset to enable restore)',
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.hasUndoBackup
                            ? PosColors.emerald
                            : PosColors.neutralBg,
                        foregroundColor: c.hasUndoBackup
                            ? Colors.white
                            : PosColors.muted,
                        disabledBackgroundColor: PosColors.neutralBg,
                        disabledForegroundColor: PosColors.muted,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                      onPressed: (c.hasUndoBackup && !_undoing && !_resetting)
                          ? _handleUndoReset
                          : null,
                      icon: _undoing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.undo_rounded, size: 17),
                      label: Text(
                        _undoing
                            ? 'Restoring...'
                            : (c.hasUndoBackup
                                ? 'Undo Reset (${c.undoBackupRecordCount})'
                                : 'Undo Reset'),
                        style: PosText.body(
                          12.5,
                          color: c.hasUndoBackup
                              ? Colors.white
                              : PosColors.muted,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSettingsContent(c),
        ],
      ),
    );
  }

  Widget _buildSettingsContent(PosController c) {
    // 3-Column Bento Grid on default "Restaurant" tab matching the Settings mockup pin-to-pin
    if (_section == 'Restaurant') {
      return LayoutBuilder(builder: (context, box) {
        final isThreeCol = box.maxWidth >= 1060;
        if (isThreeCol) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _restaurantInfoCard(c),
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
                    _printersAndReceiptsCard(c),
                    const SizedBox(height: 16),
                    _taxAndGstCard(),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _staffAndRolesPreviewCard(c),
                    const SizedBox(height: 16),
                    _systemAndDevicesBanner(c),
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _restaurantInfoCard(c),
            const SizedBox(height: 16),
            _openingHoursCard(),
            const SizedBox(height: 16),
            _printersAndReceiptsCard(c),
            const SizedBox(height: 16),
            _taxAndGstCard(),
            const SizedBox(height: 16),
            _staffAndRolesPreviewCard(c),
            const SizedBox(height: 16),
            _systemAndDevicesBanner(c),
          ],
        );
      });
    }

    if (_section == 'Printers') {
      return LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: _printersAndReceiptsCard(c)),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: _preferencesAndPaymentsCard()),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _printersAndReceiptsCard(c),
            const SizedBox(height: 16),
            _preferencesAndPaymentsCard(),
          ],
        );
      });
    }

    if (_section == 'Tax') {
      return LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: _taxAndGstCard(showExtra: true)),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: _preferencesAndPaymentsCard()),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _taxAndGstCard(showExtra: true),
            const SizedBox(height: 16),
            _preferencesAndPaymentsCard(),
          ],
        );
      });
    }

    if (_section == 'Staff') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _staffAndRolesPreviewCard(c, showAll: true),
          const SizedBox(height: 16),
          _staffSecurityCard(c),
          const SizedBox(height: 16),
          _loginLogsCard(c),
        ],
      );
    }

    if (_section == 'Devices') {
      return LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: _printersAndReceiptsCard(c)),
              const SizedBox(width: 16),
              Expanded(flex: 4, child: _systemAndDevicesBanner(c)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _systemAndDevicesBanner(c),
            const SizedBox(height: 16),
            _printersAndReceiptsCard(c),
          ],
        );
      });
    }

    // General tab: Admin Account & Password, Wi-Fi/GPS Security, POS Preferences, Login Log
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth >= 860) {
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
        _preferencesAndPaymentsCard(),
        const SizedBox(height: 16),
        _loginLogsCard(c),
      ],
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 1. Restaurant Information Card (Left Top — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _restaurantInfoCard(PosController c) {
    final tz = _timezones.contains(_draft.timezone)
        ? _draft.timezone
        : _timezones.first;

    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Restaurant Information',
                  style: PosText.display(18,
                      color: PosColors.ink, weight: FontWeight.w600),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: PosColors.ink,
                  side: const BorderSide(color: PosColors.border),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  minimumSize: const Size(0, 30),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9)),
                ),
                onPressed: _uploadingLogo ? null : _handleUploadLogo,
                child: Text(_uploadingLogo ? 'Uploading...' : 'Edit',
                    style: PosText.body(11.5,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Circular Logo + Brand Name + Open Service Pill
          Row(
            children: [
              InkWell(
                onTap: _uploadingLogo ? null : _handleUploadLogo,
                borderRadius: BorderRadius.circular(999),
                child: PosBrandLogo(
                  size: 62,
                  logoUrl: _draft.logoUrl,
                  radius: 31,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _nameCtrl.text.trim().isEmpty
                          ? 'Sri Tabemashou'
                          : _nameCtrl.text.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.display(18,
                          color: PosColors.ink, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'RESTAURANT POS',
                      style: PosText.body(
                        10,
                        color: PosColors.muted,
                        weight: FontWeight.w600,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => setState(() => _draft = _draft.copyWith(
                          isOpenForService: !_draft.isOpenForService)),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _draft.isOpenForService
                              ? PosColors.successBg
                              : PosColors.dangerBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _draft.isOpenForService
                              ? 'Open • Dinner Service'
                              : 'Closed • Tap to Open',
                          style: PosText.body(
                            11,
                            color: _draft.isOpenForService
                                ? PosColors.successText
                                : PosColors.dangerText,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _inlineFormRow('Restaurant Name',
              TextField(controller: _nameCtrl, onChanged: (_) => setState(() {}), style: _fieldTextStyle(), decoration: _inlineInputDeco())),
          const SizedBox(height: 9),
          _inlineFormRow('Registration No.',
              TextField(controller: _gstRegCtrl, style: _fieldTextStyle(), decoration: _inlineInputDeco(hint: 'GSTIN / FSSAI No.'))),
          const SizedBox(height: 9),
          _inlineFormRow('Phone',
              TextField(controller: _phoneCtrl, style: _fieldTextStyle(), decoration: _inlineInputDeco())),
          const SizedBox(height: 9),
          _inlineFormRow('Email',
              TextField(controller: _emailCtrl, style: _fieldTextStyle(), decoration: _inlineInputDeco())),
          const SizedBox(height: 9),
          _inlineFormRow(
            'Address',
            TextField(
              controller: _addressCtrl,
              maxLines: 2,
              minLines: 2,
              style: _fieldTextStyle(),
              decoration: _inlineInputDeco(),
            ),
            crossAlign: CrossAxisAlignment.start,
          ),
          const SizedBox(height: 9),
          _inlineFormRow(
            'Timezone',
            DropdownButtonFormField<String>(
              initialValue: tz,
              isExpanded: true,
              style: _fieldTextStyle(),
              decoration: _inlineInputDeco(),
              icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  size: 18, color: PosColors.body),
              items: _timezones
                  .map((z) => DropdownMenuItem(
                        value: z,
                        child: Text(z, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _draft = _draft.copyWith(timezone: v));
                }
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.sidebar,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save Changes',
                      style: PosText.body(12.5,
                          color: Colors.white, weight: FontWeight.w600)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.ink,
                    side: const BorderSide(color: PosColors.border),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: _saving ? null : _discardChanges,
                  child: Text('Discard',
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 2. Opening Hours Card (Left Bottom — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _openingHoursCard() => PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Opening Hours',
                      style: PosText.display(18,
                          color: PosColors.ink, weight: FontWeight.w600)),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: PosColors.emerald,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: _showManageHoursDialog,
                  child: Text('Manage Hours →',
                      style: PosText.body(12,
                          color: PosColors.emerald, weight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _hoursRow('Monday – Thursday', _weekdayHoursCtrl.text),
            const SizedBox(height: 10),
            _hoursRow('Friday – Sunday', _weekendHoursCtrl.text),
            const SizedBox(height: 10),
            _hoursRow('Kitchen Last Order', _lastOrderCtrl.text),
            const Divider(height: 24, color: PosColors.borderLight),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text('Open on Public Holidays',
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w500)),
                ),
                Transform.scale(
                  scale: 0.85,
                  child: Switch(
                    value: _draft.openOnHolidays,
                    activeTrackColor: PosColors.emerald,
                    onChanged: (v) => setState(
                        () => _draft = _draft.copyWith(openOnHolidays: v)),
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _hoursRow(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label,
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          Text(value.isEmpty ? 'Not set' : value,
              style: PosText.body(12.5,
                  color: PosColors.ink, weight: FontWeight.w600)),
        ],
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 3. Printer & Receipts Card (Middle Top — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _printersAndReceiptsCard(PosController c) {
    final local = c.activeLocalPrinter;
    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.print_outlined, size: 19, color: PosColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Printer & Receipts',
                    style: PosText.display(18,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: PosColors.successBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: PosColors.successText,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text('Connected',
                        style: PosText.body(11,
                            color: PosColors.successText,
                            weight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Active Local Auto-Detected Counter Printer Row
          _printerRowTile(
            title: local.name,
            subtitle: '${local.transport} • ${_draft.receiptPaperSize}',
            isOnline: true,
            onTestPrint: () => _runTestPrint(local.name),
            onGearTap: () async {
              final paired = await c.pairLocalHardwarePrinter();
              _snack(paired != null
                  ? 'Connected local printer: ${paired.name}'
                  : 'Local printer ready: ${c.activeLocalPrinter.name}');
            },
            gearTooltip: 'Detect / Pair USB Printer',
          ),
          // Saved Supabase Printers
          for (final p in c.printers)
            _printerRowTile(
              title: p.name,
              subtitle: '${p.model} • ${p.connectionInfo}',
              isOnline: p.isOnline,
              onToggleOnline: () =>
                  c.savePrinter(p.copyWith(isOnline: !p.isOnline)),
              onTestPrint: () => _runTestPrint(p.name),
              onGearTap: () => _showPrinterOptionsMenu(p),
              gearTooltip: 'Printer options',
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: PosColors.emerald,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: _showAddPrinterDialog,
              icon: const Icon(Icons.add_rounded, size: 15),
              label: Text('Add Printer',
                  style: PosText.body(11.5,
                      color: PosColors.emerald, weight: FontWeight.w600)),
            ),
          ),
          const Divider(height: 20, color: PosColors.borderLight),
          // Paper Size segmented pill + Auto Print Receipt switch
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Paper Size',
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w500)),
                  const SizedBox(width: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: PosColors.canvas,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: ['58mm', '80mm'].map((sz) {
                        final sel = _draft.receiptPaperSize == sz;
                        return InkWell(
                          onTap: () => setState(() => _draft =
                              _draft.copyWith(receiptPaperSize: sz)),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: sel ? PosColors.emerald : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              sz,
                              style: PosText.body(12,
                                  color: sel ? Colors.white : PosColors.ink,
                                  weight: FontWeight.w600),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Auto Print Receipt',
                      style: PosText.body(12,
                          color: PosColors.ink, weight: FontWeight.w500)),
                  const SizedBox(width: 6),
                  Transform.scale(
                    scale: 0.85,
                    child: Switch(
                      value: _draft.autoPrintReceipt,
                      activeTrackColor: PosColors.emerald,
                      onChanged: (v) => setState(() =>
                          _draft = _draft.copyWith(autoPrintReceipt: v)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Print Copies Stepper
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Print Copies',
                  style: PosText.body(12.5,
                      color: PosColors.ink, weight: FontWeight.w500)),
              Container(
                decoration: BoxDecoration(
                  color: PosColors.surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: PosColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: _draft.printCopies > 1
                          ? () => setState(() => _draft = _draft.copyWith(
                              printCopies: _draft.printCopies - 1))
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Icon(Icons.remove_rounded,
                            size: 15,
                            color: _draft.printCopies > 1
                                ? PosColors.ink
                                : PosColors.muted),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('${_draft.printCopies}',
                          style: PosText.body(12.5,
                              color: PosColors.ink, weight: FontWeight.w700)),
                    ),
                    InkWell(
                      onTap: _draft.printCopies < 5
                          ? () => setState(() => _draft = _draft.copyWith(
                              printCopies: _draft.printCopies + 1))
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Icon(Icons.add_rounded,
                            size: 15,
                            color: _draft.printCopies < 5
                                ? PosColors.ink
                                : PosColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 22, color: PosColors.borderLight),
          // Header on Receipt + Compact Receipt Thumbnail Preview
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Header on Receipt',
                        style: PosText.body(12.5,
                            color: PosColors.ink, weight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _receiptHeaderCtrl,
                      maxLines: 2,
                      style: _fieldTextStyle(),
                      decoration: _inlineInputDeco(
                          hint: 'Thank You Please Visit Again'),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: _showReceiptPreviewDialog,
                      child: Text('Receipt Preview  →',
                          style: PosText.body(12.5,
                              color: PosColors.emerald,
                              weight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // Mini Thermal Receipt Thumbnail matching Image 2
              InkWell(
                onTap: _showReceiptPreviewDialog,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 96,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: PosColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      PosBrandLogo(
                        size: 24,
                        logoUrl: _draft.logoUrl,
                        radius: 12,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _nameCtrl.text.trim().isEmpty
                            ? 'Sri Tabemashou'
                            : _nameCtrl.text.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosText.body(7.5,
                            color: PosColors.ink, weight: FontWeight.w700),
                      ),
                      const Divider(height: 8, color: PosColors.border),
                      for (var i = 0; i < 3; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Container(
                            height: 2.5,
                            decoration: BoxDecoration(
                              color: PosColors.border,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('TOTAL ',
                                style: PosText.body(6.5,
                                    color: PosColors.muted,
                                    weight: FontWeight.w700)),
                            Text('₹296.00',
                                style: PosText.body(7,
                                    color: PosColors.ink,
                                    weight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      // Mini barcode aesthetic
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          14,
                          (i) => Container(
                            width: i.isEven ? 1.5 : 2.5,
                            height: 11,
                            margin: const EdgeInsets.symmetric(horizontal: 0.8),
                            color: PosColors.ink.withValues(alpha: 0.78),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _printerRowTile({
    required String title,
    required String subtitle,
    required bool isOnline,
    VoidCallback? onToggleOnline,
    required VoidCallback onTestPrint,
    required VoidCallback onGearTap,
    required String gearTooltip,
  }) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: PosColors.canvas.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PosColors.borderLight),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PosColors.emerald.withValues(alpha: 0.14),
              ),
              child: const Icon(Icons.print_outlined,
                  size: 18, color: PosColors.emerald),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w600)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(10.5, color: PosColors.muted)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: onToggleOnline,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isOnline ? PosColors.successBg : PosColors.neutralBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isOnline ? '✓ Online' : 'Offline',
                  style: PosText.body(10.5,
                      color: isOnline
                          ? PosColors.successText
                          : PosColors.neutralText,
                      weight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: PosColors.ink,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onTestPrint,
              child: Text('Test Print',
                  style: PosText.body(11,
                      color: PosColors.ink, weight: FontWeight.w600)),
            ),
            IconButton(
              tooltip: gearTooltip,
              iconSize: 17,
              visualDensity: VisualDensity.compact,
              onPressed: onGearTap,
              icon: const Icon(Icons.settings_outlined, color: PosColors.body),
            ),
          ],
        ),
      );

  Future<void> _showPrinterOptionsMenu(PosPrinterModel p) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(p.name, style: PosText.display(17, color: PosColors.ink)),
        content: Text('${p.model} • ${p.connectionInfo} (${p.station})',
            style: PosText.body(12.5, color: PosColors.body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await widget.controller
                  .savePrinter(p.copyWith(isOnline: !p.isOnline));
            },
            child: Text(p.isOnline ? 'Set Offline' : 'Set Online'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.dangerText),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await widget.controller.deletePrinter(p.id);
              _snack('Removed printer ${p.name}.');
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  // 4. Tax & GST Card (Middle Bottom — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _taxAndGstCard({bool showExtra = false}) => PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.percent_rounded,
                    size: 18, color: PosColors.ink),
                const SizedBox(width: 7),
                Expanded(
                  child: Text('Tax & GST',
                      style: PosText.display(18,
                          color: PosColors.ink, weight: FontWeight.w600)),
                ),
                Text('GST Enabled',
                    style: PosText.body(12,
                        color: PosColors.ink, weight: FontWeight.w500)),
                const SizedBox(width: 6),
                Transform.scale(
                  scale: 0.85,
                  child: Switch(
                    value: _draft.enableGst,
                    activeTrackColor: PosColors.emerald,
                    onChanged: (v) =>
                        setState(() => _draft = _draft.copyWith(enableGst: v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _inlineFormRow(
              'GST Registration No.',
              TextField(
                controller: _gstRegCtrl,
                style: _fieldTextStyle(),
                decoration: _inlineInputDeco(hint: 'Enter GSTIN'),
              ),
              labelWidth: 132,
            ),
            const SizedBox(height: 9),
            _inlineFormRow(
              'GST Rate',
              TextField(
                controller: _gstCtrl,
                keyboardType: TextInputType.number,
                style: _fieldTextStyle(),
                decoration: _inlineInputDeco(suffixText: '%'),
              ),
              labelWidth: 132,
            ),
            const SizedBox(height: 9),
            _inlineFormRow(
              'Service Charge',
              TextField(
                controller: _serviceCtrl,
                keyboardType: TextInputType.number,
                style: _fieldTextStyle(),
                decoration: _inlineInputDeco(suffixText: '%'),
              ),
              labelWidth: 132,
            ),
            if (showExtra) ...[
              const SizedBox(height: 9),
              _inlineFormRow(
                'Takeaway Pack (₹)',
                TextField(
                  controller: _packagingCtrl,
                  keyboardType: TextInputType.number,
                  style: _fieldTextStyle(),
                  decoration: _inlineInputDeco(suffixText: '₹'),
                ),
                labelWidth: 132,
              ),
            ],
            const SizedBox(height: 9),
            _inlineFormRow(
              'Rounding',
              DropdownButtonFormField<String>(
                initialValue: _roundingMode,
                isExpanded: true,
                style: _fieldTextStyle(),
                decoration: _inlineInputDeco(),
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 18, color: PosColors.body),
                items: _roundingOptions
                    .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(r, overflow: TextOverflow.ellipsis),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _roundingMode = v);
                },
              ),
              labelWidth: 132,
            ),
            const SizedBox(height: 12),
            // Soft Mint Info Callout matching Image 2
            InkWell(
              onTap: () => setState(() => _draft =
                  _draft.copyWith(pricesIncludeTax: !_draft.pricesIncludeTax)),
              borderRadius: BorderRadius.circular(11),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: PosColors.tealSoft.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: PosColors.tealBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline_rounded,
                          size: 16, color: PosColors.emerald),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _draft.pricesIncludeTax
                            ? 'Prices are inclusive of GST where applicable. Receipts will show tax breakdown automatically.'
                            : 'GST is added on top of menu prices where applicable. Receipts will show tax breakdown automatically.',
                        style: PosText.body(11.5,
                            color: PosColors.sidebarDeep, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 5. Staff & Roles Card (Right Top — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _staffAndRolesPreviewCard(PosController c, {bool showAll = false}) {
    final staffList =
        showAll ? c.staffMembers : c.staffMembers.take(4).toList();
    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Staff & Roles',
                    style: PosText.display(18,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.emerald,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: widget.onManageStaff ??
                    () => setState(() => _section = 'Staff'),
                child: Text('Manage Staff →',
                    style: PosText.body(12,
                        color: PosColors.emerald, weight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (staffList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No staff accounts yet. Tap "+ Add New Staff" to create credentials.',
                style: PosText.body(12, color: PosColors.muted),
              ),
            )
          else
            for (final member in staffList)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: member.isAdmin
                          ? PosColors.sidebar
                          : _roleBadgeBg(member.jobTitle),
                      child: Text(
                        member.fullName.isNotEmpty
                            ? member.fullName[0].toUpperCase()
                            : 'S',
                        style: PosText.body(
                          12,
                          color: member.isAdmin
                              ? Colors.white
                              : _roleBadgeFg(member.jobTitle),
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.body(12.5,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                          Text(
                            member.isAdmin ? 'Owner / Admin' : member.jobTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(11, color: PosColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: member.isAdmin
                            ? PosColors.tealSoft
                            : _roleBadgeBg(member.jobTitle),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        member.isAdmin ? 'Admin' : _shortRole(member.jobTitle),
                        style: PosText.body(
                          10.5,
                          color: member.isAdmin
                              ? PosColors.emerald
                              : _roleBadgeFg(member.jobTitle),
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Transform.scale(
                      scale: 0.78,
                      child: Switch(
                        value: member.isActive,
                        activeTrackColor: PosColors.emerald,
                        onChanged: member.isAdmin
                            ? null
                            : (_) => _toggleStaffActive(member),
                      ),
                    ),
                    if (!member.isAdmin)
                      PopupMenuButton<String>(
                        tooltip: 'Staff actions',
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_horiz_rounded,
                            size: 18, color: PosColors.muted),
                        onSelected: (v) {
                          if (v == 'pw') _showResetStaffPasswordDialog(member);
                          if (v == 'del') _confirmDeleteStaff(member);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'pw', child: Text('Reset Password')),
                          PopupMenuItem(
                              value: 'del',
                              child: Text('Delete Staff',
                                  style:
                                      TextStyle(color: PosColors.dangerText))),
                        ],
                      ),
                  ],
                ),
              ),
          const Divider(height: 18, color: PosColors.borderLight),
          _rolePermRow('Cashier', 'POS, Orders, Payments'),
          _rolePermRow('Supervisor', 'All modules, Refunds, Reports'),
          _rolePermRow('Kitchen', 'Kitchen Display only'),
          const SizedBox(height: 12),
          // Dashed-feel Add New Staff button matching Image 2
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: PosColors.ink,
              backgroundColor: PosColors.canvas.withValues(alpha: 0.55),
              side: const BorderSide(color: PosColors.tealBorder),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
            onPressed: _showAddStaffDialog,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text('Add New Staff',
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _rolePermRow(String role, String perms) => InkWell(
        onTap: widget.onManageStaff ?? () => setState(() => _section = 'Staff'),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 80,
                child: Text(role,
                    style: PosText.body(12,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
              Expanded(
                child: Text(perms,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(11.5, color: PosColors.body)),
              ),
              const Icon(Icons.chevron_right_rounded,
                  size: 16, color: PosColors.muted),
            ],
          ),
        ),
      );

  // ──────────────────────────────────────────────────────────────────────────
  // 6. System & Devices Dark Banner (Right Bottom — matches Image 2 pin-to-pin)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _systemAndDevicesBanner(PosController c) {
    final activeStaff = c.staffMembers.where((s) => s.isActive).length;
    final onlinePrinters = c.printers.where((p) => p.isOnline).length;
    final syncLabel = c.lastSyncedAt != null
        ? 'Last synced live • Auto'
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
                    style: PosText.display(17,
                        color: Colors.white, weight: FontWeight.w600)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.goldLight,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => setState(() => _section = 'Devices'),
                child: const Text('Manage →', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _deviceStatusRow(
            Icons.point_of_sale_outlined,
            'POS Terminals',
            '$activeStaff active • Counter 01',
          ),
          const SizedBox(height: 10),
          _deviceStatusRow(
            Icons.soup_kitchen_outlined,
            'Kitchen Display',
            'KDS-01 • Online',
            showGreenDot: true,
          ),
          const SizedBox(height: 10),
          _deviceStatusRow(
            Icons.print_outlined,
            'Cash Drawer & Printer',
            '${onlinePrinters + 1} ready • ${c.activeLocalPrinter.transport}',
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _deviceStatusRow(
                  Icons.cloud_done_outlined,
                  'Backup & Sync',
                  syncLabel,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: PosColors.surface,
                  foregroundColor: PosColors.sidebarDeep,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Save All Settings  →',
                    style: PosText.body(11.5,
                        color: PosColors.sidebarDeep,
                        weight: FontWeight.w700)),
              ),
            ],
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(12,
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

  // ──────────────────────────────────────────────────────────────────────────
  // General Tab Cards (Preferences, Admin Password, Wi-Fi/GPS Security, Logs)
  // ──────────────────────────────────────────────────────────────────────────
  Widget _preferencesAndPaymentsCard() => PosCard(
        padding: const EdgeInsets.all(18),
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
              'Print KOT + Customer receipt after payment',
              _draft.autoPrintReceipt,
              (v) =>
                  setState(() => _draft = _draft.copyWith(autoPrintReceipt: v)),
            ),
            _toggleRow(
              'Accept Cash / UPI QR',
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
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: PosColors.sidebar,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999)),
                ),
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Save Settings'),
              ),
            ),
          ],
        ),
      );

  Widget _adminPasswordCard(PosController c) {
    final s = c.session;
    final pwChanged = s?.passwordChanged ?? false;

    return PosCard(
      padding: const EdgeInsets.all(18),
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
                backgroundColor: PosColors.sidebar,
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
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(
            Icons.wifi_lock_rounded,
            'Staff Login Security (Wi-Fi & GPS)',
            'Admin can sign in anywhere • Staff verified by restaurant Wi-Fi / GPS',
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
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.sidebar,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
              ),
              onPressed: _saving ? null : _save,
              child: const Text('Save Security Policy'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginLogsCard(PosController c) {
    final logs = c.loginLogs.take(6).toList();
    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeader(Icons.history_toggle_off_rounded,
              'Recent Login Security Log', 'Live login verification history'),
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
                    PosBrandLogo(
                        size: 56, logoUrl: c.settings.logoUrl, radius: 28),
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

  // ──────────────────────────────────────────────────────────────────────────
  // Shared Helpers
  // ──────────────────────────────────────────────────────────────────────────
  Widget _inlineFormRow(
    String label,
    Widget field, {
    double labelWidth = 114,
    CrossAxisAlignment crossAlign = CrossAxisAlignment.center,
  }) =>
      Row(
        crossAxisAlignment: crossAlign,
        children: [
          SizedBox(
            width: labelWidth,
            child: Padding(
              padding: EdgeInsets.only(
                  top: crossAlign == CrossAxisAlignment.start ? 10 : 0,
                  right: 8),
              child: Text(label,
                  style: PosText.body(12,
                      color: PosColors.ink, weight: FontWeight.w500)),
            ),
          ),
          Expanded(child: field),
        ],
      );

  TextStyle _fieldTextStyle() => PosText.body(
        12.5,
        color: PosColors.ink,
        weight: FontWeight.w500,
      );

  InputDecoration _inlineInputDeco({String? hint, String? suffixText}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: PosText.body(12, color: PosColors.muted),
        suffixText: suffixText,
        suffixStyle: PosText.body(12,
            color: PosColors.body, weight: FontWeight.w600),
        isDense: true,
        filled: true,
        fillColor: PosColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: PosColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: PosColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: PosColors.emerald, width: 1.3),
        ),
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
                Text(title, style: PosText.display(17, color: PosColors.ink)),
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
            Transform.scale(
              scale: 0.85,
              child: Switch(
                value: value,
                activeTrackColor: PosColors.emerald,
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      );

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: PosText.body(12, color: PosColors.muted),
        filled: true,
        fillColor: PosColors.canvas,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );

  static String _shortRole(String raw) {
    final l = raw.toLowerCase();
    if (l.contains('cashier')) return 'Cashier';
    if (l.contains('super') || l.contains('manager')) return 'Supervisor';
    if (l.contains('kitchen') || l.contains('kds') || l.contains('chef')) {
      return 'Kitchen';
    }
    if (l.contains('waiter') || l.contains('server')) return 'Waiter';
    return raw.isEmpty ? 'Staff' : raw;
  }

  static Color _roleBadgeBg(String role) {
    final r = _shortRole(role).toLowerCase();
    if (r == 'cashier') return PosColors.successBg;
    if (r == 'supervisor') return PosColors.warningBg;
    if (r == 'kitchen') return PosColors.dangerBg;
    if (r == 'waiter') return PosColors.infoBg;
    return PosColors.tealSoft;
  }

  static Color _roleBadgeFg(String role) {
    final r = _shortRole(role).toLowerCase();
    if (r == 'cashier') return PosColors.successText;
    if (r == 'supervisor') return PosColors.warningText;
    if (r == 'kitchen') return PosColors.dangerText;
    if (r == 'waiter') return PosColors.infoText;
    return PosColors.emerald;
  }
}
