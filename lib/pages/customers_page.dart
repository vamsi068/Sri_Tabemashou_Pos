import 'package:flutter/material.dart';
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
  });

  final PosController controller;
  final String searchQuery;
  final VoidCallback onNewOrderForCustomer;

  @override
  State<PosCustomersPage> createState() => _PosCustomersPageState();
}

class _PosCustomersPageState extends State<PosCustomersPage> {
  String _tierFilter = 'All';
  String _sortBy = 'Most Visited';
  String? _selectedId;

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
                      controller: nameCtrl,
                      decoration: _deco('Full Name *')),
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
                          'Preferences (e.g., Window seat, Less spicy)')),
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
                  id: existing?.id ??
                      'CUST-${DateTime.now().millisecondsSinceEpoch % 100000}',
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
    await widget.controller.saveCustomer(
      c.copyWith(loyaltyPoints: (c.loyaltyPoints + delta).clamp(0, 999999)),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added +$delta loyalty points to ${c.fullName}!'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final all = c.customers;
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

    final selected =
        filtered.where((g) => g.id == _selectedId).firstOrNull ??
            (filtered.isNotEmpty ? filtered.first : null);

    final loyaltyCount =
        all.where((g) => g.loyaltyPoints > 0 || g.tier != 'New').length;
    final totalVisits = all.fold<int>(0, (s, g) => s + g.visitsCount);
    final totalSpentAll = all.fold<double>(0, (s, g) => s + g.totalSpent);
    final avgSpendPerVisit =
        totalVisits > 0 ? totalSpentAll / totalVisits : 0.0;
    final totalRedeemed =
        all.fold<int>(0, (s, g) => s + g.pointsRedeemed);
    final loyalSpend = all
        .where((g) => g.tier == 'VIP' || g.tier == 'Gold' || g.tier == 'Silver')
        .fold<double>(0, (s, g) => s + g.totalSpent);
    final loyalShare = totalSpentAll > 0
        ? ((loyalSpend / totalSpentAll) * 100).round()
        : 0;

    final isCompact = MediaQuery.sizeOf(context).width < 1100;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: 4 KPI Cards matching Customers mockup (teal, coral, gold, mint medallions)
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
                    subtext: 'Supabase profiles',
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

          if (isCompact) ...[
            _buildCustomerListCard(filtered, selected, all.length),
            if (selected != null) ...[
              const SizedBox(height: 16),
              _buildCustomerProfileCard(selected),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 8,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildCustomerListCard(filtered, selected, all.length),
                      const SizedBox(height: 14),
                      _loyaltyBanner(loyalShare),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 340,
                  child: selected != null
                      ? _buildCustomerProfileCard(selected)
                      : PosCard(
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Text(
                              'Add or select a customer to view their loyalty profile and order history.',
                              textAlign: TextAlign.center,
                              style: PosText.body(12.5, color: PosColors.muted),
                            ),
                          ),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCustomerListCard(
    List<PosCustomerModel> list,
    PosCustomerModel? selected,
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
                    Text('$totalCount guests • Live from Supabase',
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
                    'No customers in Supabase pos_customers yet.\nTap "+ Add Customer" or place an order with a guest phone number to track automatically.',
                    textAlign: TextAlign.center,
                    style: PosText.body(12.5, color: PosColors.muted),
                  ),
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 34,
                  dataRowMinHeight: 54,
                  dataRowMaxHeight: 62,
                  columnSpacing: 16,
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
                  ],
                  rows: list.map((g) {
                    final isSel = selected?.id == g.id;
                    return DataRow(
                      selected: isSel,
                      color: WidgetStateProperty.resolveWith(
                          (s) => isSel ? PosColors.tealSoft : null),
                      onSelectChanged: (_) =>
                          setState(() => _selectedId = g.id),
                      cells: [
                        DataCell(Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: g.tier == 'VIP'
                                  ? PosColors.warningBg
                                  : PosColors.tealSoft,
                              child: Text(g.initials,
                                  style: PosText.body(11,
                                      color: g.tier == 'VIP'
                                          ? PosColors.goldDark
                                          : PosColors.emerald,
                                      weight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 10),
                            Text(g.fullName,
                                style: PosText.body(12.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w600)),
                            const SizedBox(width: 6),
                            PosStatusBadge(label: g.tier),
                          ],
                        )),
                        DataCell(Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(g.phone,
                                style: PosText.body(12,
                                    color: PosColors.ink,
                                    weight: FontWeight.w500)),
                            if (g.email.isNotEmpty)
                              Text(g.email,
                                  style: PosText.body(10.5,
                                      color: PosColors.muted)),
                          ],
                        )),
                        DataCell(Text('${g.visitsCount} visits',
                            style: PosText.body(12, color: PosColors.ink))),
                        DataCell(Text('₹${g.totalSpent.toStringAsFixed(0)}',
                            style: PosText.body(12.5,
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
                            style: PosText.body(11.5, color: PosColors.muted))),
                      ],
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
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
              child: const Text('View Insights  →'),
            ),
          ],
        ),
      );

  Widget _buildCustomerProfileCard(PosCustomerModel g) {
    final matchingOrders = widget.controller.orders
        .where((o) =>
            o.customerPhone.replaceAll(' ', '') ==
                g.phone.replaceAll(' ', '') ||
            o.customerName.toLowerCase() == g.fullName.toLowerCase())
        .take(3)
        .toList();

    return PosCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: PosColors.emerald,
                child: Text(g.initials,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(g.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosText.display(17, color: PosColors.ink)),
                        ),
                        const SizedBox(width: 6),
                        PosStatusBadge(label: g.tier),
                      ],
                    ),
                    Text(g.phone,
                        style: PosText.body(11.5, color: PosColors.muted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit profile',
                onPressed: () => _showCustomerDialog(existing: g),
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: PosColors.emerald),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (g.email.isNotEmpty)
            _infoRow(Icons.mail_outline_rounded, g.email),
          if (g.birthday.isNotEmpty)
            _infoRow(Icons.cake_outlined, 'Birthday: ${g.birthday}'),
          if (g.preferences.isNotEmpty)
            _infoRow(Icons.favorite_border_rounded, g.preferences),
          const SizedBox(height: 12),
          // Ornate Japanese Scenic Loyalty Member Card (matching mockup!)
          PosIllustratedBanner(
            padding: const EdgeInsets.all(14),
            radius: 14,
            borderColor: PosColors.gold.withValues(alpha: 0.55),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.controller.profile.brandName.toUpperCase()} LOYALTY',
                  style: PosText.body(9.5,
                      color: PosColors.goldLight,
                      weight: FontWeight.w700,
                      letterSpacing: 1.4),
                ),
                const SizedBox(height: 4),
                Text('${g.tier} Member',
                    style: PosText.display(18, color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                  '${g.loyaltyPoints} pts  =  ₹${(g.loyaltyPoints * 0.5).toStringAsFixed(0)} reward value',
                  style: PosText.body(13,
                      color: PosColors.goldLight, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ((g.loyaltyPoints % 500) / 500.0).clamp(0.1, 1.0),
                    minHeight: 5,
                    backgroundColor: Colors.white.withValues(alpha: 0.18),
                    color: PosColors.goldLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _miniMetric('${g.visitsCount}', 'Total Visits')),
              Expanded(
                  child: _miniMetric(
                      '₹${g.totalSpent.toStringAsFixed(0)}', 'Total Spent')),
              Expanded(
                  child: _miniMetric(
                      '₹${g.avgSpend.toStringAsFixed(0)}', 'Avg. Spend')),
            ],
          ),
          const Divider(height: 22, color: PosColors.borderLight),
          Text('Recent Visits',
              style: PosText.body(12.5,
                  color: PosColors.ink, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (matchingOrders.isEmpty)
            Text('Orders placed with this phone will appear here.',
                style: PosText.body(11.5, color: PosColors.muted))
          else
            for (final o in matchingOrders)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.orderNumber,
                              style: PosText.body(12,
                                  color: PosColors.ink,
                                  weight: FontWeight.w700)),
                          Text(
                            o.items.map((i) => i.name).take(2).join(' + '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(11, color: PosColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Text('₹${o.totalAmount.toStringAsFixed(0)}',
                        style: PosText.body(12.5,
                            color: PosColors.emerald,
                            weight: FontWeight.w700)),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.ink,
                    side: const BorderSide(color: PosColors.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: widget.onNewOrderForCustomer,
                  child: const Text('New Order'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.emerald,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () => _addPoints(g, 50),
                  child: const Text('Add Points +'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          children: [
            Icon(icon, size: 14, color: PosColors.emerald),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(11.5, color: PosColors.body)),
            ),
          ],
        ),
      );

  Widget _miniMetric(String val, String label) => Column(
        children: [
          Text(val,
              style: PosText.display(16,
                  color: PosColors.ink, weight: FontWeight.w700)),
          Text(label, style: PosText.body(10.5, color: PosColors.muted)),
        ],
      );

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
}
