import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/supabase_config.dart';
import '../models/pos_models.dart';
import 'pos_location_service.dart';

class PosApiException implements Exception {
  const PosApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class PosSnapshot {
  const PosSnapshot({
    required this.profile,
    required this.menuItems,
    required this.orders,
    required this.tables,
    required this.inventory,
    required this.settings,
    required this.missingTables,
    this.staffMembers = const [],
    this.loginLogs = const [],
    this.printers = const [],
    this.customers = const [],
    this.staffAttendance = const [],
    this.staffPayroll = const [],
    this.staffLeaves = const [],
    this.undoBackupMeta,
  });

  final PosRestaurantProfile profile;
  final List<PosMenuItem> menuItems;
  final List<PosOrder> orders;
  final List<PosTableModel> tables;
  final List<PosInventoryItem> inventory;
  final PosSettingsModel settings;
  final List<String> missingTables;
  final List<PosStaffMember> staffMembers;
  final List<PosLoginLogEntry> loginLogs;
  final List<PosPrinterModel> printers;
  final List<PosCustomerModel> customers;
  final List<PosStaffAttendanceRecord> staffAttendance;
  final List<PosStaffPayrollRecord> staffPayroll;
  final List<PosStaffLeaveRequest> staffLeaves;
  final PosUndoBackupMeta? undoBackupMeta;
}

class PosSupabaseService {
  PosSupabaseService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration _timeout = Duration(seconds: 12);

  String? _accessToken;

  void setAccessToken(String? token) => _accessToken = token;

  Map<String, String> _headers({bool write = false, String? prefer}) {
    final map = <String, String>{
      'apikey': PosSupabaseConfig.publishableKey,
      'Accept': 'application/json',
    };
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_accessToken';
    }
    if (write) {
      map['Content-Type'] = 'application/json';
    }
    if (prefer != null) {
      map['Prefer'] = prefer;
    }
    return map;
  }

  Future<PosAuthSession> signIn({
    required String email,
    required String password,
    PosGeoPosition? location,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final uri = PosSupabaseConfig.authUri('token', {'grant_type': 'password'});
    final res = await _client
        .post(
          uri,
          headers: const {
            'apikey': PosSupabaseConfig.publishableKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'email': normalizedEmail,
            'password': password,
          }),
        )
        .timeout(_timeout);

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = decoded is Map
          ? (decoded['error_description'] ??
                  decoded['msg'] ??
                  decoded['message'] ??
                  'Invalid email or password.')
              .toString()
          : 'Sign-in failed (HTTP ${res.statusCode}).';
      throw PosApiException(msg, statusCode: res.statusCode);
    }

    final map = decoded as Map<String, dynamic>;
    final token = (map['access_token'] ?? '').toString();
    final refresh = (map['refresh_token'] ?? '').toString();
    final user = map['user'] as Map<String, dynamic>?;
    final userId = (user?['id'] ?? '').toString();
    final userEmail = (user?['email'] ?? normalizedEmail).toString().toLowerCase();
    final meta = user?['user_metadata'] as Map<String, dynamic>?;
    final fallbackName = (meta?['full_name'] ?? meta?['name'] ?? 'Admin').toString();

    _accessToken = token;

    // Server-side role & Restaurant Wi-Fi IP / GPS verification
    final verifyRes = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_verify_login_access'),
          headers: _headers(write: true),
          body: jsonEncode({
            'p_lat': location?.latitude,
            'p_lng': location?.longitude,
            'p_accuracy': location?.accuracyMeters,
          }),
        )
        .timeout(_timeout);

    if (verifyRes.statusCode == 404) {
      // Schema not yet upgraded with pos_verify_login_access:
      // Admin can still sign in unrestricted; Staff is strictly blocked (fail-closed).
      if (userEmail == PosSupabaseConfig.defaultAdminEmail) {
        return PosAuthSession(
          accessToken: token,
          refreshToken: refresh,
          userId: userId,
          email: userEmail,
          displayName: fallbackName,
          role: 'admin',
          jobTitle: 'Owner / Admin',
          roleLabel: 'Admin • Unrestricted',
          passwordChanged: false,
          verifiedBy: 'Admin • Unrestricted Anywhere',
          needsSecuritySqlSetup: true,
        );
      }
      await _revokeRemoteSession(token);
      _accessToken = null;
      throw const PosApiException(
        'Access security is not configured yet. Please contact your administrator.',
        statusCode: 403,
      );
    }

    if (verifyRes.statusCode < 200 || verifyRes.statusCode >= 300) {
      await _revokeRemoteSession(token);
      _accessToken = null;
      _throwIfError(verifyRes, 'verify staff location / Wi-Fi access');
    }

    final verifyBody = jsonDecode(utf8.decode(verifyRes.bodyBytes));
    final verifyMap = verifyBody is Map<String, dynamic>
        ? verifyBody
        : <String, dynamic>{};

    final allowed = verifyMap['allowed'] == true;
    final role = (verifyMap['role'] ?? 'staff').toString().toLowerCase();
    final fullName = (verifyMap['full_name'] ?? fallbackName).toString();
    final jobTitle =
        (verifyMap['job_title'] ?? (role == 'admin' ? 'Owner / Admin' : 'Staff'))
            .toString();
    final reason = (verifyMap['reason'] ??
            'Access denied. Staff must sign in from the Restaurant Wi-Fi or restaurant GPS location.')
        .toString();

    if (!allowed) {
      await _revokeRemoteSession(token);
      _accessToken = null;
      throw PosApiException(reason, statusCode: 403);
    }

    final isAdmin = role == 'admin';
    final verifiedBy = (verifyMap['verified_by'] ??
            (isAdmin ? 'Admin • Unrestricted Anywhere' : 'Restaurant Verified'))
        .toString();
    final clientIp = (verifyMap['client_ip'] ?? '').toString();
    final passwordChanged = (verifyMap['password_changed'] as bool?) ?? !isAdmin;

    return PosAuthSession(
      accessToken: token,
      refreshToken: refresh,
      userId: userId,
      email: userEmail,
      displayName: fullName,
      role: role,
      jobTitle: jobTitle,
      roleLabel: isAdmin ? 'Admin • Unrestricted' : '$jobTitle • Verified',
      passwordChanged: passwordChanged,
      clientIp: clientIp,
      verifiedBy: verifiedBy,
    );
  }

  /// Silently refreshes a persisted device session using Supabase's refresh_token
  /// so the user stays logged in across page reloads, closed tabs, and days
  /// until they explicitly click Sign Out.
  Future<PosAuthSession> refreshSession(PosAuthSession stored) async {
    if (stored.refreshToken.isEmpty) {
      _accessToken = stored.accessToken;
      return stored;
    }

    final uri =
        PosSupabaseConfig.authUri('token', {'grant_type': 'refresh_token'});
    final res = await _client
        .post(
          uri,
          headers: const {
            'apikey': PosSupabaseConfig.publishableKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'refresh_token': stored.refreshToken}),
        )
        .timeout(_timeout);

    if (res.statusCode == 400 ||
        res.statusCode == 401 ||
        res.statusCode == 403) {
      throw PosApiException(
        'Session expired or revoked. Please sign in again.',
        statusCode: res.statusCode,
      );
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw PosApiException(
        'Unable to refresh session (HTTP ${res.statusCode}).',
        statusCode: res.statusCode,
      );
    }

    final map = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final newAccess = (map['access_token'] ?? stored.accessToken).toString();
    final newRefresh = (map['refresh_token'] ?? stored.refreshToken).toString();
    _accessToken = newAccess;

    return stored.copyWith(
      accessToken: newAccess,
      refreshToken: newRefresh,
    );
  }

  Future<void> _revokeRemoteSession(String token) async {
    try {
      await _client
          .post(
            PosSupabaseConfig.authUri('logout'),
            headers: {
              'apikey': PosSupabaseConfig.publishableKey,
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  void signOut() {
    final token = _accessToken;
    _accessToken = null;
    if (token != null && token.isNotEmpty) {
      unawaited(_revokeRemoteSession(token));
    }
  }

  /// Changes the currently signed-in user's password via Supabase Auth (`PUT /auth/v1/user`)
  /// after verifying their current password.
  Future<String> changeOwnPassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const PosApiException('New password must be at least 6 characters.');
    }

    // Step 1: Verify current password to prevent unauthorized password changes
    final verifyRes = await _client
        .post(
          PosSupabaseConfig.authUri('token', {'grant_type': 'password'}),
          headers: const {
            'apikey': PosSupabaseConfig.publishableKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'email': email.trim().toLowerCase(),
            'password': currentPassword,
          }),
        )
        .timeout(_timeout);

    if (verifyRes.statusCode < 200 || verifyRes.statusCode >= 300) {
      throw const PosApiException(
        'Current password is incorrect.',
        statusCode: 401,
      );
    }

    final verifyJson = jsonDecode(utf8.decode(verifyRes.bodyBytes));
    final freshToken = (verifyJson is Map ? verifyJson['access_token'] : null)
        ?.toString();
    if (freshToken != null && freshToken.isNotEmpty) {
      _accessToken = freshToken;
    }

    // Step 2: Update password in Supabase Auth
    final updateRes = await _client
        .put(
          PosSupabaseConfig.authUri('user'),
          headers: _headers(write: true),
          body: jsonEncode({
            'password': newPassword,
          }),
        )
        .timeout(_timeout);

    _throwIfError(updateRes, 'update password');

    // Step 3: Mark password_changed_at in pos_staff (best-effort)
    try {
      await _client
          .post(
            PosSupabaseConfig.rpcUri('pos_mark_password_changed'),
            headers: _headers(write: true),
            body: jsonEncode(const <String, dynamic>{}),
          )
          .timeout(_timeout);
    } catch (_) {}

    return _accessToken ?? '';
  }

  Future<String> detectCurrentWifiIp() async {
    final res = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_get_client_ip'),
          headers: _headers(write: true),
          body: jsonEncode(const <String, dynamic>{}),
        )
        .timeout(_timeout);
    _throwIfError(
      res,
      'detect Restaurant Wi-Fi IP (run supabase/pos_schema_and_rls.sql in Supabase SQL Editor)',
    );
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    return decoded?.toString().trim() ?? '';
  }

  Future<PosStaffMember> createStaffMember({
    required String email,
    required String password,
    required String fullName,
    required String jobTitle,
  }) async {
    final res = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_create_staff'),
          headers: _headers(write: true),
          body: jsonEncode({
            'p_email': email.trim().toLowerCase(),
            'p_password': password,
            'p_full_name': fullName.trim(),
            'p_job_title': jobTitle.trim(),
          }),
        )
        .timeout(_timeout);
    _throwIfError(res, 'create staff account');
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is Map<String, dynamic>) {
      return PosStaffMember.fromJson(decoded);
    }
    return PosStaffMember(
      userId: '',
      email: email.trim().toLowerCase(),
      fullName: fullName.trim(),
      role: 'staff',
      jobTitle: jobTitle.trim(),
      isActive: true,
    );
  }

  Future<void> resetStaffPassword({
    required String userId,
    required String newPassword,
  }) async {
    final res = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_reset_staff_password'),
          headers: _headers(write: true),
          body: jsonEncode({
            'p_user_id': userId,
            'p_new_password': newPassword,
          }),
        )
        .timeout(_timeout);
    _throwIfError(res, 'reset staff password');
  }

  Future<void> updateStaffMember({
    required String userId,
    required String fullName,
    required String jobTitle,
    required bool isActive,
  }) async {
    final res = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_update_staff'),
          headers: _headers(write: true),
          body: jsonEncode({
            'p_user_id': userId,
            'p_full_name': fullName.trim(),
            'p_job_title': jobTitle.trim(),
            'p_is_active': isActive,
          }),
        )
        .timeout(_timeout);
    _throwIfError(res, 'update staff account');
  }

  Future<void> deleteStaffMember({required String userId}) async {
    final res = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_delete_staff'),
          headers: _headers(write: true),
          body: jsonEncode({'p_user_id': userId}),
        )
        .timeout(_timeout);
    _throwIfError(res, 'delete staff account');
  }

  /// Uploads a dish photo directly to Supabase Storage (`menu-images` bucket)
  /// and returns its public HTTPS URL (allow-listed on the Web Storefront).
  Future<String> uploadDishImage({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    final safeName = fileName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final objectPath = '${DateTime.now().millisecondsSinceEpoch}_$safeName';
    final uri = PosSupabaseConfig.storageUploadUri(objectPath);

    final headers = <String, String>{
      'apikey': PosSupabaseConfig.publishableKey,
      'Content-Type': contentType,
      'x-upsert': 'true',
    };
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }

    final res = await _client
        .post(uri, headers: headers, body: bytes)
        .timeout(const Duration(seconds: 25));
    _throwIfError(res, 'upload dish image (make sure pos_schema_and_rls.sql created the menu-images bucket)');
    return PosSupabaseConfig.storagePublicUrl(objectPath);
  }

  Future<List<Map<String, dynamic>>?> _getRows(
    String table,
    Map<String, String> query, {
    required List<String> missingTables,
  }) async {
    final uri = PosSupabaseConfig.tableUri(table, query);
    final res = await _client.get(uri, headers: _headers()).timeout(_timeout);

    if (res.statusCode == 404) {
      missingTables.add(table);
      return null;
    }
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw PosApiException(
        'Access denied for "$table" (HTTP ${res.statusCode}). Run pos_schema_and_rls.sql in Supabase.',
        statusCode: res.statusCode,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw PosApiException('Failed to load $table (HTTP ${res.statusCode}).', statusCode: res.statusCode);
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! List) return <Map<String, dynamic>>[];
    return decoded.whereType<Map<String, dynamic>>().toList();
  }

  Future<PosSnapshot> fetchAll() async {
    final missing = <String>[];
    final results = await Future.wait<List<Map<String, dynamic>>?>([
      _getRows('site_settings', const {'select': '*', 'limit': '1'}, missingTables: missing),
      _getRows('menu_items', const {'select': '*', 'order': 'sort_order.asc,name.asc'}, missingTables: missing),
      _getRows('food_orders', const {'select': '*', 'order': 'created_at.desc', 'limit': '150'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_tables', const {'select': '*', 'order': 'sort_order.asc'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_inventory', const {'select': '*', 'order': 'name.asc'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_settings', const {'select': '*', 'limit': '1'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_staff', const {'select': '*', 'order': 'role.asc,full_name.asc'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_login_logs', const {'select': '*', 'order': 'created_at.desc', 'limit': '25'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_printers', const {'select': '*', 'order': 'sort_order.asc,name.asc'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_customers', const {'select': '*', 'order': 'total_spent.desc,full_name.asc'}, missingTables: missing)
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_staff_attendance', const {'select': '*', 'order': 'attendance_date.desc'}, missingTables: <String>[])
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_staff_payroll', const {'select': '*', 'order': 'month_key.desc'}, missingTables: <String>[])
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_staff_leaves', const {'select': '*', 'order': 'created_at.desc'}, missingTables: <String>[])
          .catchError((_) => <Map<String, dynamic>>[]),
      _getRows('pos_undo_backups', const {'select': 'id,record_count,created_at', 'id': 'eq.latest', 'limit': '1'}, missingTables: <String>[])
          .catchError((_) => <Map<String, dynamic>>[]),
    ]);

    final settingsRow = (results[0] != null && results[0]!.isNotEmpty) ? results[0]!.first : null;
    final posSettingsRow = (results[5] != null && results[5]!.isNotEmpty) ? results[5]!.first : null;
    final undoRow = (results[13] != null && results[13]!.isNotEmpty) ? results[13]!.first : null;

    return PosSnapshot(
      profile: PosRestaurantProfile.fromJson(settingsRow),
      menuItems: (results[1] ?? const []).map(PosMenuItem.fromJson).toList(),
      orders: (results[2] ?? const []).map(PosOrder.fromJson).toList(),
      tables: (results[3] ?? const []).map(PosTableModel.fromJson).toList(),
      inventory: (results[4] ?? const []).map(PosInventoryItem.fromJson).toList(),
      settings: PosSettingsModel.fromJson(posSettingsRow),
      missingTables: missing,
      staffMembers: (results[6] ?? const []).map(PosStaffMember.fromJson).toList(),
      loginLogs: (results[7] ?? const []).map(PosLoginLogEntry.fromJson).toList(),
      printers: (results[8] ?? const []).map(PosPrinterModel.fromJson).toList(),
      customers: (results[9] ?? const []).map(PosCustomerModel.fromJson).toList(),
      staffAttendance: (results[10] ?? const []).map(PosStaffAttendanceRecord.fromJson).toList(),
      staffPayroll: (results[11] ?? const []).map(PosStaffPayrollRecord.fromJson).toList(),
      staffLeaves: (results[12] ?? const []).map(PosStaffLeaveRequest.fromJson).toList(),
      undoBackupMeta: undoRow == null
          ? null
          : PosUndoBackupMeta(
              recordCount: (undoRow['record_count'] as num?)?.toInt() ?? 0,
              createdAt: undoRow['created_at'] != null
                  ? DateTime.tryParse(undoRow['created_at'].toString())?.toLocal()
                  : null,
            ),
    );
  }

  Future<List<PosOrder>> fetchOrdersOnly() async {
    final rows = await _getRows(
      'food_orders',
      const {'select': '*', 'order': 'created_at.desc', 'limit': '150'},
      missingTables: <String>[],
    );
    return (rows ?? const []).map(PosOrder.fromJson).toList();
  }

  Future<void> upsertMenuItem(PosMenuItem item) async {
    final uri = PosSupabaseConfig.tableUri('menu_items', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(item.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(res, 'save menu item');
  }

  Future<void> toggleMenuAvailability(String id, bool isAvailable) async {
    final uri = PosSupabaseConfig.tableUri('menu_items', {'id': 'eq.$id'});
    final res = await _client
        .patch(
          uri,
          headers: _headers(write: true, prefer: 'return=minimal'),
          body: jsonEncode({'is_available': isAvailable}),
        )
        .timeout(_timeout);
    _throwIfError(res, 'update menu availability');
  }

  Future<void> deleteMenuItem(String id) async {
    final uri = PosSupabaseConfig.tableUri('menu_items', {'id': 'eq.$id'});
    final res = await _client
        .delete(uri, headers: _headers(prefer: 'return=minimal'))
        .timeout(_timeout);
    _throwIfError(res, 'delete menu item');
  }

  Future<void> createPosOrder({
    required String customerName,
    required String customerPhone,
    required List<PosOrderItem> items,
    required double subtotalAmount,
    required double serviceCharge,
    required double taxAmount,
    required double discountAmount,
    required double totalAmount,
    required String orderType,
    required String tableLabel,
    required String paymentMethod,
    required String paymentStatus,
    required String status,
    String notes = '',
  }) async {
    final uri = PosSupabaseConfig.tableUri('food_orders');
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'return=minimal'),
          body: jsonEncode({
            'customer_name': customerName.trim().isEmpty ? 'Walk-in Guest' : customerName.trim(),
            'customer_phone': customerPhone.trim().isEmpty ? '+91 88859 99948' : customerPhone.trim(),
            'items': items.map((e) => e.toJson()).toList(),
            'subtotal_amount': subtotalAmount,
            'service_charge': serviceCharge,
            'tax_amount': taxAmount,
            'discount_amount': discountAmount,
            'total_amount': totalAmount,
            'order_type': orderType,
            'table_label': tableLabel,
            'source': 'pos',
            'payment_method': paymentMethod,
            'payment_status': paymentStatus,
            'status': status,
            'notes': notes.trim(),
          }),
        )
        .timeout(_timeout);
    _throwIfError(res, 'create POS order');
  }

  Future<void> updateOrderStatus(
    String orderId, {
    required String status,
    String? paymentMethod,
    String? paymentStatus,
  }) async {
    final payload = <String, dynamic>{'status': status};
    if (paymentMethod != null) payload['payment_method'] = paymentMethod;
    if (paymentStatus != null) payload['payment_status'] = paymentStatus;

    final uri = PosSupabaseConfig.tableUri('food_orders', {'id': 'eq.$orderId'});
    final res = await _client
        .patch(
          uri,
          headers: _headers(write: true, prefer: 'return=minimal'),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    _throwIfError(res, 'update order status');
  }

  Future<void> updateTableStatus({
    required String tableId,
    required String status,
    required int guestCount,
    String activeOrderRef = '',
    double activeAmount = 0,
    String? assignedServer,
    String? reservationName,
    String? reservationTime,
    String? reservationNotes,
  }) async {
    final normalized = status == 'Available' ? 'Free' : status;
    final payload = <String, dynamic>{
      'status': normalized,
      'guest_count': guestCount,
      'active_order_ref': activeOrderRef,
      'active_amount': activeAmount,
      'seated_at': normalized == 'Free' ? null : DateTime.now().toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (assignedServer != null) payload['assigned_server'] = assignedServer;
    if (reservationName != null) payload['reservation_name'] = reservationName;
    if (reservationTime != null) payload['reservation_time'] = reservationTime;
    if (reservationNotes != null) payload['reservation_notes'] = reservationNotes;

    final uri = PosSupabaseConfig.tableUri('pos_tables', {'id': 'eq.$tableId'});
    final res = await _client
        .patch(
          uri,
          headers: _headers(write: true, prefer: 'return=minimal'),
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    _throwIfError(res, 'update table');
  }

  Future<void> upsertTable(PosTableModel table) async {
    final uri = PosSupabaseConfig.tableUri('pos_tables', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(table.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(res, 'save table');
  }

  Future<void> upsertPrinter(PosPrinterModel printer) async {
    final uri = PosSupabaseConfig.tableUri('pos_printers', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(printer.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(res, 'save printer');
  }

  Future<void> deletePrinter(String id) async {
    final uri = PosSupabaseConfig.tableUri('pos_printers', {'id': 'eq.$id'});
    final res = await _client
        .delete(uri, headers: _headers(prefer: 'return=minimal'))
        .timeout(_timeout);
    _throwIfError(res, 'delete printer');
  }

  Future<void> upsertInventoryItem(PosInventoryItem item) async {
    final uri = PosSupabaseConfig.tableUri('pos_inventory', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(item.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(res, 'save inventory item');
  }

  Future<void> upsertCustomer(PosCustomerModel customer) async {
    final uri = PosSupabaseConfig.tableUri('pos_customers', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(customer.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(res, 'save customer');
  }

  Future<void> saveSettings({
    required PosSettingsModel settings,
    required String brandName,
    required String phonePrimary,
    required String email,
    required String address,
  }) async {
    final posUri = PosSupabaseConfig.tableUri('pos_settings', {'on_conflict': 'id'});
    final r1 = await _client
        .post(
          posUri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(settings.toPayload()),
        )
        .timeout(_timeout);
    _throwIfError(r1, 'save POS settings');

    final siteUri = PosSupabaseConfig.tableUri('site_settings', {'id': 'eq.default'});
    final r2 = await _client
        .patch(
          siteUri,
          headers: _headers(write: true, prefer: 'return=minimal'),
          body: jsonEncode({
            'brand_name': brandName.trim(),
            'phone_primary': phonePrimary.trim(),
            'email_reservations': email.trim(),
            'address': address.trim(),
          }),
        )
        .timeout(_timeout);
    _throwIfError(r2, 'update restaurant profile');
  }

  /// Admin-only complete operational data reset.
  /// Tries server-side atomic RPC (`pos_admin_reset_all_data`) first; falls back
  /// cleanly to authenticated REST deletes if SQL has not been upgraded yet.
  Future<void> resetAllPosData({required bool saveUndo}) async {
    final rpcRes = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_reset_all_data'),
          headers: _headers(write: true),
          body: jsonEncode({'p_save_undo': saveUndo}),
        )
        .timeout(const Duration(seconds: 25));

    if (rpcRes.statusCode >= 200 && rpcRes.statusCode < 300) {
      return;
    }

    if (rpcRes.statusCode != 404) {
      _throwIfError(rpcRes, 'reset POS data');
    }

    // Fallback: wipe operational tables via authenticated PostgREST DELETE
    const tablesToWipe = [
      'food_orders',
      'menu_items',
      'pos_tables',
      'pos_inventory',
      'pos_customers',
      'pos_printers',
      'pos_login_logs',
    ];
    for (final table in tablesToWipe) {
      try {
        final uri = PosSupabaseConfig.tableUri(table, {'id': 'not.is.null'});
        await _client
            .delete(uri, headers: _headers(prefer: 'return=minimal'))
            .timeout(_timeout);
      } catch (_) {}
    }
  }

  /// Restores data saved via `pos_admin_reset_all_data(true)`.
  /// Returns true if restored on the server via RPC, or false if caller should
  /// restore from local device snapshot fallback.
  Future<bool> undoLastResetRpc() async {
    final rpcRes = await _client
        .post(
          PosSupabaseConfig.rpcUri('pos_admin_undo_reset'),
          headers: _headers(write: true),
          body: jsonEncode(const <String, dynamic>{}),
        )
        .timeout(const Duration(seconds: 25));

    if (rpcRes.statusCode >= 200 && rpcRes.statusCode < 300) {
      return true;
    }
    if (rpcRes.statusCode == 404) {
      return false;
    }
    _throwIfError(rpcRes, 'undo POS data reset');
    return false;
  }

  /// Restores a local JSON snapshot back into Supabase tables (fallback when RPC isn't installed yet).
  Future<void> restoreSnapshotViaRest(Map<String, dynamic> snapshot) async {
    Future<void> restoreList(String table, String conflictCol, List<dynamic>? rows) async {
      if (rows == null || rows.isEmpty) return;
      final payload = rows.whereType<Map<String, dynamic>>().toList();
      if (payload.isEmpty) return;
      final uri = PosSupabaseConfig.tableUri(table, {'on_conflict': conflictCol});
      final res = await _client
          .post(
            uri,
            headers: _headers(
              write: true,
              prefer: 'resolution=merge-duplicates,return=minimal',
            ),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode == 404) return;
      _throwIfError(res, 'restore $table');
    }

    await restoreList('menu_items', 'id', snapshot['menu_items'] as List<dynamic>?);
    await restoreList('pos_tables', 'id', snapshot['pos_tables'] as List<dynamic>?);
    await restoreList('pos_inventory', 'id', snapshot['pos_inventory'] as List<dynamic>?);
    await restoreList('pos_customers', 'id', snapshot['pos_customers'] as List<dynamic>?);
    await restoreList('pos_printers', 'id', snapshot['pos_printers'] as List<dynamic>?);

    final orders = snapshot['food_orders'] as List<dynamic>?;
    if (orders != null && orders.isNotEmpty) {
      final orderPayload = orders.whereType<Map<String, dynamic>>().toList();
      if (orderPayload.isNotEmpty) {
        final uri = PosSupabaseConfig.tableUri('food_orders', {'on_conflict': 'id'});
        final res = await _client
            .post(
              uri,
              headers: _headers(
                write: true,
                prefer: 'resolution=merge-duplicates,return=minimal',
              ),
              body: jsonEncode(orderPayload),
            )
            .timeout(const Duration(seconds: 25));
        if (res.statusCode != 404) {
          _throwIfError(res, 'restore food_orders');
        }
      }
    }
  }

  Future<void> upsertStaffAttendance(PosStaffAttendanceRecord rec) async {
    final uri = PosSupabaseConfig.tableUri('pos_staff_attendance', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(rec.toPayload()),
        )
        .timeout(_timeout);
    if (res.statusCode == 404) return;
    _throwIfError(res, 'save staff attendance');
  }

  Future<void> upsertStaffPayroll(PosStaffPayrollRecord rec) async {
    final uri = PosSupabaseConfig.tableUri('pos_staff_payroll', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(rec.toPayload()),
        )
        .timeout(_timeout);
    if (res.statusCode == 404) return;
    _throwIfError(res, 'save staff payroll');
  }

  Future<void> upsertStaffLeave(PosStaffLeaveRequest rec) async {
    final uri = PosSupabaseConfig.tableUri('pos_staff_leaves', {'on_conflict': 'id'});
    final res = await _client
        .post(
          uri,
          headers: _headers(write: true, prefer: 'resolution=merge-duplicates,return=minimal'),
          body: jsonEncode(rec.toPayload()),
        )
        .timeout(_timeout);
    if (res.statusCode == 404) return;
    _throwIfError(res, 'save leave request');
  }

  void _throwIfError(http.Response res, String action) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    String detail = 'Failed to $action (HTTP ${res.statusCode}).';
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map && decoded['message'] is String) {
        detail = decoded['message'] as String;
      }
    } catch (_) {}
    throw PosApiException(detail, statusCode: res.statusCode);
  }

  void dispose() => _client.close();
}
