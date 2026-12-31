import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../services/pos_printer_service.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosOrdersPage extends StatefulWidget {
  const PosOrdersPage({
    super.key,
    required this.controller,
    required this.searchQuery,
    this.onNewOrder,
    this.onOpenCustomer,
  });

  final PosController controller;
  final String searchQuery;
  final VoidCallback? onNewOrder;
  final void Function(String customerName, String customerPhone)? onOpenCustomer;

  @override
  State<PosOrdersPage> createState() => _PosOrdersPageState();
}

class _PosOrdersPageState extends State<PosOrdersPage> {
  String _statusFilter = 'All';
  String? _selectedOrderId;
  bool _printing = false;

  String _relativeTime(DateTime dt) {
    final mins = DateTime.now().difference(dt).inMinutes;
    if (mins < 1) return 'just now';
    if (mins < 60) return '$mins min ago';
    return '${mins ~/ 60} hr ago';
  }

  String _cleanTable(String raw) {
    final t = raw.trim();
    if (t.isEmpty) return '';
    return t.toUpperCase().startsWith('T') ? t.toUpperCase() : 'T$t';
  }

  Future<void> _printCustomerBill(PosOrder order) async {
    setState(() => _printing = true);
    try {
      final c = widget.controller;
      final printData = PosPrintBillData(
        brandName: c.profile.brandName,
        address: c.profile.address,
        phone: c.profile.phonePrimary,
        gstin: c.settings.gstRegistrationNo,
        receiptHeader: c.settings.receiptHeader,
        paperSize: c.settings.receiptPaperSize,
        copies: c.settings.printCopies,
        orderNumber: order.orderNumber,
        orderType: order.orderType,
        tableLabel: order.tableLabel,
        guestCount: 2,
        customerName: order.customerName,
        customerPhone: order.customerPhone,
        notes: order.notes,
        paymentMethod: order.paymentMethod,
        isPaid: order.paymentStatus == 'paid',
        createdAt: order.createdAt,
        items: order.items
            .map((i) => PosPrintLineItem(
                  name: i.name,
                  qty: i.qty,
                  unitPrice: i.unitPrice,
                  lineTotal: i.lineTotal,
                ))
            .toList(),
        subtotal: order.subtotalAmount,
        serviceCharge: order.serviceCharge,
        packagingFee: 0,
        taxAmount: order.taxAmount,
        discountAmount: order.discountAmount,
        grandTotal: order.totalAmount,
        cashierName: c.session?.displayName ?? 'Admin',
        gstRate: c.settings.gstRate,
        serviceChargeRate: c.settings.serviceChargeRate,
      );
      final res = await PosPrinterService.printCustomerBillOnly(printData);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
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
      if (mounted) setState(() => _printing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    // Show ONLY orders billed / processed through the POS page
    // (Store POS orders + Web orders after being loaded & paid in POS;
    // raw unpaid website orders stay in Bell Notifications until accepted in POS!)
    final all = c.ordersForSelectedDate
        .where((o) =>
            !o.isWebOrder ||
            o.paymentStatus == 'paid' ||
            o.status == 'cancelled' ||
            o.status == 'rejected')
        .toList();
    final q = widget.searchQuery.trim().toLowerCase();

    final webOrdersList = all.where((o) => o.isWebOrder).toList();
    final storeOrdersList = all.where((o) => !o.isWebOrder).toList();
    final rejectedList = all
        .where((o) => o.status == 'cancelled' || o.status == 'rejected')
        .toList();
    final ordersValue = all
        .where((o) => o.status != 'cancelled' && o.status != 'rejected')
        .fold<double>(0, (s, o) => s + o.totalAmount);

    final filtered = all.where((o) {
      final statusOk = switch (_statusFilter) {
        'Web' => o.isWebOrder,
        'Store' => !o.isWebOrder,
        'Rejected' => o.status == 'cancelled' || o.status == 'rejected',
        _ => true,
      };
      final qOk = q.isEmpty ||
          o.orderNumber.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.customerPhone.toLowerCase().contains(q) ||
          o.items.any((i) => i.name.toLowerCase().contains(q));
      return statusOk && qOk;
    }).toList();

    final selected =
        filtered.where((o) => o.id == _selectedOrderId).firstOrNull ??
            (filtered.isNotEmpty ? filtered.first : null);
    final isCompact = MediaQuery.sizeOf(context).width < 1120;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filter Strip: All Orders, Web Orders, Store Orders + New Order button
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _pill('All', 'All Orders', all.length),
                  _pill('Web', 'Web Orders', webOrdersList.length),
                  _pill('Store', 'Store Orders', storeOrdersList.length),
                ],
              ),
              if (widget.onNewOrder != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.emerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: widget.onNewOrder,
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('New Order',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // 4 KPI Cards: Total Orders, Orders Value, Web Orders, Rejected Orders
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
                  child: InkWell(
                    onTap: () => setState(() => _statusFilter = 'All'),
                    borderRadius: BorderRadius.circular(16),
                    child: PosKpiCard(
                      icon: Icons.receipt_long_outlined,
                      label: 'Total Orders',
                      value: '${all.length}',
                      badgeText: '${storeOrdersList.length} store',
                      subtext: '${webOrdersList.length} web',
                      accentColor: const Color(0xFFE05A47),
                    ),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.currency_rupee_rounded,
                    label: 'Orders Value',
                    value: '₹${ordersValue.toStringAsFixed(0)}',
                    badgeText: c.hasDateFilter ? 'Date' : 'Live',
                    subtext: c.hasDateFilter ? 'selected date' : 'POS billed',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: InkWell(
                    onTap: () => setState(() => _statusFilter = 'Web'),
                    borderRadius: BorderRadius.circular(16),
                    child: PosKpiCard(
                      icon: Icons.language_rounded,
                      label: 'Web Orders',
                      value: '${webOrdersList.length}',
                      badgeText: 'Website',
                      subtext: 'billed in POS',
                      accentColor: const Color(0xFF196791),
                    ),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: InkWell(
                    onTap: () => setState(() => _statusFilter =
                        _statusFilter == 'Rejected' ? 'All' : 'Rejected'),
                    borderRadius: BorderRadius.circular(16),
                    child: PosKpiCard(
                      icon: Icons.cancel_outlined,
                      label: 'Rejected Orders',
                      value: '${rejectedList.length}',
                      badgePositive: false,
                      subtext: _statusFilter == 'Rejected'
                          ? 'showing rejected (tap to clear)'
                          : 'cancelled / rejected',
                      accentColor: const Color(0xFFD6453A),
                    ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          if (isCompact) ...[
            _buildLiveOrdersCard(filtered, selected),
            if (selected != null) ...[
              const SizedBox(height: 16),
              _buildOrderDetailsCard(selected),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    flex: 8, child: _buildLiveOrdersCard(filtered, selected)),
                const SizedBox(width: 16),
                SizedBox(
                  width: 345,
                  child: selected != null
                      ? _buildOrderDetailsCard(selected)
                      : PosCard(
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Text('Select an order to inspect details.',
                                style:
                                    PosText.body(12.5, color: PosColors.muted)),
                          ),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _pill(String key, String label, int count) {
    final active = _statusFilter == key;
    final dotColor = switch (key) {
      'Web' => PosColors.infoText,
      'Store' => PosColors.emerald,
      'Rejected' => PosColors.dangerText,
      _ => null,
    };
    return InkWell(
      onTap: () => setState(() => _statusFilter = key),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: active
              ? PosColors.sidebarDeep
              : PosColors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? PosColors.sidebarDeep : PosColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null && !active) ...[
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: dotColor),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: PosText.body(12,
                  color: active ? Colors.white : PosColors.ink,
                  weight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: 0.22)
                    : PosColors.surfaceWarm,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: PosText.body(10.5,
                    color: active ? Colors.white : PosColors.body,
                    weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveOrdersCard(List<PosOrder> orders, PosOrder? selected) =>
      PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Live Orders',
                        style: PosText.display(18, color: PosColors.ink)),
                    Text('POS billed orders (Store & Paid Web orders)',
                        style: PosText.body(11, color: PosColors.muted)),
                  ],
                ),
                const PosStatusBadge(label: 'Online', showDot: true),
              ],
            ),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42),
                child: Center(
                  child: Text('No POS orders match this filter.',
                      style: PosText.body(13, color: PosColors.muted)),
                ),
              )
            else
              LayoutBuilder(builder: (context, box) {
                // Stretch DataTable to fill 100% of the card width with zero empty space!
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: box.maxWidth),
                    child: DataTable(
                      showCheckboxColumn: false,
                      headingRowHeight: 36,
                      dataRowMinHeight: 58,
                      dataRowMaxHeight: 66,
                      horizontalMargin: 12,
                      columnSpacing: 20,
                      columns: const [
                        DataColumn(
                            label: Text('Order',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('Items',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('Table / Type',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('Total',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('Payment',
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
                      rows: orders.map((o) {
                        final isSel = selected?.id == o.id;
                        final firstImg = o.items.isNotEmpty
                            ? (widget.controller.menuItems
                                    .where((m) => m.name == o.items.first.name)
                                    .firstOrNull
                                    ?.imageUrl ??
                                '')
                            : '';
                        final idColor = o.status == 'cancelled'
                            ? PosColors.dangerText
                            : (o.isWebOrder
                                ? PosColors.infoText
                                : PosColors.emerald);
                        final tbl = _cleanTable(o.tableLabel);
                        return DataRow(
                          selected: isSel,
                          color: WidgetStateProperty.resolveWith(
                              (s) => isSel ? PosColors.tealSoft : null),
                          onSelectChanged: (_) =>
                              setState(() => _selectedOrderId = o.id),
                          cells: [
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: idColor,
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(o.orderNumber,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700)),
                            )),
                            DataCell(Row(
                              children: [
                                PosDishThumb(
                                    url: firstImg,
                                    width: 38,
                                    height: 38,
                                    radius: 9),
                                const SizedBox(width: 10),
                                SizedBox(
                                  width: 230,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        o.items
                                            .map((i) => '${i.name} x${i.qty}')
                                            .take(2)
                                            .join(', '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PosText.body(12.5,
                                            color: PosColors.ink,
                                            weight: FontWeight.w600),
                                      ),
                                      Text(
                                        '${o.totalItemCount} items • ${o.customerName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: PosText.body(11,
                                            color: PosColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )),
                            DataCell(Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  o.isWebOrder
                                      ? 'Web Order'
                                      : (tbl.isNotEmpty ? tbl : o.orderType),
                                  style: PosText.body(12,
                                      color: PosColors.ink,
                                      weight: FontWeight.w600),
                                ),
                                Text(
                                  '${o.isWebOrder ? 'Website' : 'Store • ${o.orderType}'} • ${_relativeTime(o.createdAt)}',
                                  style: PosText.body(10.5,
                                      color: PosColors.muted),
                                ),
                              ],
                            )),
                            DataCell(Text('₹${o.totalAmount.toStringAsFixed(0)}',
                                style: PosText.body(13,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700))),
                            DataCell(PosStatusBadge(
                                label: o.paymentStatus == 'paid'
                                    ? 'Paid'
                                    : o.displayStatus,
                                showDot: true)),
                            DataCell(OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: PosColors.ink,
                                side: const BorderSide(color: PosColors.border),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                minimumSize: const Size(0, 30),
                              ),
                              onPressed: () =>
                                  setState(() => _selectedOrderId = o.id),
                              child: const Text('View',
                                  style: TextStyle(fontSize: 11.5)),
                            )),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                );
              }),
          ],
        ),
      );

  Widget _buildOrderDetailsCard(PosOrder order) {
    final tbl = _cleanTable(order.tableLabel);
    return PosCard(
      padding: const EdgeInsets.all(18),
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
                    Text('Order Details',
                        style: PosText.display(18, color: PosColors.ink)),
                    Text(
                      '${order.orderNumber} • ${tbl.isNotEmpty ? 'Table $tbl' : order.orderType}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(11.5, color: PosColors.muted),
                    ),
                  ],
                ),
              ),
              PosStatusBadge(
                label: order.paymentStatus == 'paid'
                    ? 'Paid'
                    : order.displayStatus,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: widget.onOpenCustomer == null
                ? null
                : () => widget.onOpenCustomer!(
                      order.customerName,
                      order.customerPhone,
                    ),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PosColors.surfaceWarm,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PosColors.tealBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('CUSTOMER DETAILS',
                            style: PosText.body(9.5,
                                color: PosColors.emerald,
                                weight: FontWeight.w700,
                                letterSpacing: 1.2)),
                        const SizedBox(height: 3),
                        Text(
                          '${order.customerName}  •  ${order.customerPhone}',
                          style: PosText.body(12.5,
                              color: PosColors.sidebarDeep,
                              weight: FontWeight.w700),
                        ),
                        if (order.notes.isNotEmpty)
                          Text(order.notes,
                              style: PosText.body(11, color: PosColors.body)),
                      ],
                    ),
                  ),
                  if (widget.onOpenCustomer != null)
                    const Icon(Icons.arrow_forward_ios_rounded,
                        size: 13, color: PosColors.emerald),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PosText.body(12.5,
                            color: PosColors.ink, weight: FontWeight.w600)),
                  ),
                  Text('x${item.qty}',
                      style: PosText.body(11.5, color: PosColors.muted)),
                  const SizedBox(width: 12),
                  Text('₹${item.lineTotal.toStringAsFixed(0)}',
                      style: PosText.body(12.5,
                          color: PosColors.ink, weight: FontWeight.w700)),
                ],
              ),
            ),
          const Divider(height: 18, color: PosColors.borderLight),
          _kv('Subtotal', '₹${order.subtotalAmount.toStringAsFixed(2)}'),
          if (order.serviceCharge > 0)
            _kv('Service Charge', '₹${order.serviceCharge.toStringAsFixed(2)}'),
          if (order.taxAmount > 0)
            _kv('GST', '₹${order.taxAmount.toStringAsFixed(2)}'),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total',
                  style: PosText.body(14,
                      color: PosColors.ink, weight: FontWeight.w700)),
              Text('₹${order.totalAmount.toStringAsFixed(2)}',
                  style: PosText.display(20, color: PosColors.emerald)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.sidebarDeep,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999)),
            ),
            onPressed: _printing ? null : () => _printCustomerBill(order),
            icon: _printing
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.print_outlined, size: 16),
            label: const Text('Print',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: PosText.body(12, color: PosColors.muted)),
            Text(v,
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w600)),
          ],
        ),
      );
}
