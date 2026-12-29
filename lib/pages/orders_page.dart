import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosOrdersPage extends StatefulWidget {
  const PosOrdersPage({
    super.key,
    required this.controller,
    required this.searchQuery,
  });

  final PosController controller;
  final String searchQuery;

  @override
  State<PosOrdersPage> createState() => _PosOrdersPageState();
}

class _PosOrdersPageState extends State<PosOrdersPage> {
  String _filter = 'All Orders';
  String? _selectedOrderId;
  String _paymentMethod = 'Cash';
  final _receivedCtrl = TextEditingController();
  bool _updating = false;

  @override
  void dispose() {
    _receivedCtrl.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  Future<void> _updateOrder(
    PosOrder order, {
    required String nextStatus,
    String? paymentMethod,
    String? paymentStatus,
  }) async {
    setState(() => _updating = true);
    try {
      await widget.controller.advanceOrderStatus(
        order,
        nextStatus,
        paymentMethod: paymentMethod,
        paymentStatus: paymentStatus,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order ${order.orderNumber} updated to ${nextStatus.toUpperCase()}'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: PosColors.dangerText),
      );
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = widget.controller.orders.where((o) {
      final tabOk = switch (_filter) {
        'Web Orders' => o.isWebOrder,
        'Dine-In' => o.orderType == 'Dine-In',
        'Takeaway' => o.orderType == 'Takeaway',
        'Delivery' => o.orderType == 'Delivery',
        _ => true,
      };
      final qOk = q.isEmpty ||
          o.orderNumber.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.customerPhone.toLowerCase().contains(q) ||
          o.items.any((i) => i.name.toLowerCase().contains(q));
      return tabOk && qOk;
    }).toList();

    final selected = filtered.where((o) => o.id == _selectedOrderId).firstOrNull ??
        (filtered.isNotEmpty ? filtered.first : null);
    final isCompact = MediaQuery.sizeOf(context).width < 1080;

    return Padding(
      padding: const EdgeInsets.all(22),
      child: isCompact
          ? SingleChildScrollView(
              child: Column(
                children: [
                  _buildOrdersList(filtered, selected),
                  if (selected != null) ...[
                    const SizedBox(height: 18),
                    _buildOrderDetailAndPayment(selected),
                  ],
                ],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 7, child: _buildOrdersList(filtered, selected)),
                const SizedBox(width: 20),
                SizedBox(
                  width: 390,
                  child: selected != null
                      ? _buildOrderDetailAndPayment(selected)
                      : PosCard(
                          padding: const EdgeInsets.all(32),
                          child: Center(
                            child: Text('Select an order to inspect customer details & settle payment.', style: PosText.body(13, color: PosColors.muted)),
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildOrdersList(List<PosOrder> orders, PosOrder? selected) {
    const filters = ['All Orders', 'Web Orders', 'Dine-In', 'Takeaway', 'Delivery'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: filters.map((f) {
            final active = _filter == f;
            return ChoiceChip(
              label: Text(f == 'Web Orders' ? 'Web Orders (${widget.controller.webOrders.length})' : f),
              selected: active,
              selectedColor: PosColors.emerald,
              backgroundColor: PosColors.surface,
              side: const BorderSide(color: PosColors.border),
              labelStyle: PosText.body(12.5, color: active ? Colors.white : PosColors.ink, weight: FontWeight.w600),
              onSelected: (_) => setState(() => _filter = f),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        if (orders.isEmpty)
          PosCard(
            padding: const EdgeInsets.all(42),
            child: Center(
              child: Text(
                'No orders in this category yet.\nCustomer orders placed on your Sri Tabemashou Web Storefront stream in live here!',
                style: PosText.body(13.5, color: PosColors.muted),
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          Column(
            children: orders.map((o) {
              final isSelected = selected?.id == o.id;
              final itemSummary = o.items.map((i) => '${i.qty}× ${i.name}').take(3).join(' • ');
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => setState(() {
                    _selectedOrderId = o.id;
                    _receivedCtrl.text = o.totalAmount.toStringAsFixed(0);
                  }),
                  borderRadius: BorderRadius.circular(16),
                  child: PosCard(
                    padding: const EdgeInsets.all(16),
                    radius: 16,
                    borderColor: isSelected ? PosColors.gold : PosColors.border,
                    color: isSelected ? const Color(0xFFFFFBF2) : PosColors.surface,
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: o.isWebOrder ? PosColors.infoBg : PosColors.surfaceWarm,
                              child: Text(
                                o.initials,
                                style: PosText.body(12, color: o.isWebOrder ? PosColors.infoText : PosColors.emerald, weight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(o.orderNumber, style: PosText.body(13.5, color: PosColors.emerald, weight: FontWeight.w700)),
                                    const SizedBox(width: 8),
                                    if (o.isWebOrder) const PosStatusBadge(label: 'Web Order'),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text('${o.customerName}  •  ${o.customerPhone}', style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
                                Text('${o.totalItemCount} item(s) • $itemSummary', maxLines: 1, overflow: TextOverflow.ellipsis, style: PosText.body(11.5, color: PosColors.muted)),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_formatTime(o.createdAt), style: PosText.body(11.5, color: PosColors.muted)),
                            const SizedBox(width: 14),
                            Text('₹${o.totalAmount.toStringAsFixed(0)}', style: PosText.display(18, color: PosColors.emerald, weight: FontWeight.w600)),
                            const SizedBox(width: 12),
                            PosStatusBadge(label: o.displayStatus),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildOrderDetailAndPayment(PosOrder order) {
    final received = double.tryParse(_receivedCtrl.text.trim()) ?? order.totalAmount;
    final change = (received - order.totalAmount).clamp(0.0, double.infinity);

    return PosCard(
      padding: const EdgeInsets.all(20),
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
                    Text('Order & Payment', style: PosText.display(22, color: PosColors.emerald)),
                    Text('Order ${order.orderNumber}', style: PosText.body(12, color: PosColors.goldDark, weight: FontWeight.w600)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PosStatusBadge(label: order.isWebOrder ? 'Web Order' : order.orderType),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PosColors.surfaceWarm,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PosColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CUSTOMER DETAILS', style: PosText.body(10, color: PosColors.goldDark, weight: FontWeight.w700, letterSpacing: 1.6)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.person_outline_rounded, size: 15, color: PosColors.emerald),
                    const SizedBox(width: 6),
                    Text(order.customerName, style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.call_outlined, size: 15, color: PosColors.emerald),
                    const SizedBox(width: 6),
                    Text(order.customerPhone, style: PosText.body(12.5, color: PosColors.body)),
                  ],
                ),
                if (order.tableLabel.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.table_restaurant_outlined, size: 15, color: PosColors.emerald),
                      const SizedBox(width: 6),
                      Text('Table ${order.tableLabel}', style: PosText.body(12.5, color: PosColors.body)),
                    ],
                  ),
                ],
                if (order.notes.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text('Note / Address: ${order.notes}', style: PosText.body(12, color: PosColors.emerald, weight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(child: Text(item.name, style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w500))),
                  Text('x${item.qty}', style: PosText.body(12, color: PosColors.muted)),
                  const SizedBox(width: 14),
                  Text('₹${item.lineTotal.toStringAsFixed(0)}', style: PosText.body(13, color: PosColors.emerald, weight: FontWeight.w700)),
                ],
              ),
            ),
          const Divider(height: 20, color: PosColors.border),
          _row('Subtotal', '₹${order.subtotalAmount.toStringAsFixed(0)}'),
          if (order.serviceCharge > 0) _row('Service Charge', '₹${order.serviceCharge.toStringAsFixed(0)}'),
          if (order.taxAmount > 0) _row('GST', '₹${order.taxAmount.toStringAsFixed(0)}'),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total to Pay', style: PosText.body(14, color: PosColors.emerald, weight: FontWeight.w700)),
              Text('₹${order.totalAmount.toStringAsFixed(0)}', style: PosText.display(24, color: PosColors.emerald, weight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 14),
          Text('Kitchen Workflow', style: PosText.body(11.5, color: PosColors.muted, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in const ['pending', 'preparing', 'ready', 'served', 'completed'])
                ChoiceChip(
                  label: Text(s[0].toUpperCase() + s.substring(1)),
                  selected: order.status == s,
                  selectedColor: PosColors.emerald,
                  labelStyle: PosText.body(11, color: order.status == s ? Colors.white : PosColors.ink, weight: FontWeight.w600),
                  onSelected: _updating ? null : (_) => _updateOrder(order, nextStatus: s),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Payment Method', style: PosText.body(11.5, color: PosColors.muted, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Cash', 'Card', 'UPI', 'QR'].map((m) {
              final active = _paymentMethod == m;
              return ChoiceChip(
                label: Text(m),
                selected: active,
                selectedColor: PosColors.emerald,
                labelStyle: PosText.body(12, color: active ? Colors.white : PosColors.ink, weight: FontWeight.w600),
                onSelected: (_) => setState(() => _paymentMethod = m),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _receivedCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Amount Received (₹)',
                    filled: true,
                    fillColor: PosColors.canvas,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: PosColors.successBg, borderRadius: BorderRadius.circular(10)),
                child: Column(
                  children: [
                    Text('Change', style: PosText.body(10, color: PosColors.successText)),
                    Text('₹${change.toStringAsFixed(0)}', style: PosText.body(13.5, color: PosColors.successText, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.emerald,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _updating
                ? null
                : () => _updateOrder(
                      order,
                      nextStatus: 'completed',
                      paymentMethod: _paymentMethod,
                      paymentStatus: 'paid',
                    ),
            child: const Text('Complete Payment  →', style: TextStyle(fontWeight: FontWeight.w600)),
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
            Text(k, style: PosText.body(12.5, color: PosColors.muted)),
            Text(v, style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
          ],
        ),
      );
}
