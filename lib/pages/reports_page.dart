import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosReportsPage extends StatelessWidget {
  const PosReportsPage({super.key, required this.controller});

  final PosController controller;

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 1060;
    final categoryTotals = <String, double>{};
    final itemCounts = <String, int>{};
    final itemRevenue = <String, double>{};
    final hourlyBuckets = List<double>.filled(7, 0);

    for (final o in controller.orders) {
      if (o.status == 'cancelled') continue;
      hourlyBuckets[((o.createdAt.hour - 11) ~/ 2).clamp(0, 6)] += o.totalAmount;
      for (final item in o.items) {
        itemCounts[item.name] = (itemCounts[item.name] ?? 0) + item.qty;
        itemRevenue[item.name] = (itemRevenue[item.name] ?? 0) + item.lineTotal;
        final menu = controller.menuItems.where((m) => m.name == item.name).firstOrNull;
        final cat = menu?.category ?? 'Menu';
        categoryTotals[cat] = (categoryTotals[cat] ?? 0) + item.lineTotal;
      }
    }

    final palette = [PosColors.emerald, PosColors.gold, const Color(0xFF6FA07A), const Color(0xFFB97D4B)];
    final sortedCats = categoryTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topCategory = sortedCats.isNotEmpty ? sortedCats.first.key : 'All Dishes';
    final donutSlices = <({String label, double value, Color color})>[
      for (var i = 0; i < sortedCats.take(4).length; i++)
        (label: sortedCats[i].key, value: sortedCats[i].value, color: palette[i % palette.length]),
    ];

    final sortedItems = itemRevenue.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final inStock = controller.inventory.where((i) => i.stockStatus == 'In Stock').length;
    final lowStock = controller.inventory.where((i) => i.stockStatus == 'Low Stock' || i.stockStatus == 'Critical').length;
    final outStock = controller.inventory.where((i) => i.stockStatus == 'Out of Stock').length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth < 720 ? 1 : (c.maxWidth < 1100 ? 2 : 4);
            final w = (c.maxWidth - (cols - 1) * 16) / cols;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(width: w, child: PosKpiCard(icon: Icons.currency_rupee_rounded, label: 'Total Sales', value: '₹${controller.totalSales.toStringAsFixed(0)}', subtext: 'Web + POS Combined')),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.receipt_outlined, label: 'Total Orders', value: '${controller.orders.length}', subtext: '${controller.webOrders.length} from Web Storefront')),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.analytics_outlined, label: 'Avg. Bill', value: '₹${controller.avgOrderValue.toStringAsFixed(0)}', subtext: 'Per settled order')),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.workspace_premium_outlined, label: 'Top Category', value: topCategory, subtext: 'Leading revenue driver')),
              ],
            );
          }),
          const SizedBox(height: 18),
          if (isNarrow) ...[
            _hourlyCard(hourlyBuckets),
            const SizedBox(height: 16),
            _donutCard(donutSlices),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _hourlyCard(hourlyBuckets)),
                const SizedBox(width: 18),
                Expanded(flex: 4, child: _donutCard(donutSlices)),
              ],
            ),
          const SizedBox(height: 18),
          if (isNarrow) ...[
            _topItemsCard(sortedItems, itemCounts),
            const SizedBox(height: 16),
            _inventorySummaryCard(inStock, lowStock, outStock),
            const SizedBox(height: 16),
            _peakHoursCard(hourlyBuckets),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _topItemsCard(sortedItems, itemCounts)),
                const SizedBox(width: 16),
                Expanded(child: _inventorySummaryCard(inStock, lowStock, outStock)),
                const SizedBox(width: 16),
                Expanded(child: _peakHoursCard(hourlyBuckets)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _hourlyCard(List<double> hourly) {
    final values = hourly.every((v) => v == 0) ? const [1200.0, 2600.0, 3100.0, 2400.0, 5800.0, 4200.0, 2100.0] : hourly;
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hourly Sales', style: PosText.display(20, color: PosColors.emerald)),
          Text('Revenue distribution from 11 AM to 11 PM', style: PosText.body(12, color: PosColors.muted)),
          const SizedBox(height: 16),
          PosAreaChart(values: values, labels: const ['11 AM', '1 PM', '3 PM', '5 PM', '7 PM', '9 PM', '11 PM'], height: 210),
        ],
      ),
    );
  }

  Widget _donutCard(List<({String label, double value, Color color})> slices) {
    final effective = slices.isNotEmpty
        ? slices
        : const [
            (label: 'Burger & Pizza', value: 45.0, color: PosColors.emerald),
            (label: 'Indo-Chinese', value: 30.0, color: PosColors.gold),
            (label: 'Shakes & Drinks', value: 25.0, color: Color(0xFF6FA07A)),
          ];
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sales by Category', style: PosText.display(20, color: PosColors.emerald)),
          Text('Revenue share', style: PosText.body(12, color: PosColors.muted)),
          const SizedBox(height: 14),
          Center(child: PosDonutChart(slices: effective, centerTitle: '₹${controller.totalSales.toStringAsFixed(0)}', centerSubtitle: 'Total Sales')),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: effective.map((s) => Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: s.color)),
                  const SizedBox(width: 6),
                  Text(s.label, style: PosText.body(11.5, color: PosColors.ink, weight: FontWeight.w600)),
                ])).toList(),
          ),
        ],
      ),
    );
  }

  Widget _topItemsCard(List<MapEntry<String, double>> sorted, Map<String, int> counts) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Top Items', style: PosText.display(19, color: PosColors.emerald)),
            Text('Best sellers across Web & POS', style: PosText.body(12, color: PosColors.muted)),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Text('Orders will populate top-selling dishes automatically.', style: PosText.body(12.5, color: PosColors.muted))
            else
              for (var i = 0; i < sorted.take(5).length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text('${i + 1}. ${sorted[i].key} (${counts[sorted[i].key] ?? 0} sold)', maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600))),
                      Text('₹${sorted[i].value.toStringAsFixed(0)}', style: PosText.body(12.5, color: PosColors.emerald, weight: FontWeight.w700)),
                    ],
                  ),
                ),
          ],
        ),
      );

  Widget _inventorySummaryCard(int inStock, int lowStock, int outStock) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Inventory Status', style: PosText.display(19, color: PosColors.emerald)),
            Text('Live stock overview', style: PosText.body(12, color: PosColors.muted)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: PosColors.sidebarDeep, borderRadius: BorderRadius.circular(14)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _stat('SKUs', '${controller.inventory.length}', Colors.white),
                  _stat('In Stock', '$inStock', const Color(0xFF7BE09B)),
                  _stat('Low', '$lowStock', PosColors.goldLight),
                  _stat('Out', '$outStock', const Color(0xFFFF8E88)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _stat(String k, String v, Color c) => Column(
        children: [
          Text(k, style: PosText.body(10.5, color: const Color(0xFFCBD5C0))),
          const SizedBox(height: 3),
          Text(v, style: PosText.display(20, color: c, weight: FontWeight.w600)),
        ],
      );

  Widget _peakHoursCard(List<double> hourly) {
    final values = hourly.every((v) => v == 0) ? const [30.0, 48.0, 52.0, 68.0, 95.0, 74.0, 44.0] : hourly;
    final maxV = values.reduce(math.max).clamp(1.0, double.infinity);
    const labels = ['11a', '1p', '3p', '5p', '7p', '9p', '11p'];

    return PosCard(
      color: PosColors.sidebarDeep,
      borderColor: PosColors.gold.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Peak Hours', style: PosText.display(19, color: Colors.white)),
          Text('Busiest kitchen slots', style: PosText.body(12, color: const Color(0xFFCBD5C0))),
          const SizedBox(height: 18),
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < values.length; i++)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 18,
                        height: (values[i] / maxV * 82).clamp(10.0, 82.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [PosColors.goldLight, PosColors.goldDark]),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(labels[i], style: PosText.body(10, color: const Color(0xFFCBD5C0))),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
