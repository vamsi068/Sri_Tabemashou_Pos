import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sri_tabemashou_pos/main.dart';
import 'package:sri_tabemashou_pos/models/pos_models.dart';
import 'package:sri_tabemashou_pos/services/pos_location_service.dart';
import 'package:sri_tabemashou_pos/services/pos_session_storage_stub.dart';
import 'package:sri_tabemashou_pos/services/pos_supabase_service.dart';
import 'package:sri_tabemashou_pos/state/pos_controller.dart';

http.Response _json(Object data, [int status = 200]) => http.Response(
      jsonEncode(data),
      status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'POS renders all 9 screens, 2-column Edit Dish modal, live Web Orders, and Supabase sync',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final postedEndpoints = <String>[];
    final menuStore = <Map<String, dynamic>>[
      {
        'id': 'ITEM-SUSHI-01',
        'name': 'Salmon Nigiri Set (8 pcs)',
        'category': 'Japanese',
        'price': 649.0,
        'description':
            'Fresh Norwegian salmon, sushi rice, wasabi, nikiri glaze.',
        'image_url': 'assets/menu/sushi.png',
        'is_veg': false,
        'is_available': true,
        'is_bestseller': true,
        'badge': 'SIGNATURE',
        'serves': 'Serves 1-2',
        'spice_level': 1,
        'sort_order': 1,
      },
    ];

    final mockClient = MockClient((req) async {
      expect(req.headers['apikey'], isNotNull);
      final path = req.url.path;

      if (req.method == 'POST' && path.endsWith('/menu_items')) {
        expect(req.headers['Authorization'], startsWith('Bearer '));
        postedEndpoints.add('POST menu_items');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        menuStore.removeWhere((m) => m['id'] == body['id']);
        menuStore.add(body);
        return http.Response('', 201);
      }

      if (path.endsWith('/site_settings')) {
        return _json([
          {
            'brand_name': 'Sri Tabemashou',
            'city': 'Vijayawada',
            'established_year': '2018',
            'address':
                '59A-20-11/4, Tangellamudivari Street, Gurunanak Colony, Vijayawada, Andhra Pradesh - 520007',
            'open_hours': 'Open Daily 11 AM – 11 PM',
            'phone_primary': '+91 88859 99948',
            'email_reservations': 'sritabemashou@gmail.com',
            'guest_rating': 4.9,
          }
        ]);
      }
      if (path.endsWith('/menu_items')) return _json(menuStore);
      if (path.endsWith('/food_orders')) {
        return _json([
          {
            'id': 'ord-web-1',
            'order_number': '#ST-2051',
            'customer_name': 'Ravi Kumar',
            'customer_phone': '+91 98480 55443',
            'items': [
              {
                'id': 'ITEM-SUSHI-01',
                'name': 'Salmon Nigiri Set (8 pcs)',
                'qty': 2,
                'unit_price': 649.0,
              },
            ],
            'subtotal_amount': 1298.0,
            'total_amount': 1298.0,
            'notes': '[Delivery] | Address: Gurunanak Colony, Vijayawada',
            'status': 'pending',
            'order_type': 'Online',
            'table_label': '',
            'source': 'web',
            'payment_method': 'Unpaid',
            'payment_status': 'unpaid',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          },
          {
            'id': 'ord-pos-1',
            'order_number': '#ST-2052',
            'customer_name': 'Walk-in Guest',
            'customer_phone': '+91 88859 99948',
            'items': [
              {
                'id': 'ITEM-SUSHI-01',
                'name': 'Salmon Nigiri Set (8 pcs)',
                'qty': 1,
                'unit_price': 649.0,
              },
            ],
            'subtotal_amount': 649.0,
            'total_amount': 649.0,
            'notes': '',
            'status': 'completed',
            'order_type': 'Dine-In',
            'table_label': 'T1',
            'source': 'pos',
            'payment_method': 'Cash',
            'payment_status': 'paid',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          },
        ]);
      }
      if (path.endsWith('/pos_tables')) {
        return _json([
          {
            'id': 'T1',
            'label': 'T1',
            'seats': 4,
            'zone': 'Main Floor',
            'status': 'Available',
            'guest_count': 0,
            'active_order_ref': '',
            'active_amount': 0,
            'sort_order': 1,
          }
        ]);
      }
      if (path.endsWith('/pos_inventory')) {
        return _json([
          {
            'id': 'INV-01',
            'name': 'Brioche Burger Buns',
            'subtitle': 'Fresh baked daily',
            'category': 'Bakery',
            'sku': 'BAK-001',
            'quantity': 48,
            'max_quantity': 80,
            'reorder_level': 15,
            'unit': 'pcs',
          }
        ]);
      }
      if (path.endsWith('/pos_settings')) return _json([{'id': 'default'}]);
      if (path.endsWith('/pos_printers')) {
        return _json([
          {
            'id': 'PRN-01',
            'name': 'Kitchen Printer 01',
            'model': 'Epson TM-T88',
            'connection_info': 'IP 192.168.1.24',
            'station': 'Hot Kitchen',
            'is_online': true,
            'sort_order': 1,
          }
        ]);
      }
      if (path.endsWith('/pos_customers')) {
        return _json([
          {
            'id': 'CUST-1',
            'full_name': 'Priya Sharma',
            'phone': '+91 98480 11223',
            'email': 'priya@example.com',
            'tier': 'VIP',
            'loyalty_points': 1240,
            'points_redeemed': 200,
            'visits_count': 12,
            'total_spent': 12400.0,
            'preferences': 'Prefers window seat',
          }
        ]);
      }
      if (path.endsWith('/pos_staff')) {
        return _json([
          {
            'user_id': 'admin-1',
            'email': 'sritabemashou@gmail.com',
            'full_name': 'Admin',
            'role': 'admin',
            'job_title': 'Owner / Admin',
            'is_active': true,
          }
        ]);
      }
      return _json([]);
    });

    final controller = PosController(
      service: PosSupabaseService(client: mockClient),
      enableAutoPolling: false,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(SriTabemashouPosApp(controller: controller));
    await tester.pump();
    expect(find.text('Sri Tabemashou'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Admin Login'), findsNothing);
    expect(find.text('Staff Login'), findsNothing);
    expect(find.textContaining('Supabase'), findsNothing);

    await controller.attachSessionForTest(const PosAuthSession(
      accessToken: 'jwt-test-token',
      refreshToken: 'refresh-test',
      email: 'sritabemashou@gmail.com',
      displayName: 'Admin',
      role: 'admin',
      roleLabel: 'Admin • Unrestricted',
    ));
    await tester.pumpAndSettle();

    expect(find.text('Sri Tabemashou'), findsAtLeastNWidgets(1));
    expect(find.text('Sales Overview'), findsOneWidget);
    expect(find.text('Sales by Category'), findsOneWidget);
    expect(find.text('Live Orders'), findsOneWidget);
    expect(find.text('Top Items'), findsOneWidget);

    // Sidebar Welcome Back / Shift card is removed
    expect(find.text('Welcome back, Team!'), findsNothing);

    // Bell icon opens Notifications (Online Orders + Inventory Alerts) with Clear button;
    // tapping an online order removes it from notifications & loads it into POS Cart
    await tester.tap(
      find.byTooltip('Notifications (Online Orders & Inventory Alerts)'),
    );
    await tester.pumpAndSettle();
    expect(find.text('ONLINE & LIVE ORDERS'), findsOneWidget);
    expect(find.text('INVENTORY ALERTS'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
    await tester.tap(find.text('#ST-2051').first);
    await tester.pumpAndSettle();
    expect(find.text('POS Billing'), findsOneWidget);
    expect(controller.billLines, isNotEmpty);
    expect(controller.notificationOrders, isEmpty);
    expect(find.text('Print Bill'), findsOneWidget);

    // Top-right Admin menu opens Account & Settings / Sign Out dropdown
    await tester.tap(find.byTooltip('Account menu'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Settings'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);
    await tester.tap(find.text('Account & Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Restaurant Information'), findsOneWidget);

    // Calendar date filtering updates ordersForSelectedDate
    controller.setSelectedDate(DateTime(2020, 1, 1));
    await tester.pumpAndSettle();
    expect(controller.ordersForSelectedDate, isEmpty);
    controller.clearSelectedDate();
    await tester.pumpAndSettle();
    expect(controller.ordersForSelectedDate, isNotEmpty);

    // Navigate to Menu via left sidebar and open Edit Dish modal
    await tester.tap(find.text('Menu').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit dish').first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Dish'), findsOneWidget);
    expect(find.text('Browse Files'), findsOneWidget);
    expect(find.text('Available on Web'), findsOneWidget);
    await tester.tap(find.text('Save Changes  →'));
    await tester.pumpAndSettle();
    expect(postedEndpoints, contains('POST menu_items'));

    // Verify all remaining POS tabs render with zero overflows
    // (Tables is now opened from the POS Terminal header button, NOT the sidebar!)
    for (final label in const [
      'POS Terminal',
      'Orders',
      'Kitchen Display',
      'Customers',
      'Inventory',
      'Reports',
      'Staff',
      'Settings'
    ]) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      if (label == 'POS Terminal') {
        expect(find.text('Print Bill'), findsOneWidget);
        // Tables button sits beside search bar on POS Terminal and opens Floor Layout
        expect(find.text('Tables'), findsOneWidget);
        await tester.tap(find.text('Tables').first);
        await tester.pumpAndSettle();
        expect(find.text('Floor Layout'), findsOneWidget);
        await tester.tap(find.text('POS Billing').first);
        await tester.pumpAndSettle();
      }
      if (label == 'Orders') {
        expect(find.text('Web Orders'), findsAtLeastNWidgets(1));
        expect(find.text('Store Orders'), findsOneWidget);
        expect(find.text('Rejected Orders'), findsOneWidget);
        expect(find.text('Orders Value'), findsOneWidget);
        expect(find.text('CUSTOMER DETAILS'), findsOneWidget);
        expect(find.text('Print'), findsOneWidget);
        expect(find.text('Table Status'), findsNothing);
        expect(find.text('Start Preparing  →'), findsNothing);
        expect(find.text('Reject Order'), findsNothing);
        expect(find.textContaining('Walk-in Guest'), findsAtLeastNWidgets(1));
      }
      if (label == 'Customers') {
        expect(find.text('Customer List'), findsOneWidget);
        expect(find.text('Priya Sharma'), findsAtLeastNWidgets(1));
        // Tapping customer opens full Customer Profile View
        await tester.tap(find.text('Priya Sharma').first);
        await tester.pumpAndSettle();
        expect(find.text('Back to Customer Directory'), findsOneWidget);
        expect(find.text('Order Summary'), findsOneWidget);
        expect(find.text('Loyalty Summary'), findsOneWidget);
        expect(find.text('Favorite Items'), findsOneWidget);
        expect(find.text('Customer Lifetime Value'), findsOneWidget);
        await tester.tap(find.text('Back to Customer Directory'));
        await tester.pumpAndSettle();
        expect(find.text('Customer List'), findsOneWidget);
      }
      if (label == 'Reports') {
        expect(find.text('Custom'), findsOneWidget);
        expect(find.text('Compare to:'), findsOneWidget);
        expect(find.text('Export PDF'), findsOneWidget);
        expect(find.text('Export Excel'), findsOneWidget);
      }
      if (label == 'Staff') {
        expect(find.text('All Staff'), findsAtLeastNWidgets(1));
        expect(find.text('Attendance Today'), findsOneWidget);
        expect(find.text('Shifts'), findsOneWidget);
        expect(find.text('Payroll'), findsAtLeastNWidgets(1));
        expect(find.text('Leave & Performance'), findsOneWidget);
        expect(find.text('Roles & Permissions'), findsAtLeastNWidgets(1));
        expect(find.text("Today's Shifts"), findsOneWidget);
        expect(find.text('Add New Staff'), findsOneWidget);
      }
      if (label == 'Settings') {
        expect(find.text('Restaurant Information'), findsOneWidget);
        expect(find.text('Opening Hours'), findsOneWidget);
        expect(find.text('Printer & Receipts'), findsOneWidget);
        expect(find.text('Kitchen Printer 01'), findsOneWidget);
        expect(find.text('System & Devices'), findsOneWidget);
        expect(find.text('Reset Data'), findsOneWidget);
        expect(find.text('Undo Reset'), findsOneWidget);
        await tester.tap(find.text('Reset Data'));
        await tester.pumpAndSettle();
        expect(find.text('Reset All POS Data'), findsOneWidget);
        expect(find.text('Save data in Undo (Allow restore later)'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('General').first);
        await tester.pumpAndSettle();
        expect(find.text('Admin Account & Password'), findsOneWidget);
        expect(find.text('Staff Login Security (Wi-Fi & GPS)'), findsOneWidget);
      }
    }
  });

  test('Admin logs in anywhere without GPS, changes password, and adds Staff; Staff blocked outside Wi-Fi/GPS',
      () async {
    bool gpsWasRequested = false;
    bool logoutCalled = false;
    bool passwordUpdated = false;
    bool staffCreated = false;
    String activeEmail = '';

    final mockClient = MockClient((req) async {
      final path = req.url.path;

      if (req.method == 'POST' && path.endsWith('/auth/v1/token')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        activeEmail = (body['email'] ?? '').toString();
        return _json({
          'access_token': 'tok-$activeEmail',
          'refresh_token': 'ref-$activeEmail',
          'user': {
            'id': activeEmail == 'sritabemashou@gmail.com' ? 'uid-admin' : 'uid-staff',
            'email': activeEmail,
            'user_metadata': {'full_name': activeEmail == 'sritabemashou@gmail.com' ? 'Admin' : 'Arjun'},
          },
        });
      }

      if (req.method == 'POST' && path.endsWith('/auth/v1/logout')) {
        logoutCalled = true;
        return http.Response('', 204);
      }

      if (req.method == 'PUT' && path.endsWith('/auth/v1/user')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['password'], 'NewAdmin@2026');
        passwordUpdated = true;
        return _json({'id': 'uid-admin'});
      }

      if (path.endsWith('/rpc/pos_mark_password_changed')) {
        return http.Response('', 204);
      }

      if (path.endsWith('/rpc/pos_admin_create_staff')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(body['p_email'], 'cashier1@tabemashou.com');
        expect(body['p_password'], 'Staff@123');
        staffCreated = true;
        return _json({
          'user_id': 'uid-staff-1',
          'email': 'cashier1@tabemashou.com',
          'full_name': 'Arjun',
          'role': 'staff',
          'job_title': 'Cashier',
          'is_active': true,
        });
      }

      if (path.endsWith('/rpc/pos_verify_login_access')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (activeEmail == 'sritabemashou@gmail.com') {
          return _json({
            'allowed': true,
            'role': 'admin',
            'full_name': 'Admin',
            'job_title': 'Owner / Admin',
            'password_changed': false,
            'client_ip': '103.21.55.10',
            'verified_by': 'Admin • Unrestricted Anywhere',
            'reason': 'Admin unrestricted access',
          });
        }
        // Staff check: allow only if GPS is at restaurant (lat ~ 16.5062)
        final lat = (body['p_lat'] as num?)?.toDouble();
        if (lat != null && (lat - 16.5062).abs() < 0.001) {
          return _json({
            'allowed': true,
            'role': 'staff',
            'full_name': 'Arjun',
            'job_title': 'Cashier',
            'password_changed': true,
            'client_ip': '49.205.10.20',
            'verified_by': 'Restaurant GPS (12m away)',
            'reason': 'Verified inside restaurant GPS radius.',
          });
        }
        return _json({
          'allowed': false,
          'role': 'staff',
          'full_name': 'Arjun',
          'job_title': 'Cashier',
          'client_ip': '182.70.11.4',
          'reason': 'Access Denied: Connect to Restaurant Wi-Fi or sign in at the restaurant.',
        });
      }

      return _json([]);
    });

    // 1. Admin logs in from anywhere — GPS is NOT even requested!
    final adminController = PosController(
      service: PosSupabaseService(client: mockClient),
      locationFetcher: () async {
        gpsWasRequested = true;
        return const PosLocationResult(errorMessage: 'GPS disabled');
      },
      enableAutoPolling: false,
    );
    addTearDown(adminController.dispose);

    await adminController.signIn(
      email: 'sritabemashou@gmail.com',
      password: 'Vamsi@2328',
    );
    expect(gpsWasRequested, isFalse);
    expect(adminController.isAuthenticated, isTrue);
    expect(adminController.isAdmin, isTrue);
    expect(adminController.showDefaultPasswordTip, isTrue);

    // Admin changes password in Settings
    await adminController.changeOwnPassword(
      currentPassword: 'Vamsi@2328',
      newPassword: 'NewAdmin@2026',
    );
    expect(passwordUpdated, isTrue);
    expect(adminController.showDefaultPasswordTip, isFalse);

    // Admin creates Staff account
    await adminController.createStaffMember(
      email: 'cashier1@tabemashou.com',
      password: 'Staff@123',
      fullName: 'Arjun',
      jobTitle: 'Cashier',
    );
    expect(staffCreated, isTrue);

    // 2. Staff tries to log in from outside restaurant -> BLOCKED & logged out
    final blockedStaffController = PosController(
      service: PosSupabaseService(client: mockClient),
      locationFetcher: () async {
        gpsWasRequested = true;
        return const PosLocationResult(
          position: PosGeoPosition(latitude: 17.3850, longitude: 78.4867),
        );
      },
      enableAutoPolling: false,
    );
    addTearDown(blockedStaffController.dispose);

    await expectLater(
      blockedStaffController.signIn(
        email: 'cashier1@tabemashou.com',
        password: 'Staff@123',
      ),
      throwsA(isA<PosApiException>().having(
        (e) => e.message,
        'message',
        contains('Access Denied'),
      )),
    );
    expect(gpsWasRequested, isTrue);
    expect(logoutCalled, isTrue);
    expect(blockedStaffController.isAuthenticated, isFalse);

    // 3. Staff logs in AT the restaurant -> ALLOWED, non-admin
    final allowedStaffController = PosController(
      service: PosSupabaseService(client: mockClient),
      locationFetcher: () async => const PosLocationResult(
        position: PosGeoPosition(latitude: 16.5062, longitude: 80.6480),
      ),
      enableAutoPolling: false,
    );
    addTearDown(allowedStaffController.dispose);

    await allowedStaffController.signIn(
      email: 'cashier1@tabemashou.com',
      password: 'Staff@123',
    );
    expect(allowedStaffController.isAuthenticated, isTrue);
    expect(allowedStaffController.isAdmin, isFalse);
    expect(allowedStaffController.session?.verifiedBy, contains('Restaurant GPS'));
  });

  test(
      'Session persists across tab close/reload with automatic token refresh until explicit signOut',
      () async {
    bool refreshedCalled = false;
    final sharedStorage = InMemoryPosSessionStorage();

    final mockClient = MockClient((req) async {
      final path = req.url.path;
      if (req.method == 'POST' && path.endsWith('/auth/v1/token')) {
        final grant = req.url.queryParameters['grant_type'];
        if (grant == 'refresh_token') {
          refreshedCalled = true;
          return _json({
            'access_token': 'refreshed-jwt-token',
            'refresh_token': 'rotated-refresh-token',
          });
        }
        return _json({
          'access_token': 'initial-jwt-token',
          'refresh_token': 'initial-refresh-token',
          'user': {
            'id': 'uid-admin',
            'email': 'sritabemashou@gmail.com',
            'user_metadata': {'full_name': 'Admin'},
          },
        });
      }
      if (path.endsWith('/rpc/pos_verify_login_access')) {
        return _json({
          'allowed': true,
          'role': 'admin',
          'full_name': 'Admin',
          'job_title': 'Owner / Admin',
          'password_changed': true,
          'verified_by': 'Admin • Unrestricted Anywhere',
        });
      }
      if (path.endsWith('/auth/v1/logout')) return http.Response('', 204);
      return _json([]);
    });

    // 1. User logs in on this device -> session saved to storage
    final firstSessionCtrl = PosController(
      service: PosSupabaseService(client: mockClient),
      sessionStorage: sharedStorage,
      enableAutoPolling: false,
      autoRestoreSession: false,
    );
    addTearDown(firstSessionCtrl.dispose);

    await firstSessionCtrl.signIn(
      email: 'sritabemashou@gmail.com',
      password: 'Vamsi@2328',
    );
    expect(firstSessionCtrl.isAuthenticated, isTrue);
    expect(sharedStorage.read(), isNotNull);

    // 2. Simulate closing tab / reloading browser -> brand new controller restores & refreshes automatically
    final reloadedCtrl = PosController(
      service: PosSupabaseService(client: mockClient),
      sessionStorage: sharedStorage,
      enableAutoPolling: false,
      autoRestoreSession: false,
    );
    addTearDown(reloadedCtrl.dispose);

    await reloadedCtrl.restoreSession();
    expect(reloadedCtrl.isAuthenticated, isTrue);
    expect(refreshedCalled, isTrue);
    expect(reloadedCtrl.session?.accessToken, 'refreshed-jwt-token');
    expect(reloadedCtrl.session?.refreshToken, 'rotated-refresh-token');

    // 3. Explicit Logout clears stored session -> next reload shows Login screen
    reloadedCtrl.signOut();
    expect(reloadedCtrl.isAuthenticated, isFalse);
    expect(sharedStorage.read(), isNull);

    final afterLogoutCtrl = PosController(
      service: PosSupabaseService(client: mockClient),
      sessionStorage: sharedStorage,
      enableAutoPolling: false,
      autoRestoreSession: false,
    );
    addTearDown(afterLogoutCtrl.dispose);
    await afterLogoutCtrl.restoreSession();
    expect(afterLogoutCtrl.isAuthenticated, isFalse);
  });

  test('Settings Reset Data saves Undo backup ONLY when selected and restores all data on Undo Reset',
      () async {
    final undoStorage = InMemoryPosSessionStorage();
    List<Map<String, dynamic>> menuStore = [
      {
        'id': 'ITEM-1',
        'name': 'Chilli Prawns',
        'category': 'Indo-Chinese',
        'price': 269.0,
        'description': 'Crispy spiced prawns',
        'image_url': '',
        'is_veg': false,
        'is_available': true,
        'is_bestseller': true,
        'badge': '',
        'serves': 'Serves 2',
        'spice_level': 2,
        'sort_order': 1,
      },
    ];
    List<Map<String, dynamic>> savedBackup = [];

    final mockClient = MockClient((req) async {
      final path = req.url.path;
      if (path.endsWith('/rpc/pos_admin_reset_all_data')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final saveUndo = body['p_save_undo'] == true;
        if (saveUndo) {
          savedBackup = List<Map<String, dynamic>>.from(menuStore);
        } else {
          savedBackup = [];
        }
        menuStore = [];
        return _json({'saved_undo': saveUndo, 'record_count': savedBackup.length});
      }
      if (path.endsWith('/rpc/pos_admin_undo_reset')) {
        if (savedBackup.isEmpty) {
          return _json({'message': 'No Undo backup available'}, 404);
        }
        menuStore = List<Map<String, dynamic>>.from(savedBackup);
        savedBackup = [];
        return _json({'restored': true, 'record_count': menuStore.length});
      }
      if (path.endsWith('/pos_undo_backups')) {
        if (savedBackup.isEmpty) return _json([]);
        return _json([
          {
            'id': 'latest',
            'record_count': savedBackup.length,
            'created_at': DateTime.now().toUtc().toIso8601String(),
          }
        ]);
      }
      if (path.endsWith('/menu_items')) return _json(menuStore);
      return _json([]);
    });

    final ctrl = PosController(
      service: PosSupabaseService(client: mockClient),
      undoStorage: undoStorage,
      enableAutoPolling: false,
      autoRestoreSession: false,
    );
    addTearDown(ctrl.dispose);

    await ctrl.attachSessionForTest(const PosAuthSession(
      accessToken: 'jwt-admin',
      refreshToken: 'ref-admin',
      email: 'sritabemashou@gmail.com',
      displayName: 'Admin',
      role: 'admin',
      roleLabel: 'Admin • Unrestricted',
    ));
    expect(ctrl.menuItems.length, 1);
    expect(ctrl.hasUndoBackup, isFalse);

    // Case 1: Reset WITH Undo selected -> wipes data AND stores backup
    await ctrl.resetAllPosData(saveUndo: true);
    expect(ctrl.menuItems, isEmpty);
    expect(ctrl.hasUndoBackup, isTrue);

    // Press Undo Reset -> all data comes back!
    await ctrl.undoLastReset();
    expect(ctrl.menuItems.length, 1);
    expect(ctrl.menuItems.first.name, 'Chilli Prawns');
    expect(ctrl.hasUndoBackup, isFalse);

    // Case 2: Reset WITHOUT Undo selected -> wipes data permanently, NO Undo stored
    await ctrl.resetAllPosData(saveUndo: false);
    expect(ctrl.menuItems, isEmpty);
    expect(ctrl.hasUndoBackup, isFalse);
  });
}
