import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosCustomersPage extends StatefulWidget {
  const PosCustomersPage({
    super.key,
    required this.controller,
    required this.searchQuery,
    required this.onNewOrderForCustomer,
    this.openCustomerName,
    this.openCustomerPhone,
    this.openCustomerNonce = 0,
  });

  final PosController controller;
  final String searchQuery;
  final VoidCallback onNewOrderForCustomer;
  final String? openCustomerName;
  final String? openCustomerPhone;
  final int openCustomerNonce;

  @override
  State<PosCustomersPage> createState() => _PosCustomersPageState();
}

class _PosCustomersPageState extends State<PosCustomersPage> {
  String _tierFilter = 'All';
  String _sortBy = 'Most Visited';
  PosCustomerModel? _activeProfile;
  String _profileTab = 'Overview'; // Overview | Order History | Loyalty | Notes
  int _handledOpenNonce = 0;

  @override
  void initState() {
    super.initState();
    _consumeOpenRequest();
  }

  @override
  void didUpdateWidget(covariant PosCustomersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openCustomerNonce != _handledOpenNonce) {
      _consumeOpenRequest();
    }
  }

  void _consumeOpenRequest() {
    if (widget.openCustomerNonce <= 0) return;
    _handledOpenNonce = widget.openCustomerNonce;
    final reqName = (widget.openCustomerName ?? '').trim();
    final reqPhone = (widget.openCustomerPhone ?? '').trim();
    if (reqName.isEmpty && reqPhone.isEmpty) return;

    final cleanPhone = reqPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final found = widget.controller.customers.where((g) {
      final gp = g.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.isNotEmpty && gp.isNotEmpty && gp == cleanPhone) {
        return true;
      }
      return reqName.isNotEmpty &&
          g.fullName.toLowerCase() == reqName.toLowerCase();
    }).firstOrNull;

    if (found != null) {
      _activeProfile = found;
      _profileTab = 'Overview';
      return;
    }

    // Build a live profile from order history if guest isn't in pos_customers yet
    final orders = _ordersForGuest(reqName, reqPhone);
    final spent = orders.fold<double>(0, (s, o) => s + o.totalAmount);
    _activeProfile = PosCustomerModel(
      id: 'GUEST-${cleanPhone.isNotEmpty ? cleanPhone : reqName.hashCode}',
      fullName: reqName.isEmpty ? 'Walk-in Guest' : reqName,
      phone: reqPhone,
      email: '',
      tier: spent >= 5000
          ? 'Gold'
          : (spent >= 1500 ? 'Silver' : 'New'),
      loyaltyPoints: (spent / 20).floor(),
      pointsRedeemed: 0,
      visitsCount: orders.length,
      totalSpent: spent,
      lastVisitAt: orders.isNotEmpty ? orders.first.createdAt : null,
    );
    _profileTab = 'Overview';
  }

  List<PosOrder> _ordersForGuest(String name, String phone) {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final lowerName = name.trim().toLowerCase();
    return widget.controller.orders.where((o) {
      final op = o.customerPhone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.isNotEmpty && op.isNotEmpty && op == cleanPhone) {
        return true;
      }
      return lowerName.isNotEmpty &&
          o.customerName.trim().toLowerCase() == lowerName;
    }).toList();
  }

  String _fmtDate(DateTime? dt) {
    if (dt == null) return '—';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      final m = dt.minute.toString().padLeft(2, '0');
      return 'Today • $h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
    }
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _fmtIsoDate(DateTime? dt, {bool withTime = false}) {
    if (dt == null) return '—';
    final y = dt.year.toString();
    final mo = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    if (!withTime) return '$y-$mo-$d';
    final h = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return '$y-$mo-$d, $h:$mi';
  }

  Future<void> _showCustomerDialog({PosCustomerModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final prefCtrl = TextEditingController(text: existing?.preferences ?? '');
    final bdayCtrl = TextEditingController(text: existing?.birthday ?? '');
    String tier = existing?.tier ?? 'New';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
              existing == null ? 'Add Customer' : 'Edit Customer Profile',
              style: PosText.display(20, color: PosColors.ink)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameCtrl, decoration: _deco('Full Name *')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: _deco('Phone (+91...) *')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _deco('Email (optional)')),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: tier,
                          isExpanded: true,
                          decoration: _deco('Loyalty Tier'),
                          items: const ['New', 'Bronze', 'Silver', 'Gold', 'VIP']
                              .map((t) =>
                                  DropdownMenuItem(value: t, child: Text(t)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setDlg(() => tier = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                            controller: bdayCtrl,
                            decoration: _deco('Birthday (e.g., 14 Mar)')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                      controller: prefCtrl,
                      decoration: _deco(
                          'Preferences / Notes (e.g., Window seat, Less spicy)')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    phoneCtrl.text.trim().isEmpty) {
                  return;
                }
                final model = PosCustomerModel(
                  id: (existing != null && !existing.id.startsWith('GUEST-'))
                      ? existing.id
                      : 'CUST-${DateTime.now().millisecondsSinceEpoch % 100000}',
                  fullName: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  tier: tier,
                  loyaltyPoints: existing?.loyaltyPoints ?? 0,
                  pointsRedeemed: existing?.pointsRedeemed ?? 0,
                  visitsCount: existing?.visitsCount ?? 0,
                  totalSpent: existing?.totalSpent ?? 0,
                  preferences: prefCtrl.text.trim(),
                  birthday: bdayCtrl.text.trim(),
                );
                await widget.controller.saveCustomer(model);
                if (mounted && _activeProfile != null) {
                  setState(() => _activeProfile = model);
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Customer'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    prefCtrl.dispose();
    bdayCtrl.dispose();
  }

  Future<void> _addPoints(PosCustomerModel c, int delta) async {
    final updated =
        c.copyWith(loyaltyPoints: (c.loyaltyPoints + delta).clamp(0, 999999));
    await widget.controller.saveCustomer(updated);
    if (mounted) {
      setState(() {
        if (_activeProfile?.id == c.id) _activeProfile = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added +$delta loyalty points to ${c.fullName}!'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _quickCopyAction(String label, String value) {
    if (value.trim().isNotEmpty) {
      Clipboard.setData(ClipboardData(text: value.trim()));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value.trim().isEmpty
            ? 'No contact info saved yet — tap Edit Customer to add.'
            : '$label ready ($value copied to clipboard).'),
        backgroundColor: PosColors.emerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final all = c.customers;

    // If a customer profile is open (clicked from Directory OR from Order Details), show full Profile Page!
    if (_activeProfile != null) {
      final refreshed = all
              .where((g) =>
                  g.id == _activeProfile!.id ||
                  (g.phone.isNotEmpty && g.phone == _activeProfile!.phone))
              .firstOrNull ??
          _activeProfile!;
      return _buildFullProfileScreen(refreshed);
    }

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = all.where((g) {
      final tierOk = switch (_tierFilter) {
        'VIP' => g.tier == 'VIP',
        'Loyalty' => g.loyaltyPoints > 0 || g.tier != 'New',
        'New' => g.tier == 'New',
        _ => true,
      };
      final qOk = q.isEmpty ||
          g.fullName.toLowerCase().contains(q) ||
          g.phone.toLowerCase().contains(q) ||
          g.email.toLowerCase().contains(q);
      return tierOk && qOk;
    }).toList();

    if (_sortBy == 'Most Visited') {
      filtered.sort((a, b) => b.visitsCount.compareTo(a.visitsCount));
    } else if (_sortBy == 'Top Spend') {
      filtered.sort((a, b) => b.totalSpent.compareTo(a.totalSpent));
    } else {
      filtered.sort((a, b) => a.fullName.compareTo(b.fullName));
    }

    final loyaltyCount =
        all.where((g) => g.loyaltyPoints > 0 || g.tier != 'New').length;
    final totalVisits = all.fold<int>(0, (s, g) => s + g.visitsCount);
    final totalSpentAll = all.fold<double>(0, (s, g) => s + g.totalSpent);
    final avgSpendPerVisit =
        totalVisits > 0 ? totalSpentAll / totalVisits : 0.0;
    final totalRedeemed = all.fold<int>(0, (s, g) => s + g.pointsRedeemed);
    final loyalSpend = all
        .where((g) => g.tier == 'VIP' || g.tier == 'Gold' || g.tier == 'Silver')
        .fold<double>(0, (s, g) => s + g.totalSpent);
    final loyalShare =
        totalSpentAll > 0 ? ((loyalSpend / totalSpentAll) * 100).round() : 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 KPI Cards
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
                    icon: Icons.groups_outlined,
                    label: 'Total Customers',
                    value: '${all.length}',
                    badgeText: 'Live',
                    subtext: 'guest profiles',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.favorite_outline_rounded,
                    label: 'Loyalty Members',
                    value: '$loyaltyCount',
                    badgeText: all.isEmpty
                        ? '0%'
                        : '${((loyaltyCount / all.length) * 100).round()}% of total',
                    subtext: 'enrolled',
                    accentColor: const Color(0xFFE05A47),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.star_outline_rounded,
                    label: 'Avg. Spend / Visit',
                    value: '₹${avgSpendPerVisit.toStringAsFixed(0)}',
                    subtext: '$totalVisits total visits',
                    accentColor: const Color(0xFFD69A2D),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.card_giftcard_outlined,
                    label: 'Points Redeemed',
                    value: '$totalRedeemed pts',
                    subtext: '₹${(totalRedeemed * 0.5).toStringAsFixed(0)} value',
                    accentColor: const Color(0xFF28A473),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          // Full-width Customer List fitting edge-to-edge (zero empty space!)
          _buildCustomerListCard(filtered, all.length),
          const SizedBox(height: 14),
          _loyaltyBanner(loyalShare),
        ],
      ),
    );
  }

  Widget _buildCustomerListCard(
    List<PosCustomerModel> list,
    int totalCount,
  ) =>
      PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Customer List',
                        style: PosText.display(18, color: PosColors.ink)),
                    Text('$totalCount guests • Tap any customer to view full profile',
                        style: PosText.body(11.5, color: PosColors.muted)),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final f in const ['All', 'VIP', 'Loyalty', 'New'])
                      ChoiceChip(
                        label: Text(f),
                        selected: _tierFilter == f,
                        selectedColor: PosColors.emerald,
                        backgroundColor: PosColors.surfaceWarm,
                        side: const BorderSide(color: PosColors.border),
                        labelStyle: PosText.body(11.5,
                            color: _tierFilter == f
                                ? Colors.white
                                : PosColors.ink,
                            weight: FontWeight.w600),
                        onSelected: (_) => setState(() => _tierFilter = f),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: PosColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: PosColors.border),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _sortBy,
                          isDense: true,
                          items: const ['Most Visited', 'Top Spend', 'Name']
                              .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text('Sort: $s',
                                        style: PosText.body(11.5,
                                            color: PosColors.ink,
                                            weight: FontWeight.w600)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _sortBy = v);
                          },
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: PosColors.emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _showCustomerDialog(),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text('Add Customer'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 42),
                child: Center(
                  child: Text(
                    'No customers yet.\nTap "+ Add Customer" or place an order with a guest phone number to track automatically.',
                    textAlign: TextAlign.center,
                    style: PosText.body(12.5, color: PosColors.muted),
                  ),
                ),
              )
            else
              LayoutBuilder(builder: (context, box) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: box.maxWidth),
                    child: DataTable(
                      showCheckboxColumn: false,
                      headingRowHeight: 36,
                      dataRowMinHeight: 56,
                      dataRowMaxHeight: 64,
                      horizontalMargin: 12,
                      columnSpacing: 22,
                      columns: const [
                        DataColumn(
                            label: Text('CUSTOMER',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('CONTACT',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('VISITS',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('TOTAL SPENT',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('LOYALTY',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('LAST VISIT',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                        DataColumn(
                            label: Text('ACTION',
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: PosColors.muted))),
                      ],
                      rows: list.map((g) {
                        return DataRow(
                          onSelectChanged: (_) => setState(() {
                            _activeProfile = g;
                            _profileTab = 'Overview';
                          }),
                          cells: [
                            DataCell(Row(
                              children: [
                                CircleAvatar(
                                  radius: 17,
                                  backgroundColor: g.tier == 'VIP'
                                      ? PosColors.warningBg
                                      : PosColors.tealSoft,
                                  child: Text(g.initials,
                                      style: PosText.body(11.5,
                                          color: g.tier == 'VIP'
                                              ? PosColors.goldDark
                                              : PosColors.emerald,
                                          weight: FontWeight.w700)),
                                ),
                                const SizedBox(width: 10),
                                Text(g.fullName,
                                    style: PosText.body(13,
                                        color: PosColors.sidebarDeep,
                                        weight: FontWeight.w700)),
                                const SizedBox(width: 6),
                                PosStatusBadge(label: g.tier),
                              ],
                            )),
                            DataCell(Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.phone,
                                    style: PosText.body(12.5,
                                        color: PosColors.ink,
                                        weight: FontWeight.w500)),
                                if (g.email.isNotEmpty)
                                  Text(g.email,
                                      style: PosText.body(10.5,
                                          color: PosColors.muted)),
                              ],
                            )),
                            DataCell(Text('${g.visitsCount} visits',
                                style: PosText.body(12.5, color: PosColors.ink))),
                            DataCell(Text('₹${g.totalSpent.toStringAsFixed(0)}',
                                style: PosText.body(13,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700))),
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: PosColors.warningBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${g.tier} • ${g.loyaltyPoints} pts',
                                style: PosText.body(11,
                                    color: PosColors.goldDark,
                                    weight: FontWeight.w700),
                              ),
                            )),
                            DataCell(Text(_fmtDate(g.lastVisitAt),
                                style: PosText.body(12, color: PosColors.muted))),
                            DataCell(OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: PosColors.emerald,
                                side:
                                    const BorderSide(color: PosColors.tealBorder),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                minimumSize: const Size(0, 30),
                              ),
                              onPressed: () => setState(() {
                                _activeProfile = g;
                                _profileTab = 'Overview';
                              }),
                              child: const Text('Profile →',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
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

  // Full-Page Customer Profile View (matching user's uploaded Customer Profile mockup!)
  Widget _buildFullProfileScreen(PosCustomerModel g) {
    final orders = _ordersForGuest(g.fullName, g.phone);
    final totalOrders =
        orders.length > g.visitsCount ? orders.length : g.visitsCount;
    final orderSum = orders.fold<double>(0, (s, o) => s + o.totalAmount);
    final totalSpend = orderSum > g.totalSpent ? orderSum : g.totalSpent;
    final avgOrderVal = totalOrders > 0 ? totalSpend / totalOrders : 0.0;

    final sortedByDate = [...orders]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final firstOrderDate =
        sortedByDate.isNotEmpty ? sortedByDate.first.createdAt : g.lastVisitAt;
    final lastOrderDate =
        sortedByDate.isNotEmpty ? sortedByDate.last.createdAt : g.lastVisitAt;

    // Favorite items & favorite category computed live from real orders
    final itemCounts = <String, int>{};
    final catCounts = <String, int>{};
    for (final o in orders) {
      for (final item in o.items) {
        itemCounts[item.name] = (itemCounts[item.name] ?? 0) + item.qty;
        final cat = widget.controller.menuItems
                .where((m) => m.name == item.name)
                .firstOrNull
                ?.category ??
            'Menu';
        catCounts[cat] = (catCounts[cat] ?? 0) + item.qty;
      }
    }
    final favItems = itemCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final favCat = (catCounts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .firstOrNull
        ?.key ??
        '—';

    final ptsToPlatinum = (500 - g.loyaltyPoints).clamp(0, 500);
    final isCompact = MediaQuery.sizeOf(context).width < 980;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Navigation Bar: "← Back to Customer Directory" + X close
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: PosColors.emerald,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                ),
                onPressed: () => setState(() => _activeProfile = null),
                icon: const Icon(Icons.arrow_back_rounded, size: 17),
                label: Text('Back to Customer Directory',
                    style: PosText.body(13,
                        color: PosColors.emerald, weight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: 'Close profile',
                onPressed: () => setState(() => _activeProfile = null),
                icon: const Icon(Icons.close_rounded, color: PosColors.body),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Header Profile Card (3-column matching mockup: Avatar/Info | Key Stats | Quick Actions)
          PosCard(
            padding: const EdgeInsets.all(22),
            child: isCompact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _profileIdentityColumn(g),
                      const Divider(height: 24, color: PosColors.borderLight),
                      _profileKeyStatsColumn(
                        totalSpend: totalSpend,
                        totalOrders: totalOrders,
                        firstOrder: firstOrderDate,
                        lastOrder: lastOrderDate,
                      ),
                      const Divider(height: 24, color: PosColors.borderLight),
                      _profileQuickActionsColumn(g),
                    ],
                  )
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 4, child: _profileIdentityColumn(g)),
                        const VerticalDivider(
                            width: 32, color: PosColors.borderLight),
                        Expanded(
                          flex: 4,
                          child: _profileKeyStatsColumn(
                            totalSpend: totalSpend,
                            totalOrders: totalOrders,
                            firstOrder: firstOrderDate,
                            lastOrder: lastOrderDate,
                          ),
                        ),
                        const VerticalDivider(
                            width: 32, color: PosColors.borderLight),
                        Expanded(flex: 3, child: _profileQuickActionsColumn(g)),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 18),

          // Underline Tab Strip: Overview | Order History | Loyalty | Notes
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PosColors.border)),
            ),
            child: Wrap(
              spacing: 24,
              children: ['Overview', 'Order History', 'Loyalty', 'Notes']
                  .map((tab) {
                final sel = _profileTab == tab;
                return InkWell(
                  onTap: () => setState(() => _profileTab = tab),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 10, top: 4),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: sel ? PosColors.emerald : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Text(
                      tab,
                      style: PosText.body(
                        13.5,
                        color: sel ? PosColors.emerald : PosColors.muted,
                        weight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),

          // Tab Content
          if (_profileTab == 'Overview')
            _buildOverviewCards(
              g: g,
              totalOrders: totalOrders,
              totalSpend: totalSpend,
              avgOrderVal: avgOrderVal,
              favCat: favCat,
              lastOrderDate: lastOrderDate,
              ptsToPlatinum: ptsToPlatinum,
              favItems: favItems,
              orders: sortedByDate,
            )
          else if (_profileTab == 'Order History')
            _buildOrderHistoryTab(orders)
          else if (_profileTab == 'Loyalty')
            _buildLoyaltyTab(g, ptsToPlatinum)
          else
            _buildNotesTab(g),
        ],
      ),
    );
  }

  Widget _profileIdentityColumn(PosCustomerModel g) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: PosColors.warningBg,
            child: Text(
              g.initials,
              style: PosText.display(22,
                  color: PosColors.goldDark, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(g.fullName,
                    style: PosText.display(22, color: PosColors.ink)),
                const SizedBox(height: 6),
                if (g.phone.isNotEmpty)
                  Row(
                    children: [
                      const Icon(Icons.phone_outlined,
                          size: 14, color: PosColors.muted),
                      const SizedBox(width: 6),
                      Text(g.phone,
                          style: PosText.body(12.5, color: PosColors.body)),
                    ],
                  ),
                if (g.email.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.mail_outline_rounded,
                          size: 14, color: PosColors.muted),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(g.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(12.5, color: PosColors.body)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: PosColors.warningBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text('${g.tier} Member',
                          style: PosText.body(11,
                              color: PosColors.goldDark,
                              weight: FontWeight.w700)),
                    ),
                    const PosStatusBadge(label: 'Active'),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.ink,
                    side: const BorderSide(color: PosColors.border),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _showCustomerDialog(existing: g),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit Customer',
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _profileKeyStatsColumn({
    required double totalSpend,
    required int totalOrders,
    required DateTime? firstOrder,
    required DateTime? lastOrder,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _kvRow('Total Spend', '₹${totalSpend.toStringAsFixed(2)}', bold: true),
          const SizedBox(height: 10),
          _kvRow('Total Orders', '$totalOrders', bold: true),
          const SizedBox(height: 10),
          _kvRow('First Order', _fmtIsoDate(firstOrder)),
          const SizedBox(height: 10),
          _kvRow('Last Order', _fmtIsoDate(lastOrder, withTime: true)),
        ],
      );

  Widget _profileQuickActionsColumn(PosCustomerModel g) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Quick Actions',
              style: PosText.body(13,
                  color: PosColors.ink, weight: FontWeight.w700)),
          const SizedBox(height: 10),
          _quickBtn(Icons.sms_outlined, 'Send SMS',
              () => _quickCopyAction('SMS', g.phone)),
          const SizedBox(height: 7),
          _quickBtn(Icons.mail_outline_rounded, 'Send Email',
              () => _quickCopyAction('Email', g.email)),
          const SizedBox(height: 7),
          _quickBtn(Icons.send_outlined, 'Send WhatsApp',
              () => _quickCopyAction('WhatsApp', g.phone)),
          const SizedBox(height: 7),
          _quickBtn(Icons.note_add_outlined, 'Add Note',
              () => _showCustomerDialog(existing: g)),
        ],
      );

  Widget _quickBtn(IconData icon, String label, VoidCallback onTap) =>
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          foregroundColor: PosColors.ink,
          side: const BorderSide(color: PosColors.border),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 15, color: PosColors.body),
        label: Text(label,
            style: PosText.body(12,
                color: PosColors.ink, weight: FontWeight.w500)),
      );

  Widget _buildOverviewCards({
    required PosCustomerModel g,
    required int totalOrders,
    required double totalSpend,
    required double avgOrderVal,
    required String favCat,
    required DateTime? lastOrderDate,
    required int ptsToPlatinum,
    required List<MapEntry<String, int>> favItems,
    required List<PosOrder> orders,
  }) {
    final chartValues = orders.isEmpty
        ? <double>[0, totalSpend]
        : orders.take(6).map((o) => o.totalAmount).toList();
    final chartLabels = orders.isEmpty
        ? const ['Start', 'Now']
        : orders
            .take(6)
            .map((o) => '${o.createdAt.day}/${o.createdAt.month}')
            .toList();

    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth < 680 ? 1 : (box.maxWidth < 1100 ? 2 : 4);
      final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          // 1. Order Summary
          SizedBox(
            width: cardW,
            child: PosCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Order Summary',
                      style: PosText.display(16, color: PosColors.ink)),
                  const SizedBox(height: 14),
                  _kvRow('Total Orders', '$totalOrders', bold: true),
                  const SizedBox(height: 8),
                  _kvRow('Total Spend', '₹${totalSpend.toStringAsFixed(2)}',
                      bold: true),
                  const SizedBox(height: 8),
                  _kvRow('Average Order Value',
                      '₹${avgOrderVal.toStringAsFixed(2)}',
                      bold: true),
                  const SizedBox(height: 8),
                  _kvRow('Favorite Category', favCat),
                  const SizedBox(height: 8),
                  _kvRow('Last Order', _fmtIsoDate(lastOrderDate, withTime: true)),
                ],
              ),
            ),
          ),
          // 2. Loyalty Summary
          SizedBox(
            width: cardW,
            child: PosCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Loyalty Summary',
                      style: PosText.display(16, color: PosColors.ink)),
                  const SizedBox(height: 16),
                  Text('${g.loyaltyPoints}',
                      textAlign: TextAlign.center,
                      style: PosText.display(32,
                          color: PosColors.sidebarDeep,
                          weight: FontWeight.w800)),
                  Text('Points Available',
                      textAlign: TextAlign.center,
                      style: PosText.body(11.5, color: PosColors.muted)),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (g.loyaltyPoints / 500.0).clamp(0.04, 1.0),
                      minHeight: 6,
                      backgroundColor: PosColors.borderLight,
                      color: PosColors.gold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('$ptsToPlatinum points to reach Platinum',
                      textAlign: TextAlign.center,
                      style: PosText.body(11, color: PosColors.muted)),
                  const SizedBox(height: 14),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      side: const BorderSide(color: PosColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => setState(() => _profileTab = 'Loyalty'),
                    child: const Text('View Loyalty Details',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
          // 3. Favorite Items
          SizedBox(
            width: cardW,
            child: PosCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Favorite Items',
                      style: PosText.display(16, color: PosColors.ink)),
                  const SizedBox(height: 14),
                  if (favItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 26),
                      child: Text('No items ordered yet.',
                          textAlign: TextAlign.center,
                          style: PosText.body(12, color: PosColors.muted)),
                    )
                  else
                    for (final item in favItems.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            PosDishThumb(
                              url: widget.controller.menuItems
                                      .where((m) => m.name == item.key)
                                      .firstOrNull
                                      ?.imageUrl ??
                                  '',
                              width: 36,
                              height: 36,
                              radius: 8,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PosText.body(12.5,
                                          color: PosColors.ink,
                                          weight: FontWeight.w600)),
                                  Text('${item.value} orders',
                                      style: PosText.body(11,
                                          color: PosColors.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      side: const BorderSide(color: PosColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () =>
                        setState(() => _profileTab = 'Order History'),
                    child:
                        const Text('View All', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
          // 4. Customer Lifetime Value
          SizedBox(
            width: cardW,
            child: PosCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Customer Lifetime Value',
                      style: PosText.display(16, color: PosColors.ink)),
                  const SizedBox(height: 8),
                  Text('₹${totalSpend.toStringAsFixed(2)}',
                      style: PosText.display(22,
                          color: PosColors.successText,
                          weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  PosAreaChart(
                    values: chartValues,
                    labels: chartLabels,
                    height: 118,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildOrderHistoryTab(List<PosOrder> orders) => PosCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Order History (${orders.length})',
                style: PosText.display(17, color: PosColors.ink)),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text('No orders recorded for this guest yet.',
                    style: PosText.body(12.5, color: PosColors.muted)),
              )
            else
              for (final o in orders)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: PosColors.surfaceWarm,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PosColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${o.orderNumber} • ${_fmtIsoDate(o.createdAt, withTime: true)}',
                                style: PosText.body(12.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              o.items.map((i) => '${i.qty}x ${i.name}').join(', '),
                              style: PosText.body(11.5, color: PosColors.body),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('₹${o.totalAmount.toStringAsFixed(2)}',
                              style: PosText.body(13.5,
                                  color: PosColors.emerald,
                                  weight: FontWeight.w800)),
                          Text(o.paymentMethod,
                              style: PosText.body(10.5, color: PosColors.muted)),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      );

  Widget _buildLoyaltyTab(PosCustomerModel g, int ptsToPlatinum) => PosCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PosIllustratedBanner(
              padding: const EdgeInsets.all(18),
              radius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.controller.profile.brandName.toUpperCase()} LOYALTY',
                    style: PosText.body(10,
                        color: PosColors.goldLight,
                        weight: FontWeight.w700,
                        letterSpacing: 1.4),
                  ),
                  const SizedBox(height: 4),
                  Text('${g.tier} Member • ${g.loyaltyPoints} pts',
                      style: PosText.display(20, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(
                    'Reward value: ₹${(g.loyaltyPoints * 0.5).toStringAsFixed(0)}  •  $ptsToPlatinum pts to Platinum',
                    style: PosText.body(12.5, color: PosColors.goldLight),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: PosColors.emerald),
                  onPressed: () => _addPoints(g, 50),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add +50 Points'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addPoints(g, 100),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add +100 Points'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onNewOrderForCustomer,
                  icon: const Icon(Icons.shopping_cart_outlined, size: 16),
                  label: const Text('New POS Order'),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _buildNotesTab(PosCustomerModel g) => PosCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Guest Notes & Preferences',
                    style: PosText.display(17, color: PosColors.ink)),
                OutlinedButton.icon(
                  onPressed: () => _showCustomerDialog(existing: g),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit Notes'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (g.birthday.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Birthday: ${g.birthday}',
                    style: PosText.body(13,
                        color: PosColors.ink, weight: FontWeight.w600)),
              ),
            Text(
              g.preferences.isNotEmpty
                  ? g.preferences
                  : 'No preferences or notes recorded yet. Click "Edit Notes" to add seating or spice preferences.',
              style: PosText.body(13, color: PosColors.body),
            ),
          ],
        ),
      );

  Widget _kvRow(String k, String v, {bool bold = false}) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              k,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PosText.body(11.5, color: PosColors.muted),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            v,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: PosText.body(12,
                color: PosColors.ink,
                weight: bold ? FontWeight.w700 : FontWeight.w500),
          ),
        ],
      );

  Widget _loyaltyBanner(int loyalShare) => PosIllustratedBanner(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        radius: 14,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('お客様の声  •  LOYALTY INSIGHT',
                      style: PosText.body(10,
                          color: PosColors.goldLight,
                          weight: FontWeight.w700,
                          letterSpacing: 1.2)),
                  const SizedBox(height: 3),
                  Text(
                    'Loyal guests drive $loyalShare% of recorded customer spend at ${widget.controller.profile.brandName}',
                    style: PosText.display(15, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: PosColors.goldLight,
                backgroundColor: PosColors.sidebarDeep.withValues(alpha: 0.45),
                side: BorderSide(
                    color: PosColors.goldLight.withValues(alpha: 0.6)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
              ),
              onPressed: () => _showCustomerDialog(),
              child: const Text('Add Guest  →'),
            ),
          ],
        ),
      );

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: PosColors.canvas,
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: PosColors.border),
        ),
      );
}
