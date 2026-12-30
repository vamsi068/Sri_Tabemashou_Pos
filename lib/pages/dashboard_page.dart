import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosDashboardPage extends StatefulWidget {
  const PosDashboardPage({
    super.key,
    required this.controller,
    required this.onNavigate,
    this.onOpenTables,
  });

  final PosController controller;
  final void Function(int tabIndex) onNavigate;
  final VoidCallback? onOpenTables;

  @override
  State<PosDashboardPage> createState() => _PosDashboardPageState();
}

class _PosDashboardPageState extends State<PosDashboardPage> {
  String _range = 'Week'; // Today | Week | Month

  List<PosOrder> get _validOrders => widget.controller.ordersForSelectedDate
      .where((o) => o.status != 'cancelled')
      .toList();

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _elapsedShort(DateTime dt) {
    final mins = DateTime.now().difference(dt).inMinutes.clamp(0, 999);
    if (mins < 1) return 'now';
    if (mins < 60) return '$mins min';
    return '${mins ~/ 60}h';
  }

  String _formatRs(double amount) {
    if (amount >= 100000) {
      return 'Rs. ${(amount / 100000).toStringAsFixed(1)}L';
    }
    final intVal = amount.round();
    final s = intVal.toString();
    if (s.length <= 3) return 'Rs. $s';
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final buf = StringBuffer();
    for (var i = 0; i < rest.length; i++) {
      if (i > 0 && (rest.length - i) % 2 == 0) buf.write(',');
      buf.write(rest[i]);
    }
    return 'Rs. $buf,$last3';
  }

  ({List<double> values, List<String> labels}) _buildChartSeries() {
    final now = DateTime.now();
    if (_range == 'Today') {
      final buckets = List<double>.filled(7, 0);
      const labels = ['9 AM', '11 AM', '1 PM', '3 PM', '5 PM', '7 PM', '9 PM'];
      final today =
          _validOrders.where((o) => _isSameDay(o.createdAt, now)).toList();
      final source = today.isNotEmpty ? today : _validOrders;
      for (final o in source) {
        final idx = ((o.createdAt.hour - 9) ~/ 2).clamp(0, 6);
        buckets[idx] += o.totalAmount;
      }
      return (values: buckets, labels: labels);
    }
    if (_range == 'Week') {
      final buckets = List<double>.filled(7, 0);
      const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      for (final o in _validOrders) {
        buckets[(o.createdAt.weekday - 1).clamp(0, 6)] += o.totalAmount;
      }
      return (values: buckets, labels: labels);
    }
    final buckets = List<double>.filled(4, 0);
    const labels = ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4'];
    for (final o in _validOrders) {
      final wk = ((o.createdAt.day - 1) ~/ 7).clamp(0, 3);
      buckets[wk] += o.totalAmount;
    }
    return (values: buckets, labels: labels);
  }

  List<({String name, String category, int sold, double revenue, String imageUrl})>
      _topDishes() {
    final counts = <String, int>{};
    final revenue = <String, double>{};
    for (final order in _validOrders) {
      for (final item in order.items) {
        counts[item.name] = (counts[item.name] ?? 0) + item.qty;
        revenue[item.name] = (revenue[item.name] ?? 0) + item.lineTotal;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(4).map((e) {
      final menu = widget.controller.menuItems
          .where((m) => m.name == e.key)
          .firstOrNull;
      return (
        name: e.key,
        category: menu?.category ?? 'Menu',
        sold: e.value,
        revenue: revenue[e.key] ?? 0,
        imageUrl: menu?.imageUrl ?? '',
      );
    }).toList();
  }

  List<({String label, double value, Color color})> _categorySlices() {
    final totals = <String, double>{};
    for (final o in _validOrders) {
      for (final item in o.items) {
        final menu = widget.controller.menuItems
            .where((m) => m.name == item.name)
            .firstOrNull;
        final cat = menu?.category ?? 'Menu';
        totals[cat] = (totals[cat] ?? 0) + item.lineTotal;
      }
    }
    const palette = [
      PosColors.emerald,
      PosColors.dangerText,
      PosColors.gold,
      PosColors.sakuraAccent,
      PosColors.sidebarDeep,
    ];
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (var i = 0; i < sorted.take(5).length; i++)
        (
          label: sorted[i].key,
          value: sorted[i].value,
          color: palette[i % palette.length],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final isNarrow = MediaQuery.sizeOf(context).width < 1080;
    final chart = _buildChartSeries();
    final catSlices = _categorySlices();
    final topDishes = _topDishes();

    final activeOrders = c.orders
        .where((o) =>
            o.status == 'pending' ||
            o.status == 'preparing' ||
            o.status == 'ready' ||
            o.status == 'served')
        .toList();
    final kdsPreparing =
        c.orders.where((o) => o.status == 'preparing').length;
    final kdsActive = c.orders
        .where((o) =>
            o.status == 'pending' ||
            o.status == 'preparing' ||
            o.status == 'ready')
        .length;

    final totalTables = c.tables.length;
    final freeTables = c.tables.where((t) => t.isFree).length;
    final occupiedTables = totalTables - freeTables;
    final tableRatio =
        totalTables > 0 ? (occupiedTables / totalTables).clamp(0.0, 1.0) : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: 4 Signature KPI Cards (matching reference mockup)
          LayoutBuilder(builder: (context, box) {
            final cols =
                box.maxWidth < 640 ? 1 : (box.maxWidth < 1080 ? 2 : 4);
            final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: cardW,
                  child: _kpiSparkCard(
                    icon: Icons.currency_rupee_rounded,
                    iconBg: PosColors.emerald,
                    iconFg: Colors.white,
                    label: "Today's Sales",
                    value: _formatRs(c.totalSales),
                    subLabel: '${c.webOrders.length} web • live sync',
                    subColor: PosColors.successText,
                    sparkValues: chart.values,
                    sparkColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _kpiSparkCard(
                    icon: Icons.spa_rounded,
                    iconBg: PosColors.sakuraBg,
                    iconFg: PosColors.sakuraAccent,
                    label: 'Total Orders',
                    value: '${c.orders.length}',
                    subLabel: '${c.newOrderCount} new • ${activeOrders.length} live',
                    subColor: PosColors.dangerText,
                    sparkValues: chart.values,
                    sparkColor: PosColors.sakuraAccent,
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _kpiProgressCard(
                    icon: Icons.table_restaurant_rounded,
                    iconBg: PosColors.warningBg,
                    iconFg: PosColors.goldDark,
                    label: 'Dine-In Tables',
                    value: '$occupiedTables / $totalTables',
                    subLabel: '$freeTables tables available',
                    progress: tableRatio,
                  ),
                ),
                SizedBox(
                  width: cardW,
                  child: _kpiKitchenCard(
                    activeCount: kdsActive,
                    preparingCount: kdsPreparing,
                    readyCount:
                        c.orders.where((o) => o.status == 'ready').length,
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),

          // Row 2: Sales Overview (Left 7) + Sales by Category Donut (Right 4)
          if (isNarrow) ...[
            _salesOverviewCard(chart),
            const SizedBox(height: 16),
            _salesByCategoryCard(catSlices),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _salesOverviewCard(chart)),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _salesByCategoryCard(catSlices)),
              ],
            ),
          const SizedBox(height: 16),

          // Row 3: Live Orders + Tables 3x3 Floor Grid + Top Items
          if (isNarrow) ...[
            _liveOrdersCard(activeOrders),
            const SizedBox(height: 16),
            _tablesMiniGridCard(c.tables),
            const SizedBox(height: 16),
            _topItemsCard(topDishes),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: _liveOrdersCard(activeOrders)),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _tablesMiniGridCard(c.tables)),
                const SizedBox(width: 16),
                Expanded(flex: 4, child: _topItemsCard(topDishes)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _kpiSparkCard({
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String label,
    required String value,
    required String subLabel,
    required Color subColor,
    required List<double> sparkValues,
    required Color sparkColor,
  }) =>
      PosCard(
        padding: const EdgeInsets.all(16),
        radius: 16,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconBg,
              ),
              child: Icon(icon, size: 22, color: iconFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: PosText.body(11.5,
                          color: PosColors.body, weight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.display(22,
                          color: PosColors.ink, weight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(10.5,
                          color: subColor, weight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 18,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _MiniSparklinePainter(
                        values: sparkValues,
                        color: sparkColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _kpiProgressCard({
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required String label,
    required String value,
    required String subLabel,
    required double progress,
  }) =>
      PosCard(
        padding: const EdgeInsets.all(16),
        radius: 16,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: iconBg),
              child: Icon(icon, size: 22, color: iconFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: PosText.body(11.5,
                          color: PosColors.body, weight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: PosText.display(22,
                          color: PosColors.ink, weight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(11, color: PosColors.muted)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: PosColors.borderLight,
                      color: PosColors.emerald,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _kpiKitchenCard({
    required int activeCount,
    required int preparingCount,
    required int readyCount,
  }) =>
      PosCard(
        padding: const EdgeInsets.all(16),
        radius: 16,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFEDE8F8),
              ),
              child: const Icon(Icons.soup_kitchen_outlined,
                  size: 22, color: PosColors.emerald),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kitchen Orders',
                      style: PosText.body(11.5,
                          color: PosColors.body, weight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text('$activeCount',
                      style: PosText.display(22,
                          color: PosColors.ink, weight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text('$readyCount ready to serve',
                      style: PosText.body(11, color: PosColors.muted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: PosColors.warningText,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('$preparingCount preparing',
                          style: PosText.body(11,
                              color: PosColors.body, weight: FontWeight.w600)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _salesOverviewCard(
          ({List<double> values, List<String> labels}) chart) =>
      PosCard(
        padding: const EdgeInsets.all(18),
        radius: 16,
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
                      Text('Sales Overview',
                          style: PosText.display(18, color: PosColors.ink)),
                      Text(
                        'Revenue • ${_range == 'Today' ? 'Today' : (_range == 'Week' ? 'This Week' : 'This Month')}',
                        style: PosText.body(11.5, color: PosColors.muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: PosColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: PosColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['Today', 'Week', 'Month'].map((r) {
                      final sel = _range == r;
                      return InkWell(
                        onTap: () => setState(() => _range = r),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 5),
                          decoration: BoxDecoration(
                            color: sel ? PosColors.tealSoft : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: sel
                                ? Border.all(color: PosColors.tealBorder)
                                : null,
                          ),
                          child: Text(
                            r,
                            style: PosText.body(
                              11.5,
                              color: sel ? PosColors.emerald : PosColors.body,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (chart.values.every((v) => v == 0))
              SizedBox(
                height: 210,
                child: Center(
                  child: Text(
                    'No orders recorded for this period yet.\nLive orders will plot automatically here.',
                    textAlign: TextAlign.center,
                    style: PosText.body(12.5, color: PosColors.muted),
                  ),
                ),
              )
            else
              PosAreaChart(
                values: chart.values,
                labels: chart.labels,
                height: 210,
              ),
          ],
        ),
      );

  Widget _salesByCategoryCard(
      List<({String label, double value, Color color})> slices) {
    final total = slices.fold<double>(0, (s, e) => s + e.value);
    return PosCard(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sales by Category',
              style: PosText.display(18, color: PosColors.ink)),
          const SizedBox(height: 18),
          if (slices.isEmpty)
            SizedBox(
              height: 196,
              child: Center(
                child: Text(
                  'Category breakdown updates automatically as orders arrive.',
                  textAlign: TextAlign.center,
                  style: PosText.body(12.5, color: PosColors.muted),
                ),
              ),
            )
          else
            Row(
              children: [
                PosDonutChart(
                  slices: slices,
                  centerTitle: _formatRs(total),
                  centerSubtitle: 'Total',
                  size: 160,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: slices.map((s) {
                      final pct =
                          total > 0 ? ((s.value / total) * 100).round() : 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle, color: s.color),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                s.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(12,
                                    color: PosColors.ink,
                                    weight: FontWeight.w500),
                              ),
                            ),
                            Text('$pct%',
                                style: PosText.body(12.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _liveOrdersCard(List<PosOrder> activeOrders) => PosCard(
        padding: const EdgeInsets.all(18),
        radius: 16,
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
                      Text('Live Orders',
                          style: PosText.display(17, color: PosColors.ink)),
                      Text('Ongoing orders in real time',
                          style: PosText.body(11, color: PosColors.muted)),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => widget.onNavigate(2),
                  child: const Text('View All >',
                      style: TextStyle(
                          color: PosColors.emerald,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (activeOrders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42),
                child: Center(
                  child: Text('No active orders right now.',
                      style: PosText.body(12.5, color: PosColors.muted)),
                ),
              )
            else
              for (final o in activeOrders.take(4))
                InkWell(
                  onTap: () => widget.onNavigate(2),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(
                      border: Border(
                          bottom: BorderSide(color: PosColors.borderLight)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${o.orderNumber}  •  ${o.totalItemCount} items',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(12.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700),
                              ),
                              Text(
                                '${o.customerName} • ${o.tableLabel.isNotEmpty ? 'T-${o.tableLabel}' : (o.isWebOrder ? 'Web' : o.orderType)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(11, color: PosColors.muted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(_elapsedShort(o.createdAt),
                            style: PosText.body(11, color: PosColors.muted)),
                        const SizedBox(width: 8),
                        PosStatusBadge(label: o.displayStatus),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      );

  Widget _tablesMiniGridCard(List<PosTableModel> tables) {
    final slice = tables.take(9).toList();
    return PosCard(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('Tables',
                    style: PosText.display(17, color: PosColors.ink)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () =>
                    widget.onOpenTables != null
                        ? widget.onOpenTables!()
                        : widget.onNavigate(1),
                child: const Text('View All >',
                    style: TextStyle(
                        color: PosColors.emerald,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (slice.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: Center(
                child: Text('No tables loaded yet.',
                    style: PosText.body(12.5, color: PosColors.muted)),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: slice.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.55,
              ),
              itemBuilder: (_, idx) {
                final t = slice[idx];
                final st = t.normalizedStatus;
                final isOccupied = st == 'Occupied' || st == 'Billed';
                final isReserved = st == 'Reserved';
                final label =
                    t.label.startsWith('T') ? t.label : 'T-${t.label.padLeft(2, '0')}';

                return InkWell(
                  onTap: () =>
                      widget.onOpenTables != null
                          ? widget.onOpenTables!()
                          : widget.onNavigate(1),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isOccupied
                          ? PosColors.emerald
                          : (isReserved
                              ? PosColors.warningBg.withValues(alpha: 0.7)
                              : PosColors.surface),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isOccupied
                            ? PosColors.sidebarDeep
                            : PosColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(
                                  12,
                                  color: isOccupied
                                      ? Colors.white
                                      : PosColors.ink,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isOccupied
                                    ? PosColors.dangerText
                                    : (isReserved
                                        ? PosColors.warningText
                                        : PosColors.successText),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          isOccupied
                              ? 'Occupied${t.guestCount > 0 ? ' • ${t.guestCount}G' : ''}'
                              : (isReserved ? 'Reserved' : 'Available'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(
                            9.5,
                            color: isOccupied
                                ? Colors.white.withValues(alpha: 0.85)
                                : PosColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _topItemsCard(
    List<({String name, String category, int sold, double revenue, String imageUrl})>
        dishes,
  ) {
    final maxRev = dishes.isEmpty
        ? 1.0
        : dishes
            .map((d) => d.revenue)
            .reduce((a, b) => a > b ? a : b)
            .clamp(1.0, double.infinity);

    return PosCard(
      padding: const EdgeInsets.all(18),
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('Top Items',
                    style: PosText.display(17, color: PosColors.ink)),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => widget.onNavigate(3),
                child: const Text('View All >',
                    style: TextStyle(
                        color: PosColors.emerald,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (dishes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: Center(
                child: Text('Top sellers populate from live orders.',
                    style: PosText.body(12.5, color: PosColors.muted)),
              ),
            )
          else
            for (var i = 0; i < dishes.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0
                            ? PosColors.warningBg
                            : PosColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: i == 0 ? PosColors.gold : PosColors.border,
                        ),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: PosText.body(
                          11,
                          color: i == 0 ? PosColors.goldDark : PosColors.body,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PosDishThumb(
                        url: dishes[i].imageUrl,
                        width: 38,
                        height: 38,
                        radius: 9),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            dishes[i].name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(12.5,
                                color: PosColors.ink, weight: FontWeight.w600),
                          ),
                          Text(
                            '${dishes[i].sold} sold • ${_formatRs(dishes[i].revenue)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(10.5, color: PosColors.muted),
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (dishes[i].revenue / maxRev)
                                  .clamp(0.1, 1.0),
                              minHeight: 4,
                              backgroundColor: PosColors.borderLight,
                              color: PosColors.emerald,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  const _MiniSparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final maxV = values.reduce(math.max);
    if (maxV <= 0) {
      canvas.drawLine(
        Offset(0, size.height - 2),
        Offset(size.width, size.height - 2),
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..strokeWidth = 1.5,
      );
      return;
    }

    final path = Path();
    final step = size.width / (values.length - 1);
    for (var i = 0; i < values.length; i++) {
      final x = i * step;
      final y = size.height - (values[i] / maxV * (size.height - 3)) - 1.5;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()..color = color.withValues(alpha: 0.14),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
