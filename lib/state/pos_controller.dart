import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../services/pos_printer_service.dart';
import '../services/pos_session_storage.dart';
import '../services/pos_supabase_service.dart';

class PosController extends ChangeNotifier {
  PosController({
    PosSupabaseService? service,
    PosLocationFetcher? locationFetcher,
    PosSessionStorage? sessionStorage,
    PosSessionStorage? undoStorage,
    this.pollInterval = const Duration(seconds: 15),
    this.enableAutoPolling = true,
    this.autoRestoreSession = true,
  })  : _service = service ?? PosSupabaseService(),
        _locationFetcher =
            locationFetcher ?? PosLocationService.getCurrentPosition,
        _sessionStorage = sessionStorage ?? PosSessionStorage.createDefault(),
        _undoStorage = undoStorage ??
            PosSessionStorage.createForKey('sri_tabemashou_pos_undo_backup_v1') {
    _hydrateLocalUndoBackupMeta();
    if (autoRestoreSession) {
      unawaited(restoreSession());
    }
  }

  final PosSupabaseService _service;
  final PosLocationFetcher _locationFetcher;
  final PosSessionStorage _sessionStorage;
  final PosSessionStorage _undoStorage;
  final Duration pollInterval;
  final bool enableAutoPolling;
  final bool autoRestoreSession;

  PosAuthSession? _session;
  bool _isRestoringSession = false;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;
  DateTime? _lastSyncedAt;
  Timer? _pollTimer;
  Timer? _tokenRefreshTimer;

  PosRestaurantProfile _profile = const PosRestaurantProfile();
  List<PosMenuItem> _menuItems = const [];
  List<PosOrder> _orders = const [];
  List<PosTableModel> _tables = const [];
  List<PosInventoryItem> _inventory = const [];
  PosSettingsModel _settings = const PosSettingsModel();
  List<String> _missingTables = const [];
  List<PosStaffMember> _staffMembers = const [];
  List<PosLoginLogEntry> _loginLogs = const [];
  List<PosPrinterModel> _printers = const [];
  List<PosCustomerModel> _customers = const [];
  List<PosStaffAttendanceRecord> _staffAttendance = const [];
  List<PosStaffPayrollRecord> _staffPayroll = const [];
  List<PosStaffLeaveRequest> _staffLeaves = const [];
  PosUndoBackupMeta? _remoteUndoMeta;
  PosUndoBackupMeta? _localUndoMeta;
  bool _defaultPasswordBannerDismissed = false;
  String? _lastLocationNote;

  final Map<String, BillingLine> _bill = <String, BillingLine>{};
  String _selectedOrderType = 'Dine-In';
  String _selectedTableLabel = '';
  double _discountAmount = 0;

  // Calendar date filter (null = all/live)
  DateTime? _selectedDate;

  // Online order loaded from Notifications into POS Cart
  String? _loadedOrderId;
  String? _loadedOrderNumber;
  String _draftCustomerName = '';
  String _draftCustomerPhone = '';
  String _draftOrderNotes = '';
  int _cartLoadRevision = 0;

  // Auto-detected local device printers
  List<PosDetectedPrinter> _detectedPrinters = const [
    PosDetectedPrinter(
      id: 'local-default',
      name: 'Local Device Printer (Auto)',
      transport: 'OS Default Thermal / System Printer',
    ),
  ];

  PosAuthSession? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get isRestoringSession => _isRestoringSession;
  bool get isAdmin => _session?.isAdmin ?? false;
  bool get showDefaultPasswordTip =>
      isAdmin && !(_session?.passwordChanged ?? true) && !_defaultPasswordBannerDismissed;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get errorMessage => _errorMessage;
  String? get lastLocationNote => _lastLocationNote;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  PosRestaurantProfile get profile => _profile;
  List<PosMenuItem> get menuItems => _menuItems;
  List<PosOrder> get orders => _orders;
  List<PosTableModel> get tables => _tables;
  List<PosInventoryItem> get inventory => _inventory;
  PosSettingsModel get settings => _settings;
  List<String> get missingTables => _missingTables;
  List<PosStaffMember> get staffMembers => _staffMembers;
  List<PosLoginLogEntry> get loginLogs => _loginLogs;
  List<PosPrinterModel> get printers => _printers;
  List<PosCustomerModel> get customers => _customers;
  List<PosStaffAttendanceRecord> get staffAttendance => _staffAttendance;
  List<PosStaffPayrollRecord> get staffPayroll => _staffPayroll;
  List<PosStaffLeaveRequest> get staffLeaves => _staffLeaves;

  bool get hasUndoBackup => _remoteUndoMeta != null || _localUndoMeta != null;
  int get undoBackupRecordCount =>
      _remoteUndoMeta?.recordCount ?? _localUndoMeta?.recordCount ?? 0;
  DateTime? get undoBackupSavedAt =>
      _remoteUndoMeta?.createdAt ?? _localUndoMeta?.createdAt;

  void _hydrateLocalUndoBackupMeta() {
    final raw = _undoStorage.read();
    if (raw == null || raw.trim().isEmpty) {
      _localUndoMeta = null;
      return;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      _localUndoMeta = PosUndoBackupMeta(
        recordCount: (map['record_count'] as num?)?.toInt() ?? 0,
        createdAt: map['created_at'] != null
            ? DateTime.tryParse(map['created_at'].toString())?.toLocal()
            : null,
      );
    } catch (_) {
      _localUndoMeta = null;
    }
  }

  // Calendar date filter getters
  DateTime? get selectedDate => _selectedDate;
  bool get hasDateFilter => _selectedDate != null;

  bool matchesSelectedDate(DateTime dt) {
    final d = _selectedDate;
    if (d == null) return true;
    final local = dt.toLocal();
    return local.year == d.year && local.month == d.month && local.day == d.day;
  }

  List<PosOrder> get ordersForSelectedDate => _selectedDate == null
      ? _orders
      : _orders.where((o) => matchesSelectedDate(o.createdAt)).toList();

  double get totalSalesForSelectedDate => ordersForSelectedDate
      .where((o) => o.status != 'cancelled')
      .fold(0.0, (sum, o) => sum + o.totalAmount);

  // Notifications dismissal tracking (so tapped/printed/cleared items disappear immediately)
  final Set<String> _dismissedNotificationOrderIds = <String>{};
  final Set<String> _dismissedInventoryAlertIds = <String>{};

  // Notifications: ONLY active Web/Online orders not yet opened/paid/cleared + active inventory alerts
  List<PosOrder> get notificationOrders => _orders
      .where((o) =>
          o.isWebOrder &&
          o.status != 'completed' &&
          o.status != 'cancelled' &&
          o.paymentStatus != 'paid' &&
          !_dismissedNotificationOrderIds.contains(o.id))
      .toList();

  List<PosInventoryItem> get inventoryAlerts => _inventory
      .where((i) =>
          (i.stockStatus == 'Low Stock' ||
              i.stockStatus == 'Critical' ||
              i.stockStatus == 'Out of Stock') &&
          !_dismissedInventoryAlertIds.contains('${i.id}:${i.quantity}'))
      .toList();

  int get totalNotificationCount =>
      notificationOrders.length + inventoryAlerts.length;

  void dismissOrderNotification(String orderId) {
    if (_dismissedNotificationOrderIds.add(orderId)) {
      notifyListeners();
    }
  }

  void clearAllNotifications() {
    for (final o in notificationOrders) {
      _dismissedNotificationOrderIds.add(o.id);
    }
    for (final i in inventoryAlerts) {
      _dismissedInventoryAlertIds.add('${i.id}:${i.quantity}');
    }
    notifyListeners();
  }

  // Loaded order / draft cart fields
  String? get loadedOrderId => _loadedOrderId;
  String? get loadedOrderNumber => _loadedOrderNumber;
  String get draftCustomerName => _draftCustomerName;
  String get draftCustomerPhone => _draftCustomerPhone;
  String get draftOrderNotes => _draftOrderNotes;
  int get cartLoadRevision => _cartLoadRevision;

  // Local device auto-detected printers
  List<PosDetectedPrinter> get detectedPrinters => _detectedPrinters;
  PosDetectedPrinter get activeLocalPrinter => _detectedPrinters.isNotEmpty
      ? _detectedPrinters.first
      : const PosDetectedPrinter(
          id: 'local-default',
          name: 'Local Device Printer (Auto)',
          transport: 'OS Default Thermal / System Printer',
        );

  List<PosOrder> get webOrders => _orders.where((o) => o.isWebOrder).toList();
  int get newOrderCount => _orders.where((o) => o.status == 'pending').length;

  double get totalSales => _orders
      .where((o) => o.status != 'cancelled')
      .fold(0.0, (sum, o) => sum + o.totalAmount);

  double get avgOrderValue {
    final valid = _orders.where((o) => o.status != 'cancelled').toList();
    if (valid.isEmpty) return 0;
    return totalSales / valid.length;
  }

  List<BillingLine> get billLines => _bill.values.toList();
  String get selectedOrderType => _selectedOrderType;
  String get selectedTableLabel => _selectedTableLabel;
  double get discountAmount => _discountAmount;

  double get billSubtotal => _bill.values.fold(0.0, (s, l) => s + l.lineTotal);
  double get billServiceCharge =>
      (_selectedOrderType == 'Dine-In' && _settings.enableServiceCharge)
          ? (billSubtotal * (_settings.serviceChargeRate / 100.0))
          : 0.0;
  double get billPackagingFee =>
      (_selectedOrderType == 'Takeaway' && _settings.enablePackagingFee && _bill.isNotEmpty)
          ? _settings.takeawayPackagingFee
          : 0.0;
  double get billTax => _settings.enableGst && !_settings.pricesIncludeTax
      ? ((billSubtotal - _discountAmount).clamp(0.0, double.infinity) * (_settings.gstRate / 100.0))
      : 0.0;
  double get billGrandTotal =>
      (billSubtotal - _discountAmount + billServiceCharge + billPackagingFee + billTax)
          .clamp(0.0, double.infinity);

  Future<void> signIn({
    required String email,
    required String password,
    PosGeoPosition? location,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _lastLocationNote = null;
    notifyListeners();
    try {
      final normalized = email.trim().toLowerCase();
      PosGeoPosition? resolvedLocation = location;

      // Admin has zero Wi-Fi/GPS restrictions; Staff automatically fetches GPS
      // (if available) alongside server-side Restaurant Wi-Fi IP check.
      if (normalized != PosSupabaseConfig.defaultAdminEmail &&
          resolvedLocation == null) {
        final locResult = await _locationFetcher();
        resolvedLocation = locResult.position;
        if (!locResult.hasPosition && locResult.errorMessage != null) {
          _lastLocationNote = locResult.errorMessage;
        }
      }

      _session = await _service.signIn(
        email: normalized,
        password: password,
        location: resolvedLocation,
      );
      _persistSession(_session!);
      _defaultPasswordBannerDismissed = false;
      await loadAll();
      _startPolling();
      _startTokenRefreshLoop();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Restores a previously signed-in device session (across page reloads and closed tabs)
  /// and silently refreshes its JWT so the operator stays logged in until pressing Logout.
  Future<void> restoreSession() async {
    final raw = _sessionStorage.read();
    if (raw == null || raw.trim().isEmpty) return;

    PosAuthSession stored;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      stored = PosAuthSession.fromJson(map);
      if (stored.accessToken.isEmpty && stored.refreshToken.isEmpty) {
        _sessionStorage.clear();
        return;
      }
    } catch (_) {
      _sessionStorage.clear();
      return;
    }

    _isRestoringSession = true;
    // Immediately mark authenticated so the user never sees a login flash on reload
    _session = stored;
    _service.setAccessToken(stored.accessToken);
    notifyListeners();

    try {
      final refreshed = await _service.refreshSession(stored);
      _session = refreshed;
      _persistSession(refreshed);
      await loadAll();
      _startPolling();
      _startTokenRefreshLoop();
    } on PosApiException catch (e) {
      if (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 403) {
        // Token revoked or account disabled — clear stored session
        _sessionStorage.clear();
        _service.setAccessToken(null);
        _session = null;
      } else {
        // Transient server error — stay logged in and keep stored session
        _startPolling();
        _startTokenRefreshLoop();
      }
    } catch (_) {
      // Offline / network hiccup — keep the user logged in on this device
      _startPolling();
      _startTokenRefreshLoop();
    } finally {
      _isRestoringSession = false;
      notifyListeners();
    }
  }

  void _persistSession(PosAuthSession session) {
    try {
      _sessionStorage.write(jsonEncode(session.toJson()));
    } catch (_) {}
  }

  void _startTokenRefreshLoop() {
    _tokenRefreshTimer?.cancel();
    if (!enableAutoPolling) return;
    // Supabase access tokens expire every 60 min; refresh every 45 min silently
    _tokenRefreshTimer = Timer.periodic(const Duration(minutes: 45), (_) async {
      final current = _session;
      if (current == null || current.refreshToken.isEmpty) return;
      try {
        final refreshed = await _service.refreshSession(current);
        _session = refreshed;
        _persistSession(refreshed);
      } catch (_) {}
    });
  }

  void dismissDefaultPasswordTip() {
    _defaultPasswordBannerDismissed = true;
    notifyListeners();
  }

  Future<PosLocationResult> captureCurrentGps() => _locationFetcher();

  Future<String> detectCurrentWifiIp() => _service.detectCurrentWifiIp();

  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final s = _session;
    if (s == null) throw const PosApiException('Not signed in.');
    final updatedToken = await _service.changeOwnPassword(
      email: s.email,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    _session = s.copyWith(
      accessToken: updatedToken.isNotEmpty ? updatedToken : s.accessToken,
      passwordChanged: true,
    );
    _persistSession(_session!);
    notifyListeners();
    await loadAll();
  }

  Future<void> createStaffMember({
    required String email,
    required String password,
    required String fullName,
    required String jobTitle,
  }) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can add staff accounts.');
    }
    await _service.createStaffMember(
      email: email,
      password: password,
      fullName: fullName,
      jobTitle: jobTitle,
    );
    await loadAll();
  }

  Future<void> resetStaffPassword({
    required String userId,
    required String newPassword,
  }) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can reset staff passwords.');
    }
    await _service.resetStaffPassword(userId: userId, newPassword: newPassword);
    await loadAll();
  }

  Future<void> updateStaffMember({
    required String userId,
    required String fullName,
    required String jobTitle,
    required bool isActive,
  }) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can update staff accounts.');
    }
    await _service.updateStaffMember(
      userId: userId,
      fullName: fullName,
      jobTitle: jobTitle,
      isActive: isActive,
    );
    await loadAll();
  }

  Future<void> deleteStaffMember({required String userId}) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can delete staff accounts.');
    }
    await _service.deleteStaffMember(userId: userId);
    await loadAll();
  }

  Future<void> attachSessionForTest(PosAuthSession session) async {
    _session = session;
    _service.setAccessToken(session.accessToken);
    await loadAll();
  }

  void signOut() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = null;
    _sessionStorage.clear();
    _service.signOut();
    _session = null;
    _bill.clear();
    notifyListeners();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    if (!enableAutoPolling) return;
    _pollTimer = Timer.periodic(pollInterval, (_) => refreshOrdersSilently());
  }

  Future<void> loadAll() async {
    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final snap = await _service.fetchAll();
      _profile = snap.profile;
      _menuItems = snap.menuItems;
      _orders = snap.orders;
      _tables = snap.tables;
      if (_tables.isEmpty) {
        _selectedTableLabel = '';
      } else if (!_tables.any((t) => t.label == _selectedTableLabel)) {
        _selectedTableLabel = _tables.first.label;
      }
      _inventory = snap.inventory;
      _settings = snap.settings;
      _missingTables = snap.missingTables;
      _staffMembers = snap.staffMembers;
      _loginLogs = snap.loginLogs;
      _printers = snap.printers;
      _customers = snap.customers;
      _staffAttendance = snap.staffAttendance;
      _staffPayroll = snap.staffPayroll;
      _staffLeaves = snap.staffLeaves;
      _remoteUndoMeta = snap.undoBackupMeta;
      _hydrateLocalUndoBackupMeta();
      _lastSyncedAt = DateTime.now();
      unawaited(detectLocalPrinters());
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> refreshOrdersSilently() async {
    if (!isAuthenticated || _isSyncing) return;
    try {
      _orders = await _service.fetchOrdersOnly();
      _lastSyncedAt = DateTime.now();
      notifyListeners();
    } catch (_) {}
  }

  void setOrderType(String type) {
    _selectedOrderType = type;
    notifyListeners();
  }

  void setTableLabel(String table) {
    _selectedTableLabel = table;
    notifyListeners();
  }

  void setDiscount(double discount) {
    _discountAmount = discount.clamp(0.0, billSubtotal);
    notifyListeners();
  }

  void addToBill(PosMenuItem item) {
    final existing = _bill[item.id];
    _bill[item.id] = existing != null
        ? existing.copyWith(qty: (existing.qty + 1).clamp(1, 25))
        : BillingLine(item: item, qty: 1);
    notifyListeners();
  }

  void updateBillQty(String itemId, int delta) {
    final existing = _bill[itemId];
    if (existing == null) return;
    final next = existing.qty + delta;
    if (next <= 0) {
      _bill.remove(itemId);
    } else {
      _bill[itemId] = existing.copyWith(qty: next.clamp(1, 25));
    }
    notifyListeners();
  }

  void setSelectedDate(DateTime? date) {
    _selectedDate = date == null ? null : DateTime(date.year, date.month, date.day);
    notifyListeners();
  }

  void clearSelectedDate() {
    if (_selectedDate == null) return;
    _selectedDate = null;
    notifyListeners();
  }

  Future<void> detectLocalPrinters() async {
    try {
      final list = await PosPrinterService.detectLocalPrinters();
      if (list.isNotEmpty) {
        _detectedPrinters = list;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<PosDetectedPrinter?> pairLocalHardwarePrinter() async {
    final paired = await PosPrinterService.pairHardwarePrinter();
    await detectLocalPrinters();
    return paired;
  }

  /// Loads an online/live order (e.g. tapped from Bell Notifications) directly into the POS Cart
  /// and immediately removes it from Notifications so it won't clutter the bell.
  void loadOrderIntoCart(PosOrder order) {
    _dismissedNotificationOrderIds.add(order.id);
    _bill.clear();
    _discountAmount = order.discountAmount;
    _loadedOrderId = order.id;
    _loadedOrderNumber = order.orderNumber;
    _draftCustomerName = order.customerName;
    _draftCustomerPhone = order.customerPhone;
    _draftOrderNotes = order.notes;

    final lowerType = order.orderType.toLowerCase();
    if (lowerType.contains('takeaway') || lowerType.contains('pickup')) {
      _selectedOrderType = 'Takeaway';
    } else if (lowerType.contains('delivery') || lowerType.contains('online')) {
      _selectedOrderType = 'Delivery';
    } else {
      _selectedOrderType = 'Dine-In';
    }
    if (order.tableLabel.isNotEmpty) {
      _selectedTableLabel = order.tableLabel;
    }

    for (var i = 0; i < order.items.length; i++) {
      final line = order.items[i];
      final matched = _menuItems
          .where((m) =>
              (line.id.isNotEmpty && m.id == line.id) ||
              m.name.toLowerCase() == line.name.toLowerCase())
          .firstOrNull;
      final menuItem = matched ??
          PosMenuItem(
            id: line.id.isNotEmpty ? line.id : 'ORD-ITEM-$i',
            name: line.name,
            category: 'Online Order',
            price: line.unitPrice,
            description: '',
            imageUrl: '',
            isVeg: false,
            isAvailable: true,
            isBestseller: false,
            badge: 'ONLINE',
            serves: '',
            spiceLevel: 0,
            sortOrder: 999,
          );
      final existing = _bill[menuItem.id];
      _bill[menuItem.id] = existing != null
          ? existing.copyWith(qty: (existing.qty + line.qty).clamp(1, 50))
          : BillingLine(item: menuItem, qty: line.qty.clamp(1, 50));
    }

    _cartLoadRevision++;
    notifyListeners();
  }

  void clearBill() {
    _bill.clear();
    _discountAmount = 0;
    _loadedOrderId = null;
    _loadedOrderNumber = null;
    _draftCustomerName = '';
    _draftCustomerPhone = '';
    _draftOrderNotes = '';
    _cartLoadRevision++;
    notifyListeners();
  }

  PosPrintBillData buildCurrentBillPrintData({
    required String customerName,
    required String customerPhone,
    required String paymentMethod,
    required int guestCount,
    String notes = '',
    bool isPaid = true,
    String? overrideOrderNumber,
  }) {
    final now = DateTime.now();
    final orderNum = overrideOrderNumber ??
        _loadedOrderNumber ??
        '#ST-${(now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0')}';
    return PosPrintBillData(
      brandName: _profile.brandName,
      address: _profile.address,
      phone: _profile.phonePrimary,
      gstin: _settings.gstRegistrationNo,
      receiptHeader: _settings.receiptHeader,
      paperSize: _settings.receiptPaperSize,
      copies: _settings.printCopies,
      orderNumber: orderNum,
      orderType: _selectedOrderType,
      tableLabel: _selectedOrderType == 'Dine-In' ? _selectedTableLabel : '',
      guestCount: guestCount,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      notes: notes.trim(),
      paymentMethod: paymentMethod,
      isPaid: isPaid,
      createdAt: now,
      items: _bill.values
          .map((l) => PosPrintLineItem(
                name: l.item.name,
                qty: l.qty,
                unitPrice: l.item.price,
                lineTotal: l.lineTotal,
              ))
          .toList(),
      subtotal: billSubtotal,
      serviceCharge: billServiceCharge,
      packagingFee: billPackagingFee,
      taxAmount: billTax,
      discountAmount: _discountAmount,
      grandTotal: billGrandTotal,
      cashierName: _session?.displayName ?? 'Admin',
      gstRate: _settings.gstRate,
      serviceChargeRate: _settings.serviceChargeRate,
    );
  }

  Future<String> uploadDishImage({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) {
    return _service.uploadDishImage(
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
  }

  Future<PosPrintBillData> placePosOrder({
    required String customerName,
    required String customerPhone,
    required String paymentMethod,
    int guestCount = 2,
    String notes = '',
    bool markPaid = true,
  }) async {
    if (_bill.isEmpty) {
      throw const PosApiException('Add at least one dish to the bill first.');
    }

    final printData = buildCurrentBillPrintData(
      customerName: customerName,
      customerPhone: customerPhone,
      paymentMethod: paymentMethod,
      guestCount: guestCount,
      notes: notes,
      isPaid: markPaid,
    );

    final items = _bill.values
        .map((l) => PosOrderItem(
              id: l.item.id,
              name: l.item.name,
              qty: l.qty,
              unitPrice: l.item.price,
            ))
        .toList();

    final total = billGrandTotal;
    final table = _selectedOrderType == 'Dine-In' ? _selectedTableLabel : '';

    if (_loadedOrderId != null) {
      // Loaded online order from Bell Notifications: mark paid & move to kitchen!
      _dismissedNotificationOrderIds.add(_loadedOrderId!);
      await _service.updateOrderStatus(
        _loadedOrderId!,
        status: markPaid ? 'preparing' : 'pending',
        paymentMethod: paymentMethod,
        paymentStatus: markPaid ? 'paid' : 'unpaid',
      );
    } else {
      await _service.createPosOrder(
        customerName: customerName,
        customerPhone: customerPhone,
        items: items,
        subtotalAmount: billSubtotal,
        serviceCharge: billServiceCharge,
        taxAmount: billTax,
        discountAmount: _discountAmount,
        totalAmount: total,
        orderType: _selectedOrderType,
        tableLabel: table,
        paymentMethod: paymentMethod,
        paymentStatus: markPaid ? 'paid' : 'unpaid',
        status: 'pending',
        notes: notes,
      );
    }

    if (table.isNotEmpty) {
      final matching = _tables.where((t) => t.label == table).firstOrNull;
      if (matching != null) {
        try {
          await _service.updateTableStatus(
            tableId: matching.id,
            status: markPaid ? 'Billed' : 'Occupied',
            guestCount: guestCount > 0 ? guestCount : 2,
            activeOrderRef: customerName.isEmpty ? 'POS Order' : customerName,
            activeAmount: total,
          );
        } catch (_) {}
      }
    }

    clearBill();
    await loadAll();
    return printData;
  }

  Future<void> saveMenuItem(PosMenuItem item) async {
    await _service.upsertMenuItem(item);
    await loadAll();
  }

  Future<void> toggleMenuAvailability(PosMenuItem item) async {
    await _service.toggleMenuAvailability(item.id, !item.isAvailable);
    await loadAll();
  }

  Future<void> deleteMenuItem(String id) async {
    await _service.deleteMenuItem(id);
    await loadAll();
  }

  Future<void> advanceOrderStatus(
    PosOrder order,
    String nextStatus, {
    String? paymentMethod,
    String? paymentStatus,
  }) async {
    await _service.updateOrderStatus(
      order.id,
      status: nextStatus,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
    );
    await loadAll();
  }

  Future<void> updateTable({
    required PosTableModel table,
    required String status,
    required int guestCount,
    String activeOrderRef = '',
    double activeAmount = 0,
    String? assignedServer,
    String? reservationName,
    String? reservationTime,
    String? reservationNotes,
  }) async {
    await _service.updateTableStatus(
      tableId: table.id,
      status: status,
      guestCount: guestCount,
      activeOrderRef: activeOrderRef,
      activeAmount: activeAmount,
      assignedServer: assignedServer,
      reservationName: reservationName,
      reservationTime: reservationTime,
      reservationNotes: reservationNotes,
    );
    await loadAll();
  }

  Future<void> saveTable(PosTableModel table) async {
    await _service.upsertTable(table);
    await loadAll();
  }

  Future<void> savePrinter(PosPrinterModel printer) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can manage printers.');
    }
    await _service.upsertPrinter(printer);
    await loadAll();
  }

  Future<void> deletePrinter(String id) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can delete printers.');
    }
    await _service.deletePrinter(id);
    await loadAll();
  }

  Future<void> saveInventoryItem(PosInventoryItem item) async {
    await _service.upsertInventoryItem(item);
    await loadAll();
  }

  Future<void> saveCustomer(PosCustomerModel customer) async {
    await _service.upsertCustomer(customer);
    await loadAll();
  }

  Future<void> saveSettings({
    required PosSettingsModel settings,
    required String brandName,
    required String phonePrimary,
    required String email,
    required String address,
  }) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can modify restaurant settings.');
    }
    await _service.saveSettings(
      settings: settings,
      brandName: brandName,
      phonePrimary: phonePrimary,
      email: email,
      address: address,
    );
    await loadAll();
  }

  /// Admin-only full POS data reset.
  /// - When `saveUndo == true`: snapshots ALL current POS data before wiping so
  ///   clicking `Undo Reset` restores every record cleanly.
  /// - When `saveUndo == false`: deletes any prior undo backup and permanently
  ///   wipes all operational POS data.
  Future<int> resetAllPosData({required bool saveUndo}) async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can reset POS data.');
    }

    final totalCount = _menuItems.length +
        _orders.length +
        _tables.length +
        _inventory.length +
        _customers.length +
        _printers.length;

    if (saveUndo) {
      final snapshotPayload = <String, dynamic>{
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'record_count': totalCount,
        'menu_items': _menuItems.map((m) => m.toPayload()).toList(),
        'pos_tables': _tables.map((t) => t.toPayload()).toList(),
        'pos_inventory': _inventory.map((i) => i.toPayload()).toList(),
        'pos_customers': _customers.map((c) => c.toPayload()).toList(),
        'pos_printers': _printers.map((p) => p.toPayload()).toList(),
        'food_orders': _orders
            .map((o) => {
                  'id': o.id,
                  'order_number': o.orderNumber,
                  'customer_name': o.customerName,
                  'customer_phone': o.customerPhone,
                  'items': o.items.map((it) => it.toJson()).toList(),
                  'subtotal_amount': o.subtotalAmount,
                  'service_charge': o.serviceCharge,
                  'tax_amount': o.taxAmount,
                  'discount_amount': o.discountAmount,
                  'total_amount': o.totalAmount,
                  'notes': o.notes,
                  'status': o.status,
                  'order_type': o.orderType,
                  'table_label': o.tableLabel,
                  'source': o.source,
                  'payment_method': o.paymentMethod,
                  'payment_status': o.paymentStatus,
                  'created_at': o.createdAt.toUtc().toIso8601String(),
                })
            .toList(),
      };
      _undoStorage.write(jsonEncode(snapshotPayload));
      _localUndoMeta = PosUndoBackupMeta(
        recordCount: totalCount,
        createdAt: DateTime.now(),
      );
    } else {
      _undoStorage.clear();
      _localUndoMeta = null;
      _remoteUndoMeta = null;
    }

    await _service.resetAllPosData(saveUndo: saveUndo);
    clearBill();
    _dismissedNotificationOrderIds.clear();
    _dismissedInventoryAlertIds.clear();
    await loadAll();
    return totalCount;
  }

  /// Restores all backed-up POS data from the last Undo-enabled Reset.
  Future<int> undoLastReset() async {
    if (!isAdmin) {
      throw const PosApiException('Only Admin can undo a POS data reset.');
    }
    if (!hasUndoBackup) {
      throw const PosApiException(
        'No Undo backup stored. Undo is only available if selected before Reset.',
      );
    }

    final expectedCount = undoBackupRecordCount;
    final restoredByRpc = await _service.undoLastResetRpc();
    if (!restoredByRpc) {
      final raw = _undoStorage.read();
      if (raw == null || raw.trim().isEmpty) {
        throw const PosApiException('Undo backup snapshot could not be read.');
      }
      final map = jsonDecode(raw) as Map<String, dynamic>;
      await _service.restoreSnapshotViaRest(map);
    }

    _undoStorage.clear();
    _localUndoMeta = null;
    _remoteUndoMeta = null;
    await loadAll();
    return expectedCount;
  }

  Future<void> saveStaffAttendance(PosStaffAttendanceRecord rec) async {
    // Optimistically update local list so UI responds immediately even before SQL upgrade
    _staffAttendance = [
      rec,
      ..._staffAttendance.where((r) => r.id != rec.id),
    ];
    notifyListeners();
    try {
      await _service.upsertStaffAttendance(rec);
    } catch (_) {}
  }

  Future<void> saveStaffPayroll(PosStaffPayrollRecord rec) async {
    _staffPayroll = [
      rec,
      ..._staffPayroll.where((r) => r.id != rec.id),
    ];
    notifyListeners();
    try {
      await _service.upsertStaffPayroll(rec);
    } catch (_) {}
  }

  Future<void> saveStaffLeave(PosStaffLeaveRequest rec) async {
    _staffLeaves = [
      rec,
      ..._staffLeaves.where((r) => r.id != rec.id),
    ];
    notifyListeners();
    try {
      await _service.upsertStaffLeave(rec);
    } catch (_) {}
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tokenRefreshTimer?.cancel();
    _service.dispose();
    super.dispose();
  }
}
