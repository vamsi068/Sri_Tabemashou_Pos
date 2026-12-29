import 'dart:async';
import 'package:flutter/foundation.dart';
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import '../services/pos_location_service.dart';
import '../services/pos_supabase_service.dart';

class PosController extends ChangeNotifier {
  PosController({
    PosSupabaseService? service,
    PosLocationFetcher? locationFetcher,
    this.pollInterval = const Duration(seconds: 15),
    this.enableAutoPolling = true,
  })  : _service = service ?? PosSupabaseService(),
        _locationFetcher = locationFetcher ?? PosLocationService.getCurrentPosition;

  final PosSupabaseService _service;
  final PosLocationFetcher _locationFetcher;
  final Duration pollInterval;
  final bool enableAutoPolling;

  PosAuthSession? _session;
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _errorMessage;
  DateTime? _lastSyncedAt;
  Timer? _pollTimer;

  PosRestaurantProfile _profile = const PosRestaurantProfile();
  List<PosMenuItem> _menuItems = const [];
  List<PosOrder> _orders = const [];
  List<PosTableModel> _tables = const [];
  List<PosInventoryItem> _inventory = const [];
  PosSettingsModel _settings = const PosSettingsModel();
  List<String> _missingTables = const [];
  List<PosStaffMember> _staffMembers = const [];
  List<PosLoginLogEntry> _loginLogs = const [];
  bool _defaultPasswordBannerDismissed = false;
  String? _lastLocationNote;

  final Map<String, BillingLine> _bill = <String, BillingLine>{};
  String _selectedOrderType = 'Dine-In';
  String _selectedTableLabel = 'T1';
  double _discountAmount = 0;

  PosAuthSession? get session => _session;
  bool get isAuthenticated => _session != null;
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
      _selectedOrderType == 'Dine-In' ? (billSubtotal * (_settings.serviceChargeRate / 100.0)) : 0.0;
  double get billTax => _settings.enableGst && !_settings.pricesIncludeTax
      ? ((billSubtotal - _discountAmount).clamp(0.0, double.infinity) * (_settings.gstRate / 100.0))
      : 0.0;
  double get billGrandTotal =>
      (billSubtotal - _discountAmount + billServiceCharge + billTax).clamp(0.0, double.infinity);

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
      _defaultPasswordBannerDismissed = false;
      await loadAll();
      _startPolling();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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
      _inventory = snap.inventory;
      _settings = snap.settings;
      _missingTables = snap.missingTables;
      _staffMembers = snap.staffMembers;
      _loginLogs = snap.loginLogs;
      _lastSyncedAt = DateTime.now();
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

  void clearBill() {
    _bill.clear();
    _discountAmount = 0;
    notifyListeners();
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

  Future<void> placePosOrder({
    required String customerName,
    required String customerPhone,
    required String paymentMethod,
    String notes = '',
    bool markPaid = true,
  }) async {
    if (_bill.isEmpty) {
      throw const PosApiException('Add at least one dish to the bill first.');
    }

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

    if (table.isNotEmpty) {
      final matching = _tables.where((t) => t.label == table).firstOrNull;
      if (matching != null) {
        try {
          await _service.updateTableStatus(
            tableId: matching.id,
            status: markPaid ? 'Billed' : 'Occupied',
            guestCount: matching.guestCount > 0 ? matching.guestCount : 2,
            activeOrderRef: customerName.isEmpty ? 'POS Order' : customerName,
            activeAmount: total,
          );
        } catch (_) {}
      }
    }

    clearBill();
    await loadAll();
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
  }) async {
    await _service.updateTableStatus(
      tableId: table.id,
      status: status,
      guestCount: guestCount,
      activeOrderRef: activeOrderRef,
      activeAmount: activeAmount,
    );
    await loadAll();
  }

  Future<void> saveInventoryItem(PosInventoryItem item) async {
    await _service.upsertInventoryItem(item);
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

  @override
  void dispose() {
    _pollTimer?.cancel();
    _service.dispose();
    super.dispose();
  }
}
