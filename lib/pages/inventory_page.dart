import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosInventoryPage extends StatefulWidget {
  const PosInventoryPage({
    super.key,
    required this.controller,
    required this.searchQuery,
  });

  final PosController controller;
  final String searchQuery;

  @override
  State<PosInventoryPage> createState() => _PosInventoryPageState();
}

class _PosInventoryPageState extends State<PosInventoryPage> {
  String _category = 'All Items';
  String _statusFilter = 'All Status';

  Future<void> _openStockDialog({PosInventoryItem? existing}) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _StockEditorDialog(
        controller: widget.controller,
        existing: existing,
      ),
    );
  }

  Future<void> _quickRestock(PosInventoryItem item) async {
    await widget.controller.saveInventoryItem(PosInventoryItem(
      id: item.id,
      name: item.name,
      subtitle: item.subtitle,
      category: item.category,
      supplier: item.supplier,
      sku: item.sku,
      quantity: (item.quantity + 10).clamp(0, item.maxQuantity * 2),
      maxQuantity: item.maxQuantity,
      reorderLevel: item.reorderLevel,
      unit: item.unit,
      unitCost: item.unitCost,
      imageUrl: item.imageUrl,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.inventory;
    final cats = ['All Items', ...{for (final i in all) i.category}];
    if (!cats.contains(_category)) _category = 'All Items';

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = all.where((i) {
      final catOk = _category == 'All Items' || i.category == _category;
      final stOk =
          _statusFilter == 'All Status' || i.stockStatus == _statusFilter;
      final qOk = q.isEmpty ||
          i.name.toLowerCase().contains(q) ||
          i.sku.toLowerCase().contains(q) ||
          i.supplier.toLowerCase().contains(q);
      return catOk && stOk && qOk;
    }).toList();

    final lowAlerts = all
        .where((i) =>
            i.stockStatus == 'Low Stock' ||
            i.stockStatus == 'Critical' ||
            i.stockStatus == 'Out of Stock')
        .toList();
    final lowCount = all
        .where((i) => i.stockStatus == 'Low Stock' || i.stockStatus == 'Critical')
        .length;
    final outCount = all.where((i) => i.stockStatus == 'Out of Stock').length;
    final totalStockValue =
        all.fold<double>(0, (s, i) => s + i.stockValue);

    final catTotals = <String, double>{};
    for (final i in all) {
      catTotals[i.category] = (catTotals[i.category] ?? 0) + 1;
    }
    const palette = [
      PosColors.emerald,
      PosColors.gold,
      PosColors.dangerText,
      PosColors.sakuraAccent,
      PosColors.sidebarDeep,
    ];
    final sortedCats = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final catSlices = [
      for (var i = 0; i < sortedCats.take(5).length; i++)
        (
          label: sortedCats[i].key,
          value: sortedCats[i].value,
          color: palette[i % palette.length],
        ),
    ];

    final isCompact = MediaQuery.sizeOf(context).width < 1100;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 KPI Cards matching Inventory mockup (teal, amber, coral, gold medallions)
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
                    icon: Icons.inventory_2_outlined,
                    label: 'Total Items',
                    value: '${all.length}',
                    badgeText: 'Live',
                    subtext: 'tracked in Supabase',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.warning_amber_rounded,
                    label: 'Low Stock',
                    value: '$lowCount',
                    subtext: 'below reorder level',
                    badgePositive: false,
                    accentColor: const Color(0xFFD69A2D),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.notifications_off_outlined,
                    label: 'Out of Stock',
                    value: '$outCount',
                    subtext: 'needs reorder',
                    badgePositive: false,
                    accentColor: const Color(0xFFE05A47),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.currency_rupee_rounded,
                    label: 'Stock Value',
                    value: '₹${totalStockValue.toStringAsFixed(0)}',
                    subtext: 'qty × unit cost',
                    accentColor: const Color(0xFFC99B44),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          if (isCompact) ...[
            _buildTableCard(cats, filtered),
            const SizedBox(height: 16),
            _buildRightAlertsAndDonut(lowAlerts, catSlices, all.length),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 8, child: _buildTableCard(cats, filtered)),
                const SizedBox(width: 16),
                SizedBox(
                  width: 330,
                  child: _buildRightAlertsAndDonut(
                      lowAlerts, catSlices, all.length),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTableCard(List<String> cats, List<PosInventoryItem> filtered) =>
      PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: cats.take(6).map((cat) {
                      final active = _category == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: active,
                          selectedColor: PosColors.emerald,
                          backgroundColor: PosColors.surfaceWarm,
                          side: const BorderSide(color: PosColors.border),
                          labelStyle: PosText.body(11.5,
                              color: active ? Colors.white : PosColors.ink,
                              weight: FontWeight.w600),
                          onSelected: (_) => setState(() => _category = cat),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: PosColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: PosColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _statusFilter,
                          isDense: true,
                          items: const [
                            'All Status',
                            'In Stock',
                            'Low Stock',
                            'Critical',
                            'Out of Stock'
                          ]
                              .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s,
                                        style: PosText.body(11.5,
                                            color: PosColors.ink)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _statusFilter = v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: PosColors.emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _openStockDialog(),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add Item'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.all(36),
                child: Center(
                  child: Text('No inventory items match this filter.',
                      style: PosText.body(13, color: PosColors.muted)),
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 34,
                  dataRowMinHeight: 54,
                  dataRowMaxHeight: 62,
                  horizontalMargin: 10,
                  columnSpacing: 14,
                  columns: const [
                    DataColumn(
                        label: Text('Item',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                    DataColumn(
                        label: Text('SKU',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                    DataColumn(
                        label: Text('Supplier',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                    DataColumn(
                        label: Text('Stock',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                    DataColumn(
                        label: Text('Status',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                    DataColumn(
                        label: Text('Action',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PosColors.muted))),
                  ],
                  rows: filtered.map((item) {
                    final barColor = item.stockStatus == 'In Stock'
                        ? PosColors.successText
                        : (item.stockStatus == 'Low Stock'
                            ? PosColors.warningText
                            : PosColors.dangerText);
                    return DataRow(cells: [
                      DataCell(Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name,
                              style: PosText.body(12.5,
                                  color: PosColors.ink,
                                  weight: FontWeight.w600)),
                          Text(
                            item.subtitle.isNotEmpty
                                ? item.subtitle
                                : item.category,
                            style: PosText.body(10.5, color: PosColors.muted),
                          ),
                        ],
                      )),
                      DataCell(Text(item.sku,
                          style: PosText.body(11.5,
                              color: PosColors.body, weight: FontWeight.w600))),
                      DataCell(Text(
                        item.supplier.isNotEmpty ? item.supplier : '—',
                        style: PosText.body(11.5, color: PosColors.body),
                      )),
                      DataCell(SizedBox(
                        width: 105,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${item.quantity.toStringAsFixed(0)} ${item.unit}',
                                style: PosText.body(12,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: item.ratio,
                                minHeight: 5,
                                backgroundColor: PosColors.borderLight,
                                color: barColor,
                              ),
                            ),
                          ],
                        ),
                      )),
                      DataCell(PosStatusBadge(label: item.stockStatus)),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: PosColors.emerald,
                              side: const BorderSide(color: PosColors.tealBorder),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: const Size(0, 28),
                            ),
                            onPressed: () => _quickRestock(item),
                            child: const Text('+10',
                                style: TextStyle(fontSize: 11)),
                          ),
                          IconButton(
                            onPressed: () => _openStockDialog(existing: item),
                            icon: const Icon(Icons.edit_outlined,
                                size: 17, color: PosColors.ink),
                          ),
                        ],
                      )),
                    ]);
                  }).toList(),
                ),
              ),
          ],
        ),
      );

  Widget _buildRightAlertsAndDonut(
    List<PosInventoryItem> lowAlerts,
    List<({String label, double value, Color color})> slices,
    int totalItems,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PosCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Low Stock Alerts',
                    style: PosText.display(16, color: PosColors.ink)),
                Text('Action needed • ${lowAlerts.length} items',
                    style: PosText.body(11, color: PosColors.muted)),
                const SizedBox(height: 12),
                if (lowAlerts.isEmpty)
                  Text('All stock levels are healthy!',
                      style: PosText.body(12, color: PosColors.successText))
                else
                  for (final item in lowAlerts.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              size: 16, color: PosColors.warningText),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PosText.body(12,
                                        color: PosColors.ink,
                                        weight: FontWeight.w600)),
                                Text(
                                    '${item.quantity.toStringAsFixed(0)} ${item.unit} • ${item.stockStatus}',
                                    style: PosText.body(10.5,
                                        color: PosColors.muted)),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: PosColors.emerald,
                              side: const BorderSide(color: PosColors.border),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              minimumSize: const Size(0, 28),
                            ),
                            onPressed: () => _quickRestock(item),
                            child: const Text('Reorder',
                                style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PosCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Stock by Category',
                    style: PosText.display(16, color: PosColors.ink)),
                const SizedBox(height: 12),
                if (slices.isEmpty)
                  Text('Add items to see category split.',
                      style: PosText.body(12, color: PosColors.muted))
                else
                  Row(
                    children: [
                      PosDonutChart(
                        slices: slices,
                        centerTitle: '$totalItems',
                        centerSubtitle: 'Items',
                        size: 118,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          children: slices.map((s) {
                            final pct = totalItems > 0
                                ? ((s.value / totalItems) * 100).round()
                                : 0;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: s.color)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(s.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PosText.body(11.5,
                                            color: PosColors.ink)),
                                  ),
                                  Text('$pct%',
                                      style: PosText.body(11.5,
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
          ),
          const SizedBox(height: 14),
          PosIllustratedBanner(
            padding: const EdgeInsets.all(16),
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reorder Suggestion',
                    style: PosText.body(11,
                        color: PosColors.goldLight, weight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  lowAlerts.isEmpty
                      ? 'All stock above par level'
                      : 'Weekly restock list ready',
                  style: PosText.display(17, color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  lowAlerts.isEmpty
                      ? 'Every ingredient is well stocked'
                      : '${lowAlerts.length} items below par level',
                  style: PosText.body(11.5,
                      color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.surface,
                    foregroundColor: PosColors.sidebarDeep,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 9),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () => setState(() => _statusFilter = 'Low Stock'),
                  child: const Text('Generate PO  →',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ],
      );
}

class _StockEditorDialog extends StatefulWidget {
  const _StockEditorDialog({required this.controller, this.existing});

  final PosController controller;
  final PosInventoryItem? existing;

  @override
  State<_StockEditorDialog> createState() => _StockEditorDialogState();
}

class _StockEditorDialogState extends State<_StockEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _supplierCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _costCtrl;
  late String _cat;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _subCtrl = TextEditingController(text: e?.subtitle ?? '');
    _supplierCtrl = TextEditingController(text: e?.supplier ?? '');
    _skuCtrl = TextEditingController(
        text: e?.sku ?? 'SKU-${DateTime.now().millisecondsSinceEpoch % 1000}');
    _qtyCtrl = TextEditingController(text: e?.quantity.toStringAsFixed(0) ?? '20');
    _maxCtrl =
        TextEditingController(text: e?.maxQuantity.toStringAsFixed(0) ?? '50');
    _unitCtrl = TextEditingController(text: e?.unit ?? 'kg');
    _costCtrl =
        TextEditingController(text: e?.unitCost.toStringAsFixed(0) ?? '100');
    _cat = e?.category ?? 'Dry Goods';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subCtrl.dispose();
    _supplierCtrl.dispose();
    _skuCtrl.dispose();
    _qtyCtrl.dispose();
    _maxCtrl.dispose();
    _unitCtrl.dispose();
    _costCtrl.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: PosColors.surfaceWarm,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    return AlertDialog(
      backgroundColor: PosColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(e == null ? 'Add Stock Item' : 'Update Stock Item',
          style: PosText.display(20, color: PosColors.ink)),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _nameCtrl, decoration: _deco('Item Name *')),
              const SizedBox(height: 10),
              TextField(
                  controller: _supplierCtrl,
                  decoration: _deco('Supplier Name')),
              const SizedBox(height: 10),
              TextField(
                  controller: _subCtrl, decoration: _deco('Notes / Details')),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child:
                          TextField(controller: _skuCtrl, decoration: _deco('SKU *'))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(_cat),
                      initialValue: _cat,
                      isExpanded: true,
                      decoration: _deco('Category'),
                      items: const [
                        'Bakery',
                        'Dairy',
                        'Meat',
                        'Dry Goods',
                        'Produce',
                        'Beverages',
                        'Seafood',
                        'Packaging'
                      ]
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _cat = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _deco('Quantity'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _maxCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _deco('Max Cap'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child:
                          TextField(controller: _unitCtrl, decoration: _deco('Unit'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _costCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _deco('Unit Cost ₹'))),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
          onPressed: () async {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            final item = PosInventoryItem(
              id: e?.id ?? 'INV-${DateTime.now().millisecondsSinceEpoch}',
              name: name,
              subtitle: _subCtrl.text.trim(),
              category: _cat,
              supplier: _supplierCtrl.text.trim(),
              sku: _skuCtrl.text.trim().toUpperCase(),
              quantity: double.tryParse(_qtyCtrl.text.trim()) ?? 0,
              maxQuantity:
                  (double.tryParse(_maxCtrl.text.trim()) ?? 50).clamp(1, 99999),
              reorderLevel: e?.reorderLevel ?? 10,
              unit: _unitCtrl.text.trim().isEmpty ? 'kg' : _unitCtrl.text.trim(),
              unitCost: double.tryParse(_costCtrl.text.trim()) ?? 0,
            );
            await widget.controller.saveInventoryItem(item);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save Stock →'),
        ),
      ],
    );
  }
}
