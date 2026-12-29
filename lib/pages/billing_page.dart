import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosBillingPage extends StatefulWidget {
  const PosBillingPage({
    super.key,
    required this.controller,
    required this.searchQuery,
  });

  final PosController controller;
  final String searchQuery;

  @override
  State<PosBillingPage> createState() => _PosBillingPageState();
}

class _PosBillingPageState extends State<PosBillingPage> {
  String _selectedCategory = 'All';
  String _paymentMethod = 'Cash';
  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _placing = false;

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitOrder({required bool markPaid}) async {
    setState(() => _placing = true);
    try {
      await widget.controller.placePosOrder(
        customerName: _customerNameCtrl.text,
        customerPhone: _customerPhoneCtrl.text,
        paymentMethod: _paymentMethod,
        notes: _noteCtrl.text,
        markPaid: markPaid,
      );
      if (!mounted) return;
      _customerNameCtrl.clear();
      _customerPhoneCtrl.clear();
      _noteCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(markPaid ? 'Order placed & synced to KDS + Orders!' : 'Order sent to Kitchen (Unpaid)!'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: PosColors.dangerText, behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final availableMenu = c.menuItems.where((m) => m.isAvailable).toList();
    final categories = <String>['All', ...{for (final m in availableMenu) m.category}];
    if (!categories.contains(_selectedCategory)) _selectedCategory = 'All';

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = availableMenu.where((m) {
      final catOk = _selectedCategory == 'All' || m.category == _selectedCategory;
      final qOk = q.isEmpty || m.name.toLowerCase().contains(q) || m.category.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();

    final isCompact = MediaQuery.sizeOf(context).width < 1060;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: isCompact
          ? SingleChildScrollView(
              child: Column(
                children: [
                  _buildCatalogPane(categories, filtered),
                  const SizedBox(height: 18),
                  _buildBillPanel(),
                ],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 8, child: _buildCatalogPane(categories, filtered)),
                const SizedBox(width: 20),
                SizedBox(width: 370, child: _buildBillPanel()),
              ],
            ),
    );
  }

  Widget _buildCatalogPane(List<String> categories, List<PosMenuItem> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final cat in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: _selectedCategory == cat,
                      selectedColor: PosColors.emerald,
                      backgroundColor: PosColors.surface,
                      side: const BorderSide(color: PosColors.border),
                      labelStyle: PosText.body(
                        12.5,
                        color: _selectedCategory == cat ? Colors.white : PosColors.ink,
                        weight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (items.isEmpty)
            PosCard(
              padding: const EdgeInsets.all(36),
              child: Center(
                child: Text(
                  'No available dishes match this filter.\nAdd dishes in the Menus tab and they appear here + on the Web Storefront.',
                  style: PosText.body(13.5, color: PosColors.muted),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            LayoutBuilder(builder: (context, constraints) {
              final cols = constraints.maxWidth < 520 ? 1 : (constraints.maxWidth < 780 ? 2 : 3);
              final cardW = (constraints.maxWidth - (cols - 1) * 14) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: items.map((dish) {
                  return SizedBox(
                    width: cardW,
                    child: PosCard(
                      padding: const EdgeInsets.all(12),
                      radius: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              PosDishThumb(url: dish.imageUrl, width: double.infinity, height: 120, radius: 12),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    dish.isVeg ? 'VEG' : 'NON-VEG',
                                    style: PosText.body(
                                      9,
                                      color: dish.isVeg ? PosColors.successText : PosColors.dangerText,
                                      weight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(dish.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.display(16, color: PosColors.emerald, weight: FontWeight.w600)),
                          Text('${dish.category.toUpperCase()}${dish.isBestseller ? ' • Bestseller' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(10.5, color: PosColors.goldDark, weight: FontWeight.w600)),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(dish.formattedPrice, style: PosText.body(15, color: PosColors.ink, weight: FontWeight.w700)),
                              InkWell(
                                onTap: () => widget.controller.addToBill(dish),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: PosColors.emerald),
                                  child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            }),
        ],
      );

  Widget _buildBillPanel() {
    final c = widget.controller;
    final lines = c.billLines;
    final tableLabels = c.tables.isNotEmpty ? c.tables.map((t) => t.label).toList() : const ['T1', 'T2', 'T3', 'T4', 'T5', 'T6'];
    final activeTable = tableLabels.contains(c.selectedTableLabel) ? c.selectedTableLabel : tableLabels.first;

    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text('Current Bill', style: PosText.display(20, color: PosColors.emerald)),
                  const SizedBox(width: 8),
                  const PosLotusMark(size: 24, color: PosColors.gold),
                ],
              ),
              if (lines.isNotEmpty)
                TextButton(
                  onPressed: c.clearBill,
                  child: const Text('Clear', style: TextStyle(fontSize: 12, color: PosColors.dangerText)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  key: ValueKey('type_${c.selectedOrderType}'),
                  initialValue: c.selectedOrderType,
                  isExpanded: true,
                  isDense: true,
                  decoration: _compactInput('Order Type'),
                  items: const [
                    DropdownMenuItem(value: 'Dine-In', child: Text('Dine-In')),
                    DropdownMenuItem(value: 'Takeaway', child: Text('Takeaway')),
                    DropdownMenuItem(value: 'Delivery', child: Text('Delivery')),
                  ],
                  onChanged: (v) {
                    if (v != null) c.setOrderType(v);
                  },
                ),
              ),
              if (c.selectedOrderType == 'Dine-In') ...[
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('tbl_$activeTable'),
                    initialValue: activeTable,
                    isExpanded: true,
                    isDense: true,
                    decoration: _compactInput('Table'),
                    items: tableLabels.map((t) => DropdownMenuItem(value: t, child: Text('Table $t'))).toList(),
                    onChanged: (v) {
                      if (v != null) c.setTableLabel(v);
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(controller: _customerNameCtrl, style: PosText.body(12.5, color: PosColors.ink), decoration: _compactInput('Customer Name')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(controller: _customerPhoneCtrl, keyboardType: TextInputType.phone, style: PosText.body(12.5, color: PosColors.ink), decoration: _compactInput('Phone (+91)')),
              ),
            ],
          ),
          const Divider(height: 22, color: PosColors.borderLight),
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: Center(child: Text('Tap + on any dish to build a bill.', style: PosText.body(12.5, color: PosColors.muted))),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: lines.length,
                separatorBuilder: (_, _) => const Divider(height: 12, color: PosColors.borderLight),
                itemBuilder: (_, idx) {
                  final l = lines[idx];
                  return Row(
                    children: [
                      PosDishThumb(url: l.item.imageUrl, width: 34, height: 34, radius: 8),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
                            Text('₹${l.lineTotal.toStringAsFixed(0)}', style: PosText.body(11.5, color: PosColors.goldDark, weight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _qtyBtn(Icons.remove, () => c.updateBillQty(l.item.id, -1)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('${l.qty}', style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w700)),
                          ),
                          _qtyBtn(Icons.add, () => c.updateBillQty(l.item.id, 1)),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          const SizedBox(height: 12),
          TextField(controller: _noteCtrl, style: PosText.body(12, color: PosColors.ink), decoration: _compactInput('Kitchen note (less spicy, extra dip...)')),
          const SizedBox(height: 12),
          _billRow('Subtotal', '₹${c.billSubtotal.toStringAsFixed(0)}'),
          if (c.billServiceCharge > 0)
            _billRow('Service Charge (${c.settings.serviceChargeRate.toStringAsFixed(0)}%)', '₹${c.billServiceCharge.toStringAsFixed(0)}'),
          if (c.billTax > 0) _billRow('GST (${c.settings.gstRate.toStringAsFixed(0)}%)', '₹${c.billTax.toStringAsFixed(0)}'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: PosColors.emerald, borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total', style: PosText.body(14, color: Colors.white, weight: FontWeight.w600)),
                Text('₹${c.billGrandTotal.toStringAsFixed(0)}', style: PosText.display(22, color: PosColors.goldLight, weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Cash', 'Card', 'UPI', 'QR'].map((method) {
              final active = _paymentMethod == method;
              return ChoiceChip(
                label: Text(method),
                selected: active,
                selectedColor: PosColors.emerald,
                backgroundColor: PosColors.canvas,
                labelStyle: PosText.body(12, color: active ? Colors.white : PosColors.ink, weight: FontWeight.w600),
                onSelected: (_) => setState(() => _paymentMethod = method),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.emerald,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _placing || lines.isEmpty ? null : () => _submitOrder(markPaid: true),
            child: _placing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Place Order & Pay  →', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: PosColors.emerald,
              side: const BorderSide(color: PosColors.border),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _placing || lines.isEmpty ? null : () => _submitOrder(markPaid: false),
            child: const Text('Send to Kitchen (Pay Later)'),
          ),
        ],
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: PosColors.surfaceWarm,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: PosColors.border),
          ),
          child: Icon(icon, size: 14, color: PosColors.emerald),
        ),
      );

  Widget _billRow(String label, String val) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: PosText.body(12, color: PosColors.muted)),
            Text(val, style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
          ],
        ),
      );

  InputDecoration _compactInput(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: PosText.body(12, color: PosColors.muted),
        isDense: true,
        filled: true,
        fillColor: PosColors.canvas,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: PosColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: PosColors.border)),
      );
}
