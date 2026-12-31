import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../services/pos_printer_service.dart';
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
  int _guestCount = 2;
  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _placing = false;
  int _syncedCartRev = -1;

  @override
  void initState() {
    super.initState();
    _syncFromLoadedCart();
  }

  void _syncFromLoadedCart() {
    final c = widget.controller;
    if (_syncedCartRev == c.cartLoadRevision) return;
    _syncedCartRev = c.cartLoadRevision;
    _customerNameCtrl.text = c.draftCustomerName;
    _customerPhoneCtrl.text = c.draftCustomerPhone;
    _noteCtrl.text = c.draftOrderNotes;
  }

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
      final billData = await widget.controller.placePosOrder(
        customerName: _customerNameCtrl.text,
        customerPhone: _customerPhoneCtrl.text,
        paymentMethod: _paymentMethod,
        guestCount: _guestCount,
        notes: _noteCtrl.text,
        markPaid: markPaid,
      );

      // On Pay: print 2 separate bills automatically:
      // 1) Kitchen Order Ticket (KOT)
      // 2) Customer Bill Copy
      PosPrintResult? printRes;
      if (markPaid) {
        printRes = await PosPrinterService.printKotAndCustomerBill(billData);
      } else {
        printRes = await PosPrinterService.printKotOnly(billData);
      }

      if (!mounted) return;
      _customerNameCtrl.clear();
      _customerPhoneCtrl.clear();
      _noteCtrl.clear();
      _syncedCartRev = widget.controller.cartLoadRevision;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(markPaid
              ? 'Paid! ${printRes.message}'
              : 'Order held & KOT sent to kitchen (${printRes.printerName}).'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: PosColors.dangerText,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  Future<void> _pairLocalPrinter(PosController c) async {
    final paired = await c.pairLocalHardwarePrinter();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(paired != null
            ? 'Connected local printer: ${paired.name} (${paired.transport})'
            : 'Using auto-detected local device printer (${c.activeLocalPrinter.name}).'),
        backgroundColor: PosColors.emerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    _syncFromLoadedCart();

    final availableMenu = c.menuItems.where((m) => m.isAvailable).toList();
    final categories = <String>[
      'All',
      ...{for (final m in availableMenu) m.category}
    ];
    if (!categories.contains(_selectedCategory)) _selectedCategory = 'All';

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = availableMenu.where((m) {
      final catOk =
          _selectedCategory == 'All' || m.category == _selectedCategory;
      final qOk = q.isEmpty ||
          m.name.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();

    final isCompact = MediaQuery.sizeOf(context).width < 1080;

    if (isCompact) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCategoryStrip(categories),
            const SizedBox(height: 14),
            _buildDishGrid(filtered),
            const SizedBox(height: 18),
            _buildCurrentBillCard(c, fixedDesktop: false),
          ],
        ),
      );
    }

    // Desktop Layout: Fixed Cart on the right + independently scrollable items grid ONLY on the left!
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCategoryStrip(categories),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 6, bottom: 16),
                    child: _buildDishGrid(filtered),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          SizedBox(
            width: 365,
            child: _buildCurrentBillCard(c, fixedDesktop: true),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryStrip(List<String> categories) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: categories.map((cat) {
          final active = _selectedCategory == cat;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() => _selectedCategory = cat),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? PosColors.emerald : PosColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active ? PosColors.emerald : PosColors.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      cat == 'All'
                          ? Icons.grid_view_rounded
                          : Icons.ramen_dining_outlined,
                      size: 14,
                      color: active ? Colors.white : PosColors.emerald,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      cat,
                      style: PosText.body(
                        12,
                        color: active ? Colors.white : PosColors.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDishGrid(List<PosMenuItem> items) {
    if (items.isEmpty) {
      return PosCard(
        padding: const EdgeInsets.all(40),
        child: Center(
          child: Text(
            'No available dishes match this filter.\nAdd dishes in Menu to see them live here.',
            textAlign: TextAlign.center,
            style: PosText.body(13, color: PosColors.muted),
          ),
        ),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      // Compact 5-in-a-row grid on desktop screens!
      final cols = box.maxWidth < 380
          ? 2
          : (box.maxWidth < 540 ? 3 : (box.maxWidth < 700 ? 4 : 5));
      const gap = 10.0;
      final cardW = (box.maxWidth - (cols - 1) * gap) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: items.map((dish) {
          final badgeLabel = dish.isBestseller
              ? 'Bestseller'
              : (dish.isVeg
                  ? 'Veg'
                  : (dish.spiceLevel >= 3 ? 'Spicy' : dish.badge));
          return SizedBox(
            width: cardW,
            child: PosCard(
              padding: const EdgeInsets.all(8),
              radius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: PosDishThumb(
                          url: dish.imageUrl,
                          width: double.infinity,
                          height: double.infinity,
                          radius: 10,
                        ),
                      ),
                      if (badgeLabel.isNotEmpty)
                        Positioned(
                          bottom: 5,
                          left: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: dish.isVeg
                                  ? PosColors.successBg
                                  : (dish.isBestseller
                                      ? PosColors.tealSoft
                                      : PosColors.warningBg),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badgeLabel,
                              style: PosText.body(
                                8.5,
                                color: dish.isVeg
                                    ? PosColors.successText
                                    : (dish.isBestseller
                                        ? PosColors.emerald
                                        : PosColors.warningText),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    dish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(11.5,
                        color: PosColors.ink, weight: FontWeight.w700),
                  ),
                  Text(
                    dish.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.body(9.5, color: PosColors.muted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          dish.formattedPrice,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PosText.body(13,
                              color: PosColors.sidebarDeep,
                              weight: FontWeight.w800),
                        ),
                      ),
                      InkWell(
                        onTap: () => widget.controller.addToBill(dish),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: PosColors.emerald,
                          ),
                          child: const Icon(Icons.add_rounded,
                              size: 16, color: Colors.white),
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
    });
  }

  Widget _buildCurrentBillCard(PosController c, {required bool fixedDesktop}) {
    final lines = c.billLines;
    final tableLabels = c.tables.map((t) => t.label).toList();
    final activeTable = tableLabels.contains(c.selectedTableLabel)
        ? c.selectedTableLabel
        : (tableLabels.isNotEmpty ? tableLabels.first : '');

    final itemsListWidget = lines.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Tap + on any dish or tap an Online Order\nin the Bell Notifications to load it here.',
                textAlign: TextAlign.center,
                style: PosText.body(12, color: PosColors.muted),
              ),
            ),
          )
        : ListView.separated(
            shrinkWrap: !fixedDesktop,
            physics: fixedDesktop
                ? const AlwaysScrollableScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemCount: lines.length,
            separatorBuilder: (_, _) =>
                const Divider(height: 10, color: PosColors.borderLight),
            itemBuilder: (_, idx) {
              final l = lines[idx];
              return Row(
                children: [
                  PosDishThumb(
                      url: l.item.imageUrl, width: 36, height: 36, radius: 8),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(12,
                                color: PosColors.ink, weight: FontWeight.w600)),
                        Text(l.item.formattedPrice,
                            style: PosText.body(10.5, color: PosColors.muted)),
                      ],
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: PosColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: PosColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => c.updateBillQty(l.item.id, -1),
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child: Icon(Icons.remove,
                                size: 13, color: PosColors.ink),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text('${l.qty}',
                              style: PosText.body(12,
                                  color: PosColors.ink,
                                  weight: FontWeight.w700)),
                        ),
                        InkWell(
                          onTap: () => c.updateBillQty(l.item.id, 1),
                          child: const Padding(
                            padding: EdgeInsets.all(5),
                            child:
                                Icon(Icons.add, size: 13, color: PosColors.ink),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 54,
                    child: Text(
                      '₹${l.lineTotal.toStringAsFixed(0)}',
                      textAlign: TextAlign.right,
                      style: PosText.body(12,
                          color: PosColors.ink, weight: FontWeight.w700),
                    ),
                  ),
                ],
              );
            },
          );

    return PosCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Current Bill',
                            style: PosText.display(18, color: PosColors.ink)),
                        if (c.loadedOrderNumber != null)
                          PosStatusBadge(label: c.loadedOrderNumber!),
                      ],
                    ),
                    Text(
                      c.loadedOrderNumber != null
                          ? 'Loaded Online Order • ${c.selectedOrderType}'
                          : '${c.selectedOrderType} • ${lines.length} dish(es)',
                      style: PosText.body(11, color: PosColors.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Clear bill',
                onPressed: lines.isEmpty ? null : c.clearBill,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: PosColors.dangerText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Order Type Segmented Pill
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: PosColors.surfaceWarm,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: PosColors.border),
            ),
            child: Row(
              children: ['Dine-In', 'Takeaway', 'Delivery'].map((t) {
                final sel = c.selectedOrderType == t;
                return Expanded(
                  child: InkWell(
                    onTap: () => c.setOrderType(t),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? PosColors.emerald : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        t,
                        style: PosText.body(11,
                            color: sel ? Colors.white : PosColors.ink,
                            weight: FontWeight.w600),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          if (c.selectedOrderType == 'Dine-In') ...[
            Row(
              children: [
                Expanded(
                  child: tableLabels.isEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          decoration: BoxDecoration(
                            color: PosColors.surfaceWarm,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: Text('No tables yet',
                              style: PosText.body(11.5, color: PosColors.muted)),
                        )
                      : DropdownButtonFormField<String>(
                          key: ValueKey('btbl_$activeTable'),
                          initialValue: activeTable,
                          isExpanded: true,
                          decoration: _deco('Table'),
                          items: tableLabels
                              .map((t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t.toUpperCase().startsWith('T')
                                      ? t
                                      : 'T$t')))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) c.setTableLabel(v);
                          },
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _guestCount,
                    isExpanded: true,
                    decoration: _deco('Guests'),
                    items: [1, 2, 3, 4, 5, 6, 8]
                        .map((g) => DropdownMenuItem(
                            value: g, child: Text('$g Guests')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _guestCount = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                    controller: _customerNameCtrl,
                    style: PosText.body(11.5, color: PosColors.ink),
                    decoration: _deco('Guest Name')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                    controller: _customerPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: PosText.body(11.5, color: PosColors.ink),
                    decoration: _deco('Phone')),
              ),
            ],
          ),
          const Divider(height: 16, color: PosColors.borderLight),
          // Fixed desktop cart: items list scrolls internally inside the pinned card
          if (fixedDesktop)
            Expanded(child: itemsListWidget)
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: itemsListWidget,
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _noteCtrl,
            style: PosText.body(11.5, color: PosColors.ink),
            decoration: _deco('Kitchen note (optional)'),
          ),
          const Divider(height: 14, color: PosColors.borderLight),
          _row('Subtotal', '₹${c.billSubtotal.toStringAsFixed(2)}'),
          if (c.billServiceCharge > 0)
            _row(
              'Service Charge (${c.settings.serviceChargeRate.toStringAsFixed(0)}%)',
              '₹${c.billServiceCharge.toStringAsFixed(2)}',
            ),
          if (c.billPackagingFee > 0)
            _row('Packaging Fee', '₹${c.billPackagingFee.toStringAsFixed(2)}'),
          if (c.billTax > 0)
            _row('GST (${c.settings.gstRate.toStringAsFixed(0)}%)',
                '₹${c.billTax.toStringAsFixed(2)}'),
          const SizedBox(height: 8),
          // Soft Mint Total Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: PosColors.tealSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.tealBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total',
                    style: PosText.body(13.5,
                        color: PosColors.sidebarDeep,
                        weight: FontWeight.w700)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${c.billGrandTotal.toStringAsFixed(2)}',
                      style: PosText.display(20,
                          color: PosColors.sidebarDeep,
                          weight: FontWeight.w800),
                    ),
                    Text(
                      c.settings.pricesIncludeTax
                          ? 'Inclusive of taxes'
                          : 'GST ${c.settings.enableGst ? 'applied' : 'off'}',
                      style: PosText.body(9.5, color: PosColors.muted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: ['Cash', 'UPI', 'Card'].map((m) {
              final active = _paymentMethod == m;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => setState(() => _paymentMethod = m),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color:
                            active ? PosColors.emerald : PosColors.surfaceWarm,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? PosColors.emerald : PosColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            m == 'Cash'
                                ? Icons.payments_outlined
                                : (m == 'UPI'
                                    ? Icons.qr_code_2_rounded
                                    : Icons.credit_card_outlined),
                            size: 13.5,
                            color: active ? Colors.white : PosColors.ink,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            m,
                            style: PosText.body(11,
                                color: active ? Colors.white : PosColors.ink,
                                weight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          // Pay button: saves order & prints 2 separate bills (1. KOT + 2. Customer Bill)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.sidebarDeep,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: _placing || lines.isEmpty
                ? null
                : () => _submitOrder(markPaid: true),
            child: _placing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    'Pay ₹${c.billGrandTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
          ),
          const SizedBox(height: 7),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: PosColors.sidebarDeep,
              backgroundColor: PosColors.surface,
              side: const BorderSide(color: PosColors.border),
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: lines.isEmpty ? null : () => _showReceiptPreview(c),
            icon: const Icon(Icons.receipt_outlined, size: 15),
            label: const Text('Print Bill',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  onPressed: _placing || lines.isEmpty
                      ? null
                      : () => _submitOrder(markPaid: false),
                  icon: const Icon(Icons.pause_rounded, size: 14),
                  label: const Text('Hold Order',
                      style: TextStyle(fontSize: 11.5)),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  onPressed: lines.isEmpty ? null : c.clearBill,
                  icon: const Icon(Icons.close_rounded,
                      size: 14, color: PosColors.dangerText),
                  label: const Text('Clear',
                      style: TextStyle(
                          fontSize: 11.5, color: PosColors.dangerText)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Auto-detected local device printer indicator
          InkWell(
            onTap: () => _pairLocalPrinter(c),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: PosColors.surfaceWarm,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: PosColors.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: PosColors.successText,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      c.activeLocalPrinter.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(10,
                          color: PosColors.body, weight: FontWeight.w600),
                    ),
                  ),
                  Text('Pair USB',
                      style: PosText.body(10,
                          color: PosColors.emerald, weight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showReceiptPreview(PosController c) {
    final printData = c.buildCurrentBillPrintData(
      customerName: _customerNameCtrl.text,
      customerPhone: _customerPhoneCtrl.text,
      paymentMethod: _paymentMethod,
      guestCount: _guestCount,
      notes: _noteCtrl.text,
      isPaid: false,
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Column(
          children: [
            Text(c.profile.brandName,
                style: PosText.display(18, color: PosColors.ink)),
            Text(c.profile.address,
                textAlign: TextAlign.center,
                style: PosText.body(10.5, color: PosColors.muted)),
          ],
        ),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: PosColors.tealSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.print_outlined,
                        size: 14, color: PosColors.emerald),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Auto-detected: ${c.activeLocalPrinter.name}',
                        style: PosText.body(11,
                            color: PosColors.sidebarDeep,
                            weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: PosColors.border),
              for (final l in c.billLines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                          child: Text('${l.qty}x ${l.item.name}',
                              style: PosText.body(12, color: PosColors.ink))),
                      Text('₹${l.lineTotal.toStringAsFixed(2)}',
                          style: PosText.body(12,
                              color: PosColors.ink, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              const Divider(color: PosColors.border),
              _row('Subtotal', '₹${c.billSubtotal.toStringAsFixed(2)}'),
              if (c.billServiceCharge > 0)
                _row('Service Charge',
                    '₹${c.billServiceCharge.toStringAsFixed(2)}'),
              if (c.billTax > 0)
                _row('GST', '₹${c.billTax.toStringAsFixed(2)}'),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Total',
                      style: PosText.body(13.5,
                          color: PosColors.ink, weight: FontWeight.w700)),
                  Text('₹${c.billGrandTotal.toStringAsFixed(2)}',
                      style: PosText.display(18, color: PosColors.emerald)),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close')),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: PosColors.sidebarDeep,
              side: const BorderSide(color: PosColors.tealBorder),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res =
                  await PosPrinterService.printCustomerBillOnly(printData);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor: PosColors.emerald,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.receipt_outlined, size: 15),
            label: const Text('Customer Copy'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final res =
                  await PosPrinterService.printKotAndCustomerBill(printData);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(res.message),
                  backgroundColor: PosColors.emerald,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.print_outlined, size: 15),
            label: const Text('Print KOT + Bill (2)'),
          ),
        ],
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: PosText.body(11.5, color: PosColors.muted)),
            Text(v,
                style: PosText.body(12,
                    color: PosColors.ink, weight: FontWeight.w600)),
          ],
        ),
      );

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        labelStyle: PosText.body(11, color: PosColors.muted),
        filled: true,
        fillColor: PosColors.surfaceWarm,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );
}
