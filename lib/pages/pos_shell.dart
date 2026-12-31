import 'dart:async';
import 'package:flutter/material.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';
import 'billing_page.dart';
import 'customers_page.dart';
import 'dashboard_page.dart';
import 'inventory_page.dart';
import 'kds_page.dart';
import 'menus_page.dart';
import 'orders_page.dart';
import 'reports_page.dart';
import 'settings_page.dart';
import 'staff_page.dart';
import 'tables_page.dart';

class _NavItemDef {
  const _NavItemDef(this.label, this.subtitle, this.icon);
  final String label;
  final String subtitle;
  final IconData icon;
}

class PosShell extends StatefulWidget {
  const PosShell({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosShell> createState() => _PosShellState();
}

class _PosShellState extends State<PosShell> {
  static const String _sidebarBgAsset = 'assets/logo/sidebar_bg.jpg';
  static const String _washiCanvasAsset = 'assets/logo/washi_canvas_bg.jpg';

  static const List<_NavItemDef> _navItems = [
    _NavItemDef('Dashboard', 'Live overview of sales, tables & kitchen',
        Icons.grid_view_rounded),
    _NavItemDef('POS Terminal',
        'New order • Dine-in • Create bill & take payment',
        Icons.shopping_cart_outlined),
    _NavItemDef('Orders',
        'Manage POS orders • Real-time billing & receipts',
        Icons.receipt_long_outlined),
    _NavItemDef('Menu', 'Manage dishes, prices & live Web Storefront sync',
        Icons.menu_book_outlined),
    _NavItemDef('Kitchen Display', 'Live KOT • Real-time kitchen queue',
        Icons.soup_kitchen_outlined),
    _NavItemDef('Customers',
        'Manage guest profiles, visits & loyalty rewards',
        Icons.people_outline_rounded),
    _NavItemDef('Inventory', 'Stock levels • Ingredients & supplies',
        Icons.inventory_2_outlined),
    _NavItemDef('Reports', 'Sales performance, GST summary & insights',
        Icons.bar_chart_rounded),
    _NavItemDef('Staff',
        'Manage team members, attendance, shifts, roles, payroll & performance.',
        Icons.badge_outlined),
    _NavItemDef('Settings',
        'Manage restaurant, receipts, tax, devices & team access.',
        Icons.settings_outlined),
  ];

  int _selectedIndex = 0;
  bool _showPosTablesView = false;
  String _settingsInitialSection = 'Restaurant';
  String? _openCustomerName;
  String? _openCustomerPhone;
  int _openCustomerNonce = 0;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  DateTime _now = DateTime.now();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openCustomerProfileFromOrder(String name, String phone) {
    setState(() {
      _openCustomerName = name;
      _openCustomerPhone = phone;
      _openCustomerNonce++;
      _selectedIndex = 5;
      _showPosTablesView = false;
    });
  }

  void _goTo(int index, {bool showTables = false, String? settingsSection}) =>
      setState(() {
        _selectedIndex = index;
        _showPosTablesView = index == 1 ? showTables : false;
        if (index == 9) {
          _settingsInitialSection = settingsSection ?? 'Restaurant';
        }
      });

  String _greeting() {
    final h = _now.hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _servicePeriod() {
    final h = _now.hour;
    if (h < 12) return 'Morning Prep';
    if (h < 16) return 'Lunch Service';
    if (h < 19) return 'Evening Service';
    return 'Dinner Service';
  }

  String _formattedDateShort(DateTime dt) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${days[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formattedClock(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  Future<void> _openCalendarPicker(PosController c) async {
    final initial = c.selectedDate ?? _now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(_now.year + 2, 12, 31),
      helpText: 'FILTER POS DATA BY DATE',
      cancelText: c.hasDateFilter ? 'Show All Dates' : 'Cancel',
      confirmText: 'Show Date Data',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: PosColors.sidebarDeep,
              onPrimary: Colors.white,
              surface: PosColors.surface,
              onSurface: PosColors.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      c.setSelectedDate(picked);
    } else if (c.hasDateFilter) {
      c.clearSelectedDate();
    }
  }

  void _showNotificationsPanel(PosController c) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Notifications',
      barrierColor: Colors.black.withValues(alpha: 0.25),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, _, _) {
        return ListenableBuilder(
          listenable: c,
          builder: (ctx, _) {
            final onlineOrders = c.notificationOrders;
            final stockAlerts = c.inventoryAlerts;
            final hasAny = onlineOrders.isNotEmpty || stockAlerts.isNotEmpty;
            return SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 66, right: 24, left: 16),
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 410,
                      constraints: const BoxConstraints(maxHeight: 580),
                      decoration: BoxDecoration(
                        color: PosColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: PosColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: PosColors.sidebarDeep.withValues(alpha: 0.22),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header with Clear All button
                          Container(
                            padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                            decoration: const BoxDecoration(
                              color: PosColors.sidebarDeep,
                              borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(17)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.notifications_active_outlined,
                                    color: PosColors.goldLight, size: 19),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('Notifications',
                                          style: PosText.display(17,
                                              color: Colors.white)),
                                      Text(
                                        '${onlineOrders.length} online order(s) • ${stockAlerts.length} stock alert(s)',
                                        style: PosText.body(11,
                                            color: PosColors.goldLight),
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasAny)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: PosColors.goldLight,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: c.clearAllNotifications,
                                    child: const Text('Clear',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                IconButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  icon: const Icon(Icons.close_rounded,
                                      color: Colors.white, size: 18),
                                ),
                              ],
                            ),
                          ),
                          Flexible(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Section 1: Online Web Orders ONLY
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text('ONLINE & LIVE ORDERS',
                                          style: PosText.body(10.5,
                                              color: PosColors.emerald,
                                              weight: FontWeight.w800,
                                              letterSpacing: 1.1)),
                                      Text('Tap order → POS Cart',
                                          style: PosText.body(10,
                                              color: PosColors.muted)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  if (onlineOrders.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: PosColors.surfaceWarm,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'No new online orders right now.',
                                        style: PosText.body(12,
                                            color: PosColors.muted),
                                      ),
                                    )
                                  else
                                    for (final o in onlineOrders.take(8))
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: InkWell(
                                          onTap: () {
                                            c.loadOrderIntoCart(o);
                                            Navigator.of(ctx).pop();
                                            _goTo(1);
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Loaded ${o.orderNumber} (${o.customerName}) into POS Cart — press Pay to print KOT + Bill!',
                                                ),
                                                backgroundColor:
                                                    PosColors.emerald,
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.all(11),
                                            decoration: BoxDecoration(
                                              color: PosColors.tealSoft
                                                  .withValues(alpha: 0.55),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: PosColors.tealBorder),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 36,
                                                  height: 36,
                                                  decoration: BoxDecoration(
                                                    color: PosColors.emerald,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: const Icon(
                                                      Icons
                                                          .shopping_bag_outlined,
                                                      color: Colors.white,
                                                      size: 18),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Wrap(
                                                        spacing: 6,
                                                        runSpacing: 4,
                                                        crossAxisAlignment:
                                                            WrapCrossAlignment
                                                                .center,
                                                        children: [
                                                          Text(o.orderNumber,
                                                              style: PosText.body(
                                                                  12.5,
                                                                  color: PosColors
                                                                      .sidebarDeep,
                                                                  weight:
                                                                      FontWeight
                                                                          .w800)),
                                                          const PosStatusBadge(
                                                              label:
                                                                  'Web Order'),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        '${o.customerName} • ${o.items.map((i) => '${i.qty}x ${i.name}').take(2).join(', ')}',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: PosText.body(
                                                            11.5,
                                                            color:
                                                                PosColors.body),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      '₹${o.totalAmount.toStringAsFixed(0)}',
                                                      style: PosText.body(13,
                                                          color: PosColors
                                                              .sidebarDeep,
                                                          weight:
                                                              FontWeight.w800),
                                                    ),
                                                    Text(
                                                      'Open in Cart →',
                                                      style: PosText.body(10,
                                                          color:
                                                              PosColors.emerald,
                                                          weight:
                                                              FontWeight.w700),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  const SizedBox(height: 12),
                                  // Section 2: Inventory Alerts
                                  Text('INVENTORY ALERTS',
                                      style: PosText.body(10.5,
                                          color: PosColors.dangerText,
                                          weight: FontWeight.w800,
                                          letterSpacing: 1.1)),
                                  const SizedBox(height: 8),
                                  if (stockAlerts.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: PosColors.successBg
                                            .withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'All inventory levels are healthy.',
                                        style: PosText.body(12,
                                            color: PosColors.successText,
                                            weight: FontWeight.w600),
                                      ),
                                    )
                                  else
                                    for (final item in stockAlerts.take(8))
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: InkWell(
                                          onTap: () {
                                            Navigator.of(ctx).pop();
                                            _goTo(6);
                                          },
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: item.stockStatus ==
                                                      'Out of Stock'
                                                  ? PosColors.dangerBg
                                                      .withValues(alpha: 0.65)
                                                  : PosColors.warningBg
                                                      .withValues(alpha: 0.65),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: PosColors.border),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.warning_amber_rounded,
                                                  size: 18,
                                                  color: item.stockStatus ==
                                                          'Out of Stock'
                                                      ? PosColors.dangerText
                                                      : PosColors.warningText,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(item.name,
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: PosText.body(
                                                              12.5,
                                                              color:
                                                                  PosColors.ink,
                                                              weight: FontWeight
                                                                  .w700)),
                                                      Text(
                                                        '${item.quantity.toStringAsFixed(0)} ${item.unit} left • Reorder at ${item.reorderLevel.toStringAsFixed(0)} ${item.unit}',
                                                        style: PosText.body(11,
                                                            color:
                                                                PosColors.body),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                PosStatusBadge(
                                                    label: item.stockStatus),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 980;
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: PosColors.canvas,
          drawer: isCompact
              ? Drawer(
                  width: 256,
                  backgroundColor: PosColors.sidebarDeep,
                  child: _buildSidebar(c, inDrawer: true),
                )
              : null,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isCompact)
                SizedBox(width: 244, child: _buildSidebar(c, inDrawer: false)),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Real watercolor Washi paper, top-right sakura & faint bottom torii/waves background
                    Container(color: PosColors.canvas),
                    Image.asset(
                      _washiCanvasAsset,
                      fit: BoxFit.cover,
                      alignment: Alignment.topRight,
                      errorBuilder: (_, _, _) =>
                          Container(color: PosColors.canvas),
                    ),
                    Column(
                      children: [
                        _buildTopHeader(c, isCompact),
                        if (c.session?.needsSecuritySqlSetup == true)
                          _banner(
                            bg: PosColors.warningBg,
                            fg: PosColors.warningText,
                            icon: Icons.security_update_warning_rounded,
                            text:
                                'Run the latest supabase/pos_schema_and_rls.sql in SQL Editor to activate Customers, Printers, Staff & Wi-Fi/GPS security.',
                          ),
                        if (c.showDefaultPasswordTip)
                          _banner(
                            bg: PosColors.infoBg,
                            fg: PosColors.infoText,
                            icon: Icons.key_rounded,
                            text:
                                'Using the default 1-time Admin password. Keep it or change it anytime in Settings.',
                            actionLabel: 'Change Password',
                            onAction: () =>
                                _goTo(9, settingsSection: 'General'),
                            onDismiss: c.dismissDefaultPasswordTip,
                          ),
                        if (c.errorMessage != null)
                          _banner(
                            bg: PosColors.dangerBg,
                            fg: PosColors.dangerText,
                            icon: Icons.warning_amber_rounded,
                            text: c.errorMessage!,
                            actionLabel: 'Retry',
                            onAction: c.loadAll,
                          ),
                        Expanded(child: _buildActiveScreen()),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar(PosController c, {required bool inDrawer}) {
    final activeKdsCount = c.orders
        .where((o) =>
            o.status == 'pending' ||
            o.status == 'preparing' ||
            o.status == 'ready')
        .length;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Real illustrated deep Japanese pine-teal + top-left sakura + bottom gold Seigaiha sidebar artwork
        Container(color: PosColors.sidebarDeep),
        Image.asset(
          _sidebarBgAsset,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) => const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [PosColors.sidebarDeep, PosColors.sidebar],
              ),
            ),
          ),
        ),
        // Subtle legibility veil keeping sakura & gold waves vivid while ensuring white text pops
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0.0, 0.24, 0.78, 1.0],
              colors: [
                PosColors.sidebarDeep.withValues(alpha: 0.16),
                PosColors.sidebarDeep.withValues(alpha: 0.34),
                PosColors.sidebarDeep.withValues(alpha: 0.32),
                PosColors.sidebarDeep.withValues(alpha: 0.56),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Centered Circular Logo + Serif Name + Pill Sub-label
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                child: InkWell(
                  onTap: () {
                    _goTo(0);
                    if (inDrawer) Navigator.of(context).pop();
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Column(
                    children: [
                      PosBrandLogo(
                        size: 74,
                        logoUrl: c.settings.logoUrl,
                        radius: 37,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        c.profile.brandName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosText.display(19,
                            color: Colors.white, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: PosColors.goldLight.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Text(
                          'RESTAURANT POS',
                          style: PosText.body(
                            8.5,
                            color: PosColors.goldLight,
                            weight: FontWeight.w700,
                            letterSpacing: 1.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Navigation List with exact translucent teal-glass active pill from mockup
              Expanded(
                child: ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  itemCount: _navItems.length,
                  itemBuilder: (_, idx) {
                    final item = _navItems[idx];
                    final active = _selectedIndex == idx;
                    final showKdsDot = idx == 4 && activeKdsCount > 0;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: InkWell(
                        onTap: () {
                          _goTo(idx);
                          if (inDrawer) Navigator.of(context).pop();
                        },
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 9),
                          decoration: BoxDecoration(
                            gradient: active
                                ? LinearGradient(
                                    colors: [
                                      const Color(0xFF1F8A80)
                                          .withValues(alpha: 0.92),
                                      const Color(0xFF0E645D)
                                          .withValues(alpha: 0.72),
                                    ],
                                  )
                                : null,
                            borderRadius: BorderRadius.circular(11),
                            border: active
                                ? Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  )
                                : null,
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.22),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            children: [
                              if (active) ...[
                                Container(
                                  width: 3,
                                  height: 16,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: PosColors.goldLight,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ],
                              Icon(
                                item.icon,
                                size: 17,
                                color: active
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.8),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PosText.body(
                                    12.5,
                                    color: active
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.88),
                                    weight: active
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (showKdsDot)
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: PosColors.dangerText,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: active
                                      ? Colors.white.withValues(alpha: 0.9)
                                      : Colors.white.withValues(alpha: 0.35),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Bottom User Profile + Sign Out
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.18),
                  border: Border(
                    top:
                        BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: PosColors.gold,
                      child: Text(
                        (c.session?.displayName ?? 'A')[0].toUpperCase(),
                        style: const TextStyle(
                          color: PosColors.sidebarDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.session?.displayName ?? 'Admin',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(12.5,
                                color: Colors.white, weight: FontWeight.w700),
                          ),
                          Text(
                            c.isAdmin
                                ? 'Admin • Unrestricted'
                                : (c.session?.jobTitle ?? 'Staff'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(10,
                                color: Colors.white.withValues(alpha: 0.72)),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sign Out',
                      onPressed: c.signOut,
                      icon: Icon(
                        Icons.logout_rounded,
                        size: 18,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTopHeader(PosController c, bool isCompact) {
    final activeNav = _navItems[_selectedIndex];
    final isDashboard = _selectedIndex == 0;
    final showSearch = MediaQuery.sizeOf(context).width >= 760;

    return Padding(
      padding:
          EdgeInsets.fromLTRB(isCompact ? 12 : 24, 14, isCompact ? 12 : 24, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isCompact)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Builder(
                builder: (ctx) => IconButton(
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                  icon: const Icon(Icons.menu_rounded, color: PosColors.ink),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isDashboard
                      ? '${_greeting()}, ${c.session?.displayName ?? 'Admin'}'
                      : (_selectedIndex == 1
                          ? (_showPosTablesView ? 'Tables' : 'POS Billing')
                          : (_selectedIndex == 8
                              ? 'Staff & Roles'
                              : activeNav.label)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.display(isCompact ? 24 : 30,
                      color: PosColors.sidebarDeep, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isDashboard
                            ? "Here's what's happening at ${c.profile.brandName} today."
                            : (_selectedIndex == 1 && _showPosTablesView
                                ? 'Floor overview • Live seating & reservations'
                                : activeNav.subtitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosText.body(12, color: PosColors.body),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 18,
                      height: 3,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [PosColors.gold, PosColors.goldLight],
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // On POS page: Tables button placed right beside the Search Bar
              if (_selectedIndex == 1) ...[
                InkWell(
                  onTap: () =>
                      setState(() => _showPosTablesView = !_showPosTablesView),
                  borderRadius: BorderRadius.circular(11),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 9),
                    decoration: BoxDecoration(
                      color: _showPosTablesView
                          ? PosColors.sidebarDeep
                          : PosColors.surface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: _showPosTablesView
                            ? PosColors.sidebarDeep
                            : PosColors.tealBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _showPosTablesView
                              ? Icons.point_of_sale_outlined
                              : Icons.table_chart_outlined,
                          size: 16,
                          color: _showPosTablesView
                              ? Colors.white
                              : PosColors.emerald,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _showPosTablesView ? 'POS Billing' : 'Tables',
                          style: PosText.body(
                            12,
                            color: _showPosTablesView
                                ? Colors.white
                                : PosColors.sidebarDeep,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (showSearch)
                SizedBox(
                  width: _selectedIndex == 1 ? 220 : 260,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: PosText.body(12.5, color: PosColors.ink),
                    decoration: InputDecoration(
                      hintText: 'Search items, orders, tables...',
                      hintStyle: PosText.body(12, color: PosColors.muted),
                      prefixIcon: const Icon(Icons.search_rounded,
                          size: 17, color: PosColors.muted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 15),
                            )
                          : Container(
                              margin: const EdgeInsets.all(6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: PosColors.surfaceWarm,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: PosColors.border),
                              ),
                              child: Text('⌘ K',
                                  style: PosText.body(10,
                                      color: PosColors.muted,
                                      weight: FontWeight.w600)),
                            ),
                      filled: true,
                      fillColor: PosColors.surface.withValues(alpha: 0.92),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                        borderSide: const BorderSide(color: PosColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                        borderSide: const BorderSide(color: PosColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(11),
                        borderSide: const BorderSide(color: PosColors.emerald),
                      ),
                    ),
                  ),
                ),
              if (!isCompact) ...[
                const SizedBox(width: 10),
                Tooltip(
                  message: c.hasDateFilter
                      ? 'Showing data for ${_formattedDateShort(c.selectedDate!)} (tap to change date)'
                      : 'Tap to open calendar and filter data by date',
                  child: InkWell(
                    onTap: () => _openCalendarPicker(c),
                    borderRadius: BorderRadius.circular(11),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: c.hasDateFilter
                            ? PosColors.tealSoft
                            : PosColors.surface.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: c.hasDateFilter
                              ? PosColors.emerald
                              : PosColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.calendar_today_outlined,
                              size: 14, color: PosColors.emerald),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formattedDateShort(c.selectedDate ?? _now),
                                style: PosText.body(11,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700),
                              ),
                              Text(
                                c.hasDateFilter
                                    ? 'Filtered Date • Tap to change'
                                    : '${_formattedClock(_now)} • ${_servicePeriod()}',
                                style: PosText.body(
                                  9.5,
                                  color: c.hasDateFilter
                                      ? PosColors.emerald
                                      : PosColors.muted,
                                  weight: c.hasDateFilter
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                          if (c.hasDateFilter) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: c.clearSelectedDate,
                              borderRadius: BorderRadius.circular(999),
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(Icons.close_rounded,
                                    size: 14, color: PosColors.emerald),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    tooltip: 'Notifications (Online Orders & Inventory Alerts)',
                    onPressed: () => _showNotificationsPanel(c),
                    icon: const Icon(Icons.notifications_none_rounded,
                        size: 20, color: PosColors.ink),
                  ),
                  if (c.totalNotificationCount > 0)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          constraints:
                              const BoxConstraints(minWidth: 16, minHeight: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: PosColors.dangerText,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            c.totalNotificationCount > 99
                                ? '99+'
                                : '${c.totalNotificationCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: 'Sync live data',
                onPressed: c.loadAll,
                icon: c.isSyncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: PosColors.emerald),
                      )
                    : const Icon(Icons.sync_rounded,
                        size: 19, color: PosColors.body),
              ),
              if (!isCompact) ...[
                const SizedBox(width: 6),
                PopupMenuButton<String>(
                  tooltip: 'Account menu',
                  offset: const Offset(0, 46),
                  color: PosColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: PosColors.border),
                  ),
                  onSelected: (action) {
                    if (action == 'staff') {
                      _goTo(8);
                    } else if (action == 'settings') {
                      _goTo(9);
                    } else if (action == 'signout') {
                      c.signOut();
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.session?.displayName ?? 'Admin',
                            style: PosText.body(13,
                                color: PosColors.ink, weight: FontWeight.w700),
                          ),
                          Text(
                            c.session?.email ?? '',
                            style: PosText.body(11, color: PosColors.muted),
                          ),
                          if ((c.session?.verifiedBy ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                c.session!.verifiedBy,
                                style: PosText.body(10.5,
                                    color: PosColors.emerald,
                                    weight: FontWeight.w600),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'staff',
                      child: Row(
                        children: [
                          Icon(Icons.badge_outlined,
                              size: 17, color: PosColors.emerald),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text('Staff & Roles',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'settings',
                      child: Row(
                        children: [
                          Icon(Icons.settings_outlined,
                              size: 17, color: PosColors.emerald),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text('Account & Settings',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'signout',
                      child: Row(
                        children: [
                          Icon(Icons.logout_rounded,
                              size: 17, color: PosColors.dangerText),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text('Sign Out',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: PosColors.dangerText)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                    decoration: BoxDecoration(
                      color: PosColors.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: PosColors.sidebarDeep,
                          child: Text(
                            (c.session?.displayName ?? 'A')[0].toUpperCase(),
                            style: const TextStyle(
                              color: PosColors.goldLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.session?.displayName ?? 'Admin',
                              style: PosText.body(11.5,
                                  color: PosColors.ink,
                                  weight: FontWeight.w700),
                            ),
                            Text(
                              c.isAdmin
                                  ? 'Admin'
                                  : (c.session?.jobTitle ?? 'Staff'),
                              style: PosText.body(9.5, color: PosColors.muted),
                            ),
                          ],
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded,
                            size: 16, color: PosColors.body),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _banner({
    required Color bg,
    required Color fg,
    required IconData icon,
    required String text,
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onDismiss,
  }) =>
      Container(
        margin: const EdgeInsets.fromLTRB(24, 6, 24, 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: PosText.body(12, color: fg, weight: FontWeight.w500)),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel)),
            if (onDismiss != null)
              IconButton(
                tooltip: 'Dismiss',
                iconSize: 16,
                visualDensity: VisualDensity.compact,
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, color: fg),
              ),
          ],
        ),
      );

  Widget _buildActiveScreen() {
    final c = widget.controller;
    return switch (_selectedIndex) {
      0 => PosDashboardPage(
          controller: c,
          onNavigate: _goTo,
          onOpenTables: () => _goTo(1, showTables: true),
        ),
      1 => _showPosTablesView
          ? PosTablesPage(
              controller: c,
              onStartTableBill: (table) {
                c.setOrderType('Dine-In');
                c.setTableLabel(table);
                setState(() => _showPosTablesView = false);
              },
            )
          : PosBillingPage(controller: c, searchQuery: _searchQuery),
      2 => PosOrdersPage(
          controller: c,
          searchQuery: _searchQuery,
          onNewOrder: () => _goTo(1),
          onOpenCustomer: _openCustomerProfileFromOrder,
        ),
      3 => PosMenusPage(
          controller: c,
          searchQuery: _searchQuery,
          onViewPosTerminal: () => _goTo(1),
        ),
      4 => PosKdsPage(controller: c, searchQuery: _searchQuery),
      5 => PosCustomersPage(
          controller: c,
          searchQuery: _searchQuery,
          onNewOrderForCustomer: () => _goTo(1),
          openCustomerName: _openCustomerName,
          openCustomerPhone: _openCustomerPhone,
          openCustomerNonce: _openCustomerNonce,
        ),
      6 => PosInventoryPage(controller: c, searchQuery: _searchQuery),
      7 => PosReportsPage(controller: c),
      8 => PosStaffPage(
          controller: c,
          searchQuery: _searchQuery,
          onOpenSecuritySettings: () => _goTo(9, settingsSection: 'General'),
        ),
      _ => PosSettingsPage(
          controller: c,
          initialSection: _settingsInitialSection,
          onManageStaff: () => _goTo(8),
        ),
    };
  }
}
