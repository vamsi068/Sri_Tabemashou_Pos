import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../services/pos_report_exporter.dart';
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
  String _period = 'This Month';
  DateTimeRange? _customRange;
  String _outletFilter = 'All Outlets';
  bool _compareEnabled = false;
  String _compareTo = 'Previous Period';
  bool _exportingPdf = false;
  bool _exportingExcel = false;

  static const _outletOptions = [
    'All Outlets',
    'Store Orders',
    'Web Orders',
    'Dine-In',
    'Takeaway',
    'Delivery',
  ];

  static const _compareOptions = [
    'Previous Period',
    'Last Week',
    'Last Month',
    'Last Year',
  ];

  ({DateTime start, DateTime end}) _currentBounds() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    if (widget.controller.hasDateFilter) {
      final d = widget.controller.selectedDate!;
      return (
        start: DateTime(d.year, d.month, d.day),
        end: DateTime(d.year, d.month, d.day, 23, 59, 59, 999),
      );
    }

    switch (_period) {
      case 'Today':
        return (start: todayStart, end: todayEnd);
      case 'Yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (
          start: y,
          end: DateTime(y.year, y.month, y.day, 23, 59, 59, 999),
        );
      case 'Last 7 Days':
        return (
          start: todayStart.subtract(const Duration(days: 6)),
          end: todayEnd,
        );
      case 'This Month':
        return (
          start: DateTime(now.year, now.month, 1),
          end: todayEnd,
        );
      case 'Custom':
        if (_customRange != null) {
          return (
            start: DateTime(
              _customRange!.start.year,
              _customRange!.start.month,
              _customRange!.start.day,
            ),
            end: DateTime(
              _customRange!.end.year,
              _customRange!.end.month,
              _customRange!.end.day,
              23,
              59,
              59,
              999,
            ),
          );
        }
        return (start: todayStart, end: todayEnd);
      default:
        return (start: DateTime(2020, 1, 1), end: todayEnd);
    }
  }

  ({DateTime start, DateTime end}) _comparisonBounds(
      ({DateTime start, DateTime end}) cur) {
    final span = cur.end.difference(cur.start);
    switch (_compareTo) {
      case 'Last Week':
        return (
          start: cur.start.subtract(const Duration(days: 7)),
          end: cur.end.subtract(const Duration(days: 7)),
        );
      case 'Last Month':
        return (
          start: DateTime(cur.start.year, cur.start.month - 1, cur.start.day),
          end: DateTime(
              cur.end.year, cur.end.month - 1, cur.end.day, 23, 59, 59, 999),
        );
      case 'Last Year':
        return (
          start: DateTime(cur.start.year - 1, cur.start.month, cur.start.day),
          end: DateTime(
              cur.end.year - 1, cur.end.month, cur.end.day, 23, 59, 59, 999),
        );
      default:
        final prevEnd = cur.start.subtract(const Duration(milliseconds: 1));
        final prevStart = prevEnd.subtract(span);
        return (start: prevStart, end: prevEnd);
    }
  }

  bool _matchesOutlet(PosOrder o) {
    switch (_outletFilter) {
      case 'Store Orders':
        return !o.isWebOrder;
      case 'Web Orders':
        return o.isWebOrder;
      case 'Dine-In':
        return o.orderType.toLowerCase().contains('dine');
      case 'Takeaway':
        return o.orderType.toLowerCase().contains('takeaway');
      case 'Delivery':
        return o.orderType.toLowerCase().contains('delivery') || o.isWebOrder;
      default:
        return true;
    }
  }

  List<PosOrder> _ordersInBounds(({DateTime start, DateTime end}) b) {
    return widget.controller.orders.where((o) {
      if (o.status == 'cancelled') return false;
      if (!_matchesOutlet(o)) return false;
      return !o.createdAt.isBefore(b.start) && !o.createdAt.isAfter(b.end);
    }).toList();
  }

  String _activePeriodLabel() {
    if (_period == 'Custom' && _customRange != null) {
      return '${_shortDate(_customRange!.start)} – ${_shortDate(_customRange!.end)}';
    }
    return _period;
  }

  String _shortDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 6)),
            end: now,
          ),
      helpText: 'SELECT CUSTOM REPORT RANGE',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: PosColors.sidebarDeep,
            onPrimary: Colors.white,
            surface: PosColors.surface,
            onSurface: PosColors.ink,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _period = 'Custom';
      });
    }
  }

  String? _deltaBadge(double current, double previous) {
    if (!_compareEnabled) return null;
    if (previous <= 0 && current <= 0) return '0%';
    if (previous <= 0) return '+100%';
    final pct = ((current - previous) / previous) * 100;
    final sign = pct >= 0 ? '+' : '';
    return '$sign${pct.toStringAsFixed(1)}%';
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? PosColors.dangerText : PosColors.emerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleExport({
    required bool isPdf,
    required PosReportExportData data,
  }) async {
    setState(() {
      if (isPdf) {
        _exportingPdf = true;
      } else {
        _exportingExcel = true;
      }
    });
    try {
      final msg = isPdf
          ? await PosReportExporter.exportPdfReport(data)
          : await PosReportExporter.exportExcelCsv(data);
      _snack(msg);
    } catch (e) {
      _snack('Export failed: $e', error: true);
    } finally {
      if (mounted) {
        setState(() {
          _exportingPdf = false;
          _exportingExcel = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final bounds = _currentBounds();
    final orders = _ordersInBounds(bounds);
    final prevOrders =
        _compareEnabled ? _ordersInBounds(_comparisonBounds(bounds)) : const <PosOrder>[];
    final isNarrow = MediaQuery.sizeOf(context).width < 1080;

    final grossSales = orders.fold<double>(0, (s, o) => s + o.totalAmount);
    final taxCollected = orders.fold<double>(0, (s, o) => s + o.taxAmount);
    final serviceCollected =
        orders.fold<double>(0, (s, o) => s + o.serviceCharge);
    final netSales = (grossSales - taxCollected).clamp(0.0, double.infinity);
    final avgVal = orders.isEmpty ? 0.0 : grossSales / orders.length;

    final prevGross = prevOrders.fold<double>(0, (s, o) => s + o.totalAmount);
    final prevTax = prevOrders.fold<double>(0, (s, o) => s + o.taxAmount);
    final prevNet = (prevGross - prevTax).clamp(0.0, double.infinity);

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

    final exportPayload = PosReportExportData(
      brandName: c.profile.brandName,
      periodLabel: _activePeriodLabel(),
      outletLabel: _outletFilter,
      compareLabel: _compareEnabled ? _compareTo : null,
      grossSales: grossSales,
      netSales: netSales,
      taxCollected: taxCollected,
      serviceCollected: serviceCollected,
      orders: orders,
      topItems: sortedItems,
      categoryTotals: sortedCats,
      paymentTotals: sortedPayments,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Filter, Compare & Export Toolbar (matches Image 3 pin-to-pin)
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Date Range Pill Group: Today | Yesterday | Last 7 Days | This Month | Custom
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: PosColors.surface.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: PosColors.border),
                ),
                child: Wrap(
                  spacing: 2,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final p in const [
                      'Today',
                      'Yesterday',
                      'Last 7 Days',
                      'This Month',
                    ])
                      _periodTabPill(
                        label: p,
                        selected: _period == p,
                        onTap: () => setState(() => _period = p),
                      ),
                    _periodTabPill(
                      label: _period == 'Custom' && _customRange != null
                          ? _activePeriodLabel()
                          : 'Custom',
                      icon: Icons.calendar_today_outlined,
                      selected: _period == 'Custom',
                      onTap: _pickCustomRange,
                    ),
                  ],
                ),
              ),
              // Middle: All Outlets dropdown + Compare To toggle & dropdown
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _compactDropdown(
                    value: _outletFilter,
                    items: _outletOptions,
                    onChanged: (v) => setState(() => _outletFilter = v),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: 0.84,
                        child: Switch(
                          value: _compareEnabled,
                          activeTrackColor: PosColors.emerald,
                          onChanged: (v) =>
                              setState(() => _compareEnabled = v),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Compare to:',
                        style: PosText.body(12.5,
                            color: PosColors.ink, weight: FontWeight.w500),
                      ),
                      const SizedBox(width: 8),
                      _compactDropdown(
                        value: _compareTo,
                        items: _compareOptions,
                        onChanged: (v) => setState(() {
                          _compareTo = v;
                          _compareEnabled = true;
                        }),
                      ),
                    ],
                  ),
                ],
              ),
              // Right: Export PDF & Export Excel buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      backgroundColor: PosColors.surface.withValues(alpha: 0.94),
                      side: const BorderSide(color: PosColors.tealBorder),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: _exportingPdf
                        ? null
                        : () =>
                            _handleExport(isPdf: true, data: exportPayload),
                    icon: _exportingPdf
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 16),
                    label: Text('Export PDF',
                        style: PosText.body(12.5,
                            color: PosColors.ink, weight: FontWeight.w600)),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PosColors.sidebar,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 11),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: _exportingExcel
                        ? null
                        : () =>
                            _handleExport(isPdf: false, data: exportPayload),
                    child: Text(
                      _exportingExcel ? 'Exporting...' : 'Export Excel',
                      style: PosText.body(12.5,
                          color: Colors.white, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_compareEnabled) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: PosColors.tealSoft.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: PosColors.tealBorder),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.compare_arrows_rounded,
                          size: 16, color: PosColors.emerald),
                      const SizedBox(width: 6),
                      Text(
                        'Comparing ${_activePeriodLabel()} vs $_compareTo',
                        style: PosText.body(12,
                            color: PosColors.sidebarDeep,
                            weight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Text(
                    'Baseline: ₹${prevGross.toStringAsFixed(0)} gross • ${prevOrders.length} orders • ₹${prevTax.toStringAsFixed(0)} GST',
                    style: PosText.body(11.5, color: PosColors.body),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          // 4 KPI Cards
          LayoutBuilder(builder: (context, box) {
            final cols =
                box.maxWidth < 640 ? 1 : (box.maxWidth < 1080 ? 2 : 4);
            final w = (box.maxWidth - (cols - 1) * 14) / cols;
            final grossDelta = _deltaBadge(grossSales, prevGross);
            final netDelta = _deltaBadge(netSales, prevNet);
            final ordDelta = _deltaBadge(
                orders.length.toDouble(), prevOrders.length.toDouble());
            final taxDelta = _deltaBadge(taxCollected, prevTax);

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
                    badgeText: grossDelta ?? _activePeriodLabel(),
                    badgePositive: grossSales >= prevGross,
                    subtext: _compareEnabled
                        ? 'vs $_compareTo'
                        : '$_outletFilter • live',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.receipt_outlined,
                    label: 'Net Sales',
                    value: '₹${netSales.toStringAsFixed(0)}',
                    badgeText: netDelta,
                    badgePositive: netSales >= prevNet,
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
                    badgeText: ordDelta,
                    badgePositive: orders.length >= prevOrders.length,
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
                    badgeText: taxDelta,
                    badgePositive: taxCollected >= prevTax,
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
                  child: _paymentMethodsCard(
                      sortedPayments, grossSales, orders.length),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _periodTabPill({
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? PosColors.emerald : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 14,
                    color: selected ? Colors.white : PosColors.ink),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: PosText.body(
                  12,
                  color: selected ? Colors.white : PosColors.ink,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _compactDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: 36,
        decoration: BoxDecoration(
          color: PosColors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: PosColors.border),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: value,
            isDense: true,
            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                size: 17, color: PosColors.body),
            style: PosText.body(12.5,
                color: PosColors.ink, weight: FontWeight.w500),
            items: items
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      );

  Widget _salesPerformanceCard(List<double> hourly) => PosCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sales Performance',
                style: PosText.display(18, color: PosColors.ink)),
            Text('Hourly revenue • ${_activePeriodLabel()} ($_outletFilter)',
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
                  '11 AM',
                  '1 PM',
                  '3 PM',
                  '5 PM',
                  '7 PM',
                  '9 PM',
                  '11 PM'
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
                              Text('Tax collected (${_activePeriodLabel()})',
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
          Text('By revenue • ${_activePeriodLabel()}',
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
          Text('${_activePeriodLabel()} • ₹${total.toStringAsFixed(0)}',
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
