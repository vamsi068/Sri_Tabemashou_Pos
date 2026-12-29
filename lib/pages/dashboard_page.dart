import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosDashboardPage extends StatelessWidget {
  const PosDashboardPage({
    super.key,
    required this.controller,
    required this.onNavigate,
  });

  final PosController controller;
  final void Function(int tabIndex) onNavigate;

  String _formatTime(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  List<({String name, String category, int sold, double revenue, String imageUrl})> _topDishes() {
    final counts = <String, int>{};
    final revenue = <String, double>{};
    for (final order in controller.orders) {
      if (order.status == 'cancelled') continue;
      for (final item in order.items) {
        counts[item.name] = (counts[item.name] ?? 0) + item.qty;
        revenue[item.name] = (revenue[item.name] ?? 0) + item.lineTotal;
      }
    }

    if (counts.isEmpty) {
      return controller.menuItems.take(4).map((m) => (
            name: m.name,
            category: m.category,
            sold: 0,
            revenue: m.price,
            imageUrl: m.imageUrl,
          )).toList();
    }

    final sorted = counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(4).map((e) {
      final menu = controller.menuItems.where((m) => m.name == e.key).firstOrNull;
      return (
        name: e.key,
        category: menu?.category ?? 'Menu',
        sold: e.value,
        revenue: revenue[e.key] ?? 0,
        imageUrl: menu?.imageUrl ?? '',
      );
    }).toList();
  }

  List<double> _salesCurve() {
    final buckets = List<double>.filled(7, 0);
    for (final o in controller.orders) {
      if (o.status == 'cancelled') continue;
      buckets[(o.createdAt.weekday - 1).clamp(0, 6)] += o.totalAmount;
    }
    if (buckets.every((v) => v == 0)) {
      return const [1800, 3200, 2900, 4600, 5200, 7400, 6100];
    }
    return buckets;
  }

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 1080;
    final topDishes = _topDishes();
    final recentOrders = controller.orders.take(6).toList();
    final tables = controller.tables.take(6).toList();
    final availableTables = controller.tables.where((t) => t.status == 'Available').length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth < 720 ? 1 : (c.maxWidth < 1100 ? 2 : 4);
            final cardW = (c.maxWidth - (cols - 1) * 16) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: cardW,
                  child: PosKpiCard(
                    icon: Icons.currency_rupee_rounded,
                    label: "Total Sales",
                    value: '₹${controller.totalSales.toStringAsFixed(0)}',
                    subtext: 'Live across Web & POS',
                    badgeText: '${controller.webOrders.length} Web',
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: PosKpiCard(
                    icon: Icons.receipt_long_rounded,
                    label: 'Orders Live',
                    value: '${controller.orders.length}',
                    subtext: '${controller.newOrderCount} pending in kitchen',
                    badgeText: controller.newOrderCount > 0 ? '${controller.newOrderCount} New' : 'All clear',
                    badgePositive: controller.newOrderCount == 0,
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: PosKpiCard(
                    icon: Icons.restaurant_rounded,
                    label: 'Avg. Order Value',
                    value: '₹${controller.avgOrderValue.toStringAsFixed(0)}',
                    subtext: '${controller.menuItems.length} live menu items',
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: PosKpiCard(
                    icon: Icons.star_outline_rounded,
                    label: 'Guest Rating',
                    value: controller.profile.guestRating.toStringAsFixed(1),
                    subtext: 'Sri Tabemashou • ${controller.profile.city}',
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 20),
          if (isNarrow) ...[
            _buildSalesCard(),
            const SizedBox(height: 16),
            _buildTopDishesCard(topDishes),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _buildSalesCard()),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: _buildTopDishesCard(topDishes)),
              ],
            ),
          const SizedBox(height: 20),
          if (isNarrow) ...[
            _buildRecentOrdersCard(recentOrders),
            const SizedBox(height: 16),
            _buildTableStatusCard(tables, availableTables),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _buildRecentOrdersCard(recentOrders)),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: _buildTableStatusCard(tables, availableTables)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSalesCard() => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sales Overview', style: PosText.display(20, color: PosColors.emerald)),
                      Text('Revenue performance • Live from Supabase orders', style: PosText.body(12, color: PosColors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: controller.loadAll,
                  icon: const Icon(Icons.sync_rounded, size: 15, color: PosColors.emerald),
                  label: const Text('Sync Now'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.emerald,
                    side: const BorderSide(color: PosColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            PosAreaChart(
              values: _salesCurve(),
              labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
              height: 215,
            ),
          ],
        ),
      );

  Widget _buildTopDishesCard(
    List<({String name, String category, int sold, double revenue, String imageUrl})> dishes,
  ) {
    final maxRev = dishes.isEmpty
        ? 1.0
        : dishes.map((d) => d.revenue).reduce((a, b) => a > b ? a : b).clamp(1.0, double.infinity);

    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Top Dishes', style: PosText.display(20, color: PosColors.emerald)),
                    Text('Most ordered across Web & POS', style: PosText.body(12, color: PosColors.muted)),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => onNavigate(2),
                child: const Text('Manage Menus →', style: TextStyle(color: PosColors.goldDark)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (dishes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(child: Text('Add menu items to see top dishes.', style: PosText.body(13, color: PosColors.muted))),
            )
          else
            for (final d in dishes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    PosDishThumb(url: d.imageUrl, width: 42, height: 42, radius: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w600)),
                          Text('${d.category} • ${d.sold} sold', style: PosText.body(11, color: PosColors.muted)),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (d.revenue / maxRev).clamp(0.08, 1.0),
                              minHeight: 5,
                              backgroundColor: PosColors.borderLight,
                              color: PosColors.gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('₹${d.revenue.toStringAsFixed(0)}', style: PosText.body(13.5, color: PosColors.emerald, weight: FontWeight.w700)),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildRecentOrdersCard(List<PosOrder> orders) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recent Orders', style: PosText.display(20, color: PosColors.emerald)),
                      Text('Live customer orders from Web Storefront & POS floor', style: PosText.body(12, color: PosColors.muted)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => onNavigate(5),
                  child: const Text('View All Orders →', style: TextStyle(color: PosColors.goldDark)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    'No orders yet. Customer orders placed on the Web Storefront will appear right here!',
                    style: PosText.body(13, color: PosColors.muted),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 36,
                  dataRowMinHeight: 48,
                  dataRowMaxHeight: 56,
                  columnSpacing: 22,
                  columns: const [
                    DataColumn(label: Text('ORDER ID', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                    DataColumn(label: Text('CUSTOMER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                    DataColumn(label: Text('TYPE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                    DataColumn(label: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                    DataColumn(label: Text('TOTAL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                    DataColumn(label: Text('TIME', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                  ],
                  rows: orders.map((o) {
                    return DataRow(cells: [
                      DataCell(Text(o.orderNumber, style: PosText.body(12.5, color: PosColors.emerald, weight: FontWeight.w700))),
                      DataCell(Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.customerName, style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
                          Text(o.customerPhone, style: PosText.body(11, color: PosColors.muted)),
                        ],
                      )),
                      DataCell(PosStatusBadge(label: o.isWebOrder ? 'Web Order' : (o.tableLabel.isNotEmpty ? o.tableLabel : o.orderType))),
                      DataCell(PosStatusBadge(label: o.displayStatus)),
                      DataCell(Text('₹${o.totalAmount.toStringAsFixed(0)}', style: PosText.body(13, color: PosColors.emerald, weight: FontWeight.w700))),
                      DataCell(Text(_formatTime(o.createdAt), style: PosText.body(12, color: PosColors.muted))),
                    ]);
                  }).toList(),
                ),
              ),
          ],
        ),
      );

  Widget _buildTableStatusCard(List<PosTableModel> tables, int availableCount) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Table Status', style: PosText.display(20, color: PosColors.emerald)),
                      Text('Live floor overview', style: PosText.body(12, color: PosColors.muted)),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => onNavigate(3),
                  child: const Text('View Map →', style: TextStyle(color: PosColors.goldDark)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: tables.map((t) {
                final isAvail = t.status == 'Available';
                final isOcc = t.status == 'Occupied';
                return Container(
                  width: 96,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isAvail
                        ? PosColors.successBg.withValues(alpha: 0.65)
                        : (isOcc ? PosColors.dangerBg.withValues(alpha: 0.7) : PosColors.warningBg.withValues(alpha: 0.75)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PosColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.label, style: PosText.display(16, color: PosColors.emerald, weight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        t.status,
                        style: PosText.body(
                          10.5,
                          color: isAvail ? PosColors.successText : (isOcc ? PosColors.dangerText : PosColors.warningText),
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Text(
              '$availableCount of ${controller.tables.length} tables available',
              style: PosText.body(12, color: PosColors.muted, weight: FontWeight.w500),
            ),
          ],
        ),
      );
}
