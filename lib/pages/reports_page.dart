import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosReportsPage extends StatefulWidget {
  const PosReportsPage({super.key, required this.controller});

  final PosController controller;

  @override
  State<PosReportsPage> createState() => _PosReportsPageState();
}

class _PosReportsPageState extends State<PosReportsPage> {
  String _period = 'All';

  List<PosOrder> _filteredOrders() {
    if (widget.controller.hasDateFilter) {
      return widget.controller.ordersForSelectedDate
          .where((o) => o.status != 'cancelled')
          .toList();
    }
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return widget.controller.orders.where((o) {
      if (o.status == 'cancelled') return false;
      if (_period == 'Today') {
        return o.createdAt.year == now.year &&
            o.createdAt.month == now.month &&
            o.createdAt.day == now.day;
      }
      if (_period == 'Yesterday') {
        return o.createdAt.year == yesterday.year &&
            o.createdAt.month == yesterday.month &&
            o.createdAt.day == yesterday.day;
      }
      if (_period == 'Last 7 Days') {
        return o.createdAt.isAfter(now.subtract(const Duration(days: 7)));
      }
      if (_period == 'This Month') {
        return o.createdAt.year == now.year && o.createdAt.month == now.month;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final orders = _filteredOrders();
    final isNarrow = MediaQuery.sizeOf(context).width < 1080;

    final grossSales = orders.fold<double>(0, (s, o) => s + o.totalAmount);
    final taxCollected = orders.fold<double>(0, (s, o) => s + o.taxAmount);
    final serviceCollected =
        orders.fold<double>(0, (s, o) => s + o.serviceCharge);
    final netSales = (grossSales - taxCollected).clamp(0.0, double.infinity);
    final avgVal = orders.isEmpty ? 0.0 : grossSales / orders.length;

    final paymentTotals = <String, double>{};
    final categoryTotals = <String, double>{};
    final itemCounts = <String, int>{};
    final itemRevenue = <String, double>{};
    final hourlyRevenue = List<double>.filled(7, 0);

    for (final o in orders) {
      final slot = ((o.createdAt.hour - 11) ~/ 2).clamp(0, 6);
      hourlyRevenue[slot] += o.totalAmount;

      final pm = o.paymentMethod.trim().isEmpty ? 'Other' : o.paymentMethod;
      paymentTotals[pm] = (paymentTotals[pm] ?? 0) + o.totalAmount;

      for (final item in o.items) {
        itemCounts[item.name] = (itemCounts[item.name] ?? 0) + item.qty;
        itemRevenue[item.name] = (itemRevenue[item.name] ?? 0) + item.lineTotal;
        final menu =
            c.menuItems.where((m) => m.name == item.name).firstOrNull;
        final cat = menu?.category ?? 'Menu';
        categoryTotals[cat] = (categoryTotals[cat] ?? 0) + item.lineTotal;
      }
    }

    final taxSlices = <({String label, double value, Color color})>[
      if (netSales > 0)
        (label: 'Net Sales', value: netSales, color: PosColors.emerald),
      if (taxCollected > 0)
        (
          label: 'GST (${c.settings.gstRate.toStringAsFixed(0)}%)',
          value: taxCollected,
          color: PosColors.gold,
        ),
      if (serviceCollected > 0)
        (
          label: 'Service Charge',
          value: serviceCollected,
          color: PosColors.dangerText,
        ),
    ];

    final sortedItems = itemRevenue.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedCats = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedPayments = paymentTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Period Tabs matching Image 7 (Reports)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Today', 'Yesterday', 'Last 7 Days', 'This Month', 'All']
                .map((p) {
              final sel = _period == p;
              return InkWell(
                onTap: () => setState(() => _period = p),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: sel ? PosColors.emerald : PosColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                        color: sel ? PosColors.emerald : PosColors.border),
                  ),
                  child: Text(p,
                      style: PosText.body(12,
                          color: sel ? Colors.white : PosColors.ink,
                          weight: FontWeight.w600)),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          // 4 KPI Cards matching Reports mockup (teal, coral, gold, indigo-teal medallions)
          LayoutBuilder(builder: (context, box) {
            final cols =
                box.maxWidth < 640 ? 1 : (box.maxWidth < 1080 ? 2 : 4);
            final w = (box.maxWidth - (cols - 1) * 14) / cols;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.currency_rupee_rounded,
                    label: 'Gross Sales',
                    value: '₹${grossSales.toStringAsFixed(0)}',
                    badgeText: _period,
                    subtext: 'live sales',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.receipt_outlined,
                    label: 'Net Sales',
                    value: '₹${netSales.toStringAsFixed(0)}',
                    subtext: 'excluding GST',
                    accentColor: const Color(0xFFE05A47),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.trending_up_rounded,
                    label: 'Total Orders',
                    value: '${orders.length}',
                    subtext: 'Avg ₹${avgVal.toStringAsFixed(0)} / order',
                    accentColor: const Color(0xFFD69A2D),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.account_balance_outlined,
                    label: 'GST Collected',
                    value: '₹${taxCollected.toStringAsFixed(0)}',
                    subtext:
                        'GST + ₹${serviceCollected.toStringAsFixed(0)} service',
                    accentColor: const Color(0xFF5D6FB0),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          if (isNarrow) ...[
            _salesPerformanceCard(hourlyRevenue),
            const SizedBox(height: 16),
            _gstTaxSummaryCard(taxSlices, grossSales, taxCollected),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _salesPerformanceCard(hourlyRevenue)),
                const SizedBox(width: 16),
                Expanded(
                  flex: 5,
                  child: _gstTaxSummaryCard(taxSlices, grossSales, taxCollected),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (isNarrow) ...[
            _topSellingCard(sortedItems, itemCounts, c),
            const SizedBox(height: 16),
            _salesByCategoryCard(sortedCats, grossSales),
            const SizedBox(height: 16),
            _paymentMethodsCard(sortedPayments, grossSales, orders.length),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _topSellingCard(sortedItems, itemCounts, c)),
                const SizedBox(width: 16),
                Expanded(child: _salesByCategoryCard(sortedCats, grossSales)),
                const SizedBox(width: 16),
                Expanded(
                  child:
                      _paymentMethodsCard(sortedPayments, grossSales, orders.length),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _salesPerformanceCard(List<double> hourly) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sales Performance',
                style: PosText.display(18, color: PosColors.ink)),
            Text('Hourly revenue • $_period (live from Supabase)',
                style: PosText.body(11.5, color: PosColors.muted)),
            const SizedBox(height: 16),
            if (hourly.every((v) => v == 0))
              SizedBox(
                height: 205,
                child: Center(
                  child: Text('No sales recorded in this period yet.',
                      style: PosText.body(12.5, color: PosColors.muted)),
                ),
              )
            else
              PosAreaChart(
                values: hourly,
                labels: const [
                  '11 AM', '1 PM', '3 PM', '5 PM', '7 PM', '9 PM', '11 PM'
                ],
                height: 205,
              ),
          ],
        ),
      );

  Widget _gstTaxSummaryCard(
    List<({String label, double value, Color color})> slices,
    double grossSales,
    double taxCollected,
  ) =>
      PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('GST & Tax Summary',
                style: PosText.display(18, color: PosColors.ink)),
            Text('GST / Service Charge breakdown',
                style: PosText.body(11.5, color: PosColors.muted)),
            const SizedBox(height: 16),
            if (slices.isEmpty)
              SizedBox(
                height: 185,
                child: Center(
                  child: Text('Tax summary populates once orders are placed.',
                      style: PosText.body(12.5, color: PosColors.muted)),
                ),
              )
            else
              Row(
                children: [
                  PosDonutChart(
                    slices: slices,
                    centerTitle: '₹${grossSales.toStringAsFixed(0)}',
                    centerSubtitle: 'Gross Sales',
                    size: 155,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final s in slices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: s.color)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(s.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PosText.body(12,
                                          color: PosColors.ink,
                                          weight: FontWeight.w500)),
                                ),
                                Text('₹${s.value.toStringAsFixed(0)}',
                                    style: PosText.body(12,
                                        color: PosColors.ink,
                                        weight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: PosColors.warningBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tax collected ($_period)',
                                  style: PosText.body(10.5,
                                      color: PosColors.goldDark)),
                              Text('₹${taxCollected.toStringAsFixed(2)}',
                                  style: PosText.display(16,
                                      color: PosColors.ink)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      );

  Widget _topSellingCard(
    List<MapEntry<String, double>> sorted,
    Map<String, int> counts,
    PosController c,
  ) {
    final maxV =
        sorted.isEmpty ? 1.0 : sorted.first.value.clamp(1.0, double.infinity);
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Top Selling Items',
              style: PosText.display(17, color: PosColors.ink)),
          Text('By revenue • $_period',
              style: PosText.body(11, color: PosColors.muted)),
          const SizedBox(height: 12),
          if (sorted.isEmpty)
            Text('No item sales yet.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (var i = 0; i < sorted.take(5).length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor:
                          i == 0 ? PosColors.gold : PosColors.surfaceWarm,
                      child: Text('${i + 1}',
                          style: PosText.body(10.5,
                              color: i == 0 ? Colors.white : PosColors.ink,
                              weight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 8),
                    PosDishThumb(
                      url: c.menuItems
                              .where((m) => m.name == sorted[i].key)
                              .firstOrNull
                              ?.imageUrl ??
                          '',
                      width: 34,
                      height: 34,
                      radius: 8,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(sorted[i].key,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PosText.body(12,
                                        color: PosColors.ink,
                                        weight: FontWeight.w600)),
                              ),
                              Text('₹${sorted[i].value.toStringAsFixed(0)}',
                                  style: PosText.body(12,
                                      color: PosColors.ink,
                                      weight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: (sorted[i].value / maxV).clamp(0.08, 1.0),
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

  Widget _salesByCategoryCard(
    List<MapEntry<String, double>> sorted,
    double total,
  ) {
    const colors = [
      PosColors.emerald,
      PosColors.dangerText,
      PosColors.gold,
      PosColors.sakuraAccent,
      PosColors.sidebarDeep,
    ];
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sales by Category',
              style: PosText.display(17, color: PosColors.ink)),
          Text('Share of revenue',
              style: PosText.body(11, color: PosColors.muted)),
          const SizedBox(height: 14),
          if (sorted.isEmpty)
            Text('No category revenue yet.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (var i = 0; i < sorted.take(5).length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(sorted[i].key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.body(12,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                        ),
                        Text(
                          '${total > 0 ? ((sorted[i].value / total) * 100).round() : 0}%  •  ₹${sorted[i].value.toStringAsFixed(0)}',
                          style: PosText.body(11.5,
                              color: PosColors.body, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: total > 0
                            ? (sorted[i].value / total).clamp(0.05, 1.0)
                            : 0,
                        minHeight: 7,
                        backgroundColor: PosColors.borderLight,
                        color: colors[i % colors.length],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _paymentMethodsCard(
    List<MapEntry<String, double>> sorted,
    double total,
    int txCount,
  ) {
    const colors = [
      PosColors.emerald,
      PosColors.gold,
      PosColors.dangerText,
      PosColors.neutralText,
    ];
    return PosCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Payment Methods',
              style: PosText.display(17, color: PosColors.ink)),
          Text('$_period • ₹${total.toStringAsFixed(0)}',
              style: PosText.body(11, color: PosColors.muted)),
          const SizedBox(height: 14),
          if (sorted.isEmpty)
            Text('No payment transactions yet.',
                style: PosText.body(12, color: PosColors.muted))
          else
            for (var i = 0; i < sorted.take(4).length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(sorted[i].key,
                            style: PosText.body(12.5,
                                color: PosColors.ink, weight: FontWeight.w600)),
                        Text(
                          '₹${sorted[i].value.toStringAsFixed(0)} • ${total > 0 ? ((sorted[i].value / total) * 100).round() : 0}%',
                          style: PosText.body(11.5,
                              color: PosColors.body, weight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: total > 0
                            ? (sorted[i].value / total).clamp(0.05, 1.0)
                            : 0,
                        minHeight: 6,
                        backgroundColor: PosColors.borderLight,
                        color: colors[i % colors.length],
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 10),
          PosIllustratedBanner(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            radius: 11,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total Transactions',
                    style: PosText.body(11.5,
                        color: PosColors.goldLight, weight: FontWeight.w600)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$txCount',
                        style: PosText.display(18, color: Colors.white)),
                    const SizedBox(width: 8),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                          shape: BoxShape.circle, color: Color(0xFF4ADE80)),
                    ),
                    const SizedBox(width: 4),
                    Text('Live',
                        style: PosText.body(10.5,
                            color: Colors.white.withValues(alpha: 0.85))),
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
