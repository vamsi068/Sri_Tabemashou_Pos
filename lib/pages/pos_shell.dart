import 'package:flutter/material.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';
import 'billing_page.dart';
import 'dashboard_page.dart';
import 'inventory_page.dart';
import 'kds_page.dart';
import 'menus_page.dart';
import 'orders_page.dart';
import 'reports_page.dart';
import 'settings_page.dart';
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
  static const List<_NavItemDef> _navItems = [
    _NavItemDef('Dashboard', 'Welcome back to Sri Tabemashou POS', Icons.grid_view_rounded),
    _NavItemDef('Billing', 'POS Terminal • Ring up dine-in & takeaway orders', Icons.receipt_long_rounded),
    _NavItemDef('Menus', 'Live Menu Sync • Every dish publishes to Web Storefront', Icons.menu_book_rounded),
    _NavItemDef('Tables', 'Manage floor seating & table status', Icons.table_restaurant_rounded),
    _NavItemDef('KDS', 'Kitchen Display • Live Web & POS tickets', Icons.soup_kitchen_rounded),
    _NavItemDef('Orders', 'Manage live Web Storefront & POS guest orders', Icons.shopping_bag_outlined),
    _NavItemDef('Reports', 'Sales overview & kitchen analytics', Icons.bar_chart_rounded),
    _NavItemDef('Inventory', 'Manage stock, quantities & restock levels', Icons.inventory_2_outlined),
    _NavItemDef('Settings', 'Manage restaurant profile, GST & POS preferences', Icons.settings_outlined),
  ];

  int _selectedIndex = 0;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _goTo(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 980;
    final c = widget.controller;
    final activeNav = _navItems[_selectedIndex];

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: PosColors.canvas,
          drawer: isCompact ? Drawer(width: 248, child: _buildSidebar(inDrawer: true)) : null,
          body: Row(
            children: [
              if (!isCompact) SizedBox(width: 242, child: _buildSidebar(inDrawer: false)),
              Expanded(
                child: Column(
                  children: [
                    _buildTopBar(activeNav, isCompact),
                    if (c.session?.needsSecuritySqlSetup == true)
                      Container(
                        width: double.infinity,
                        color: PosColors.warningBg,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.security_update_warning_rounded, size: 16, color: PosColors.warningText),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Run the latest supabase/pos_schema_and_rls.sql in Supabase SQL Editor to enable Staff accounts & Restaurant Wi-Fi / GPS verification.',
                                style: PosText.body(12, color: PosColors.warningText, weight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (c.showDefaultPasswordTip)
                      Container(
                        width: double.infinity,
                        color: PosColors.infoBg,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                        child: Row(
                          children: [
                            const Icon(Icons.key_rounded, size: 16, color: PosColors.infoText),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Using the default 1-time Admin password. Keep it or change your password anytime in Settings.',
                                style: PosText.body(12, color: PosColors.infoText, weight: FontWeight.w500),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _goTo(8),
                              child: const Text('Change Password'),
                            ),
                            IconButton(
                              tooltip: 'Dismiss',
                              iconSize: 16,
                              visualDensity: VisualDensity.compact,
                              onPressed: c.dismissDefaultPasswordTip,
                              icon: const Icon(Icons.close_rounded, color: PosColors.infoText),
                            ),
                          ],
                        ),
                      ),
                    if (c.errorMessage != null)
                      Container(
                        width: double.infinity,
                        color: PosColors.dangerBg,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded, size: 16, color: PosColors.dangerText),
                            const SizedBox(width: 8),
                            Expanded(child: Text(c.errorMessage!, style: PosText.body(12, color: PosColors.dangerText))),
                            TextButton(onPressed: c.loadAll, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    Expanded(child: _buildActiveScreen()),
                    _buildBottomStatusBar(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar({required bool inDrawer}) {
    final c = widget.controller;
    return Container(
      color: PosColors.sidebarDeep,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
            child: Column(
              children: [
                const PosLotusMark(size: 46),
                const SizedBox(height: 6),
                Text(c.profile.brandName, style: PosText.display(17, color: Colors.white, weight: FontWeight.w600).copyWith(letterSpacing: 1.0), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: PosColors.gold.withValues(alpha: 0.55))),
                  child: Text('POS', style: PosText.body(10, color: PosColors.goldLight, weight: FontWeight.w700, letterSpacing: 3.0)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              itemCount: _navItems.length,
              itemBuilder: (_, idx) {
                final item = _navItems[idx];
                final active = _selectedIndex == idx;
                final badge = idx == 5 && c.newOrderCount > 0 ? c.newOrderCount : null;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: InkWell(
                    onTap: () {
                      _goTo(idx);
                      if (inDrawer) Navigator.of(context).pop();
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(color: active ? PosColors.canvas : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Icon(item.icon, size: 18, color: active ? PosColors.emerald : PosColors.goldLight.withValues(alpha: 0.85)),
                          const SizedBox(width: 12),
                          Expanded(child: Text(item.label, style: PosText.body(13.5, color: active ? PosColors.emerald : const Color(0xFFE6ECE7), weight: active ? FontWeight.w700 : FontWeight.w500))),
                          if (badge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(color: PosColors.gold, borderRadius: BorderRadius.circular(999)),
                              child: Text('$badge', style: PosText.body(10, color: PosColors.sidebarDeep, weight: FontWeight.w800)),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE6ECE7),
                side: BorderSide(color: PosColors.gold.withValues(alpha: 0.35)),
                minimumSize: const Size(double.infinity, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: c.signOut,
              icon: const Icon(Icons.logout_rounded, size: 16, color: PosColors.goldLight),
              label: const Text('Sign Out'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(_NavItemDef activeNav, bool isCompact) {
    final c = widget.controller;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 14 : 24, vertical: 12),
      decoration: const BoxDecoration(color: PosColors.surface, border: Border(bottom: BorderSide(color: PosColors.border))),
      child: Row(
        children: [
          if (isCompact)
            Builder(builder: (ctx) => IconButton(onPressed: () => Scaffold.of(ctx).openDrawer(), icon: const Icon(Icons.menu_rounded, color: PosColors.emerald))),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(activeNav.label, style: PosText.display(isCompact ? 22 : 28, color: PosColors.emerald)),
                Text(activeNav.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(11.5, color: PosColors.muted)),
              ],
            ),
          ),
          if (!isCompact)
            Expanded(
              flex: 3,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: PosText.body(13, color: PosColors.ink),
                decoration: InputDecoration(
                  hintText: 'Search orders, customers, dishes, SKU…',
                  hintStyle: PosText.body(12.5, color: PosColors.muted),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18, color: PosColors.muted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 16),
                        )
                      : null,
                  filled: true,
                  fillColor: PosColors.canvas,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: PosColors.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: const BorderSide(color: PosColors.border)),
                ),
              ),
            ),
          const SizedBox(width: 14),
          if (!isCompact)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: PosColors.canvas, borderRadius: BorderRadius.circular(999), border: Border.all(color: PosColors.border)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_outlined, size: 14, color: PosColors.goldDark),
                  const SizedBox(width: 5),
                  Text('${c.profile.city} | Est. ${c.profile.establishedYear}', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
                ],
              ),
            ),
          const SizedBox(width: 10),
          IconButton(
            tooltip: 'Sync live data from Supabase',
            onPressed: c.loadAll,
            icon: c.isSyncing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: PosColors.emerald))
                : const Icon(Icons.sync_rounded, color: PosColors.emerald),
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(tooltip: 'New Orders', onPressed: () => _goTo(5), icon: const Icon(Icons.notifications_none_rounded, color: PosColors.emerald)),
              if (c.newOrderCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: PosColors.dangerText, borderRadius: BorderRadius.circular(999)),
                    child: Text('${c.newOrderCount}', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
          if (!isCompact) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 17,
              backgroundColor: c.isAdmin ? PosColors.emerald : PosColors.goldDark,
              child: Text(
                (c.session?.displayName ?? 'A')[0].toUpperCase(),
                style: const TextStyle(color: PosColors.goldLight, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.session?.displayName ?? 'Admin', style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w700)),
                Text(
                  c.session?.verifiedBy.isNotEmpty == true
                      ? c.session!.verifiedBy
                      : (c.session?.roleLabel ?? 'Manager'),
                  style: PosText.body(10.5, color: c.isAdmin ? PosColors.emerald : PosColors.successText, weight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveScreen() {
    final c = widget.controller;
    return switch (_selectedIndex) {
      0 => PosDashboardPage(controller: c, onNavigate: _goTo),
      1 => PosBillingPage(controller: c, searchQuery: _searchQuery),
      2 => PosMenusPage(controller: c, searchQuery: _searchQuery),
      3 => PosTablesPage(
          controller: c,
          onStartTableBill: (table) {
            c.setOrderType('Dine-In');
            c.setTableLabel(table);
            _goTo(1);
          },
        ),
      4 => PosKdsPage(controller: c, searchQuery: _searchQuery),
      5 => PosOrdersPage(controller: c, searchQuery: _searchQuery),
      6 => PosReportsPage(controller: c),
      7 => PosInventoryPage(controller: c, searchQuery: _searchQuery),
      _ => PosSettingsPage(controller: c),
    };
  }

  Widget _buildBottomStatusBar() {
    final c = widget.controller;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: const BoxDecoration(color: PosColors.surface, border: Border(top: BorderSide(color: PosColors.border))),
      child: Wrap(
        spacing: 20,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${c.profile.openHours}  •  ${c.profile.address}', style: PosText.body(11, color: PosColors.muted)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: PosColors.successText)),
              const SizedBox(width: 6),
              Text('Sri Tabemashou POS v2.4.1  •  Supabase Live Sync', style: PosText.body(11, color: PosColors.emerald, weight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}
