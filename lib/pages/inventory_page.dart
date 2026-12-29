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
  String _category = 'All Categories';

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
      sku: item.sku,
      quantity: (item.quantity + 10).clamp(0, item.maxQuantity * 2),
      maxQuantity: item.maxQuantity,
      reorderLevel: item.reorderLevel,
      unit: item.unit,
      imageUrl: item.imageUrl,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.inventory;
    final cats = ['All Categories', ...{for (final i in all) i.category}];
    if (!cats.contains(_category)) _category = 'All Categories';

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = all.where((i) {
      final catOk = _category == 'All Categories' || i.category == _category;
      final qOk = q.isEmpty || i.name.toLowerCase().contains(q) || i.sku.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();

    final inStock = all.where((i) => i.stockStatus == 'In Stock').length;
    final lowStock = all.where((i) => i.stockStatus == 'Low Stock' || i.stockStatus == 'Critical').length;
    final outStock = all.where((i) => i.stockStatus == 'Out of Stock').length;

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
                SizedBox(width: w, child: PosKpiCard(icon: Icons.inventory_2_outlined, label: 'Total Items', value: '${all.length}', subtext: 'Tracked ingredients')),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.check_circle_outline_rounded, label: 'In Stock', value: '$inStock', subtext: 'Healthy levels')),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.warning_amber_rounded, label: 'Low Stock', value: '$lowStock', subtext: 'Needs attention', badgePositive: false)),
                SizedBox(width: w, child: PosKpiCard(icon: Icons.error_outline_rounded, label: 'Out of Stock', value: '$outStock', subtext: 'Reorder required', badgePositive: false)),
              ],
            );
          }),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(_category),
                  initialValue: _category,
                  isExpanded: true,
                  decoration: _deco('Filter Category'),
                  items: cats.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: PosColors.emerald, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => _openStockDialog(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Stock'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PosCard(
            padding: const EdgeInsets.all(12),
            child: filtered.isEmpty
                ? Padding(padding: const EdgeInsets.all(32), child: Center(child: Text('No inventory items yet.', style: PosText.body(13, color: PosColors.muted))))
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 40,
                      dataRowMinHeight: 58,
                      dataRowMaxHeight: 64,
                      columns: const [
                        DataColumn(label: Text('ITEM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('CATEGORY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('SKU', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('STOCK QUANTITY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('UNIT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                        DataColumn(label: Text('ACTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: PosColors.muted))),
                      ],
                      rows: filtered.map((item) {
                        final barColor = item.stockStatus == 'In Stock'
                            ? PosColors.successText
                            : (item.stockStatus == 'Low Stock' ? PosColors.goldDark : PosColors.dangerText);
                        return DataRow(cells: [
                          DataCell(Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w600)),
                              if (item.subtitle.isNotEmpty) Text(item.subtitle, style: PosText.body(11, color: PosColors.muted)),
                            ],
                          )),
                          DataCell(PosStatusBadge(label: item.category)),
                          DataCell(Text(item.sku, style: PosText.body(12, color: PosColors.body, weight: FontWeight.w600))),
                          DataCell(SizedBox(
                            width: 120,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.quantity.toStringAsFixed(0), style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                ClipRRect(borderRadius: BorderRadius.circular(999), child: LinearProgressIndicator(value: item.ratio, minHeight: 5, backgroundColor: PosColors.borderLight, color: barColor)),
                              ],
                            ),
                          )),
                          DataCell(Text(item.unit, style: PosText.body(12.5, color: PosColors.body))),
                          DataCell(PosStatusBadge(label: item.stockStatus)),
                          DataCell(Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: PosColors.emerald, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                                onPressed: () => _quickRestock(item),
                                child: const Text('+10 Stock', style: TextStyle(fontSize: 11.5)),
                              ),
                              IconButton(onPressed: () => _openStockDialog(existing: item), icon: const Icon(Icons.edit_outlined, size: 17, color: PosColors.emerald)),
                            ],
                          )),
                        ]);
                      }).toList(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: PosColors.surface,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: PosColors.border)),
      );
}


class _StockEditorDialog extends StatefulWidget {
  const _StockEditorDialog({
    required this.controller,
    this.existing,
  });

  final PosController controller;
  final PosInventoryItem? existing;

  @override
  State<_StockEditorDialog> createState() => _StockEditorDialogState();
}

class _StockEditorDialogState extends State<_StockEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _subCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _unitCtrl;
  late String _cat;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    _skuCtrl = TextEditingController(
      text: existing?.sku ?? 'SKU-${DateTime.now().millisecondsSinceEpoch % 1000}',
    );
    _qtyCtrl = TextEditingController(text: existing?.quantity.toStringAsFixed(0) ?? '20');
    _maxCtrl = TextEditingController(text: existing?.maxQuantity.toStringAsFixed(0) ?? '50');
    _unitCtrl = TextEditingController(text: existing?.unit ?? 'kg');
    _cat = existing?.category ?? 'Dry Goods';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subCtrl.dispose();
    _skuCtrl.dispose();
    _qtyCtrl.dispose();
    _maxCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: PosColors.surface,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: PosColors.border)),
      );

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      backgroundColor: PosColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(existing == null ? 'Add Stock Item' : 'Update Stock', style: PosText.display(22, color: PosColors.emerald)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _nameCtrl, decoration: _deco('Item Name *')),
            const SizedBox(height: 10),
            TextField(controller: _subCtrl, decoration: _deco('Notes / Description')),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _skuCtrl, decoration: _deco('SKU *'))),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_cat),
                    initialValue: _cat,
                    isExpanded: true,
                    decoration: _deco('Category'),
                    items: const ['Bakery', 'Dairy', 'Meat', 'Dry Goods', 'Produce', 'Beverages']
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
                Expanded(child: TextField(controller: _qtyCtrl, keyboardType: TextInputType.number, decoration: _deco('Quantity'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _maxCtrl, keyboardType: TextInputType.number, decoration: _deco('Max Cap'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _unitCtrl, decoration: _deco('Unit'))),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
          onPressed: () async {
            final name = _nameCtrl.text.trim();
            if (name.isEmpty) return;
            final item = PosInventoryItem(
              id: existing?.id ?? 'INV-${DateTime.now().millisecondsSinceEpoch}',
              name: name,
              subtitle: _subCtrl.text.trim(),
              category: _cat,
              sku: _skuCtrl.text.trim().toUpperCase(),
              quantity: double.tryParse(_qtyCtrl.text.trim()) ?? 0,
              maxQuantity: (double.tryParse(_maxCtrl.text.trim()) ?? 50).clamp(1, 9999),
              reorderLevel: existing?.reorderLevel ?? 10,
              unit: _unitCtrl.text.trim().isEmpty ? 'kg' : _unitCtrl.text.trim(),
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
