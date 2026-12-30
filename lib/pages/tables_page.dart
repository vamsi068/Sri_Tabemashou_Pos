import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosTablesPage extends StatefulWidget {
  const PosTablesPage({
    super.key,
    required this.controller,
    required this.onStartTableBill,
  });

  final PosController controller;
  final void Function(String tableLabel) onStartTableBill;

  @override
  State<PosTablesPage> createState() => _PosTablesPageState();
}

class _PosTablesPageState extends State<PosTablesPage> {
  String _filter = 'All';
  String? _selectedTableId;
  int _selectedGuests = 2;
  String _selectedServer = 'Auto-assign';

  Future<void> _seatGuests(PosTableModel t) async {
    await widget.controller.updateTable(
      table: t,
      status: 'Occupied',
      guestCount: _selectedGuests.clamp(1, 24),
      assignedServer:
          _selectedServer == 'Auto-assign' ? '' : _selectedServer,
      activeOrderRef: 'Walk-in',
      activeAmount: 0,
      reservationName: '',
      reservationTime: '',
      reservationNotes: '',
    );
    widget.onStartTableBill(t.label);
  }

  Future<void> _setTableStatus(PosTableModel t, String nextStatus) async {
    await widget.controller.updateTable(
      table: t,
      status: nextStatus,
      guestCount: nextStatus == 'Free' || nextStatus == 'Cleaning'
          ? 0
          : t.guestCount,
      activeOrderRef: nextStatus == 'Free' ? '' : t.activeOrderRef,
      activeAmount: nextStatus == 'Free' ? 0 : t.activeAmount,
      assignedServer: nextStatus == 'Free' ? '' : t.assignedServer,
      reservationName: nextStatus == 'Free' ? '' : t.reservationName,
      reservationTime: nextStatus == 'Free' ? '' : t.reservationTime,
      reservationNotes: nextStatus == 'Free' ? '' : t.reservationNotes,
    );
  }

  Future<void> _showReserveDialog(PosTableModel t) async {
    final nameCtrl = TextEditingController(text: t.reservationName);
    final timeCtrl = TextEditingController(
      text: t.reservationTime.isNotEmpty ? t.reservationTime : '7:30 PM',
    );
    final notesCtrl = TextEditingController(text: t.reservationNotes);
    int guests = t.guestCount > 0 ? t.guestCount : t.seats.clamp(2, 6);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Reserve Table ${t.label}',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: _deco('Guest / Family Name'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: timeCtrl,
                        decoration: _deco('Time (e.g., 8:00 PM)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 110,
                      child: DropdownButtonFormField<int>(
                        initialValue: guests.clamp(1, 12),
                        decoration: _deco('Guests'),
                        items: [1, 2, 3, 4, 5, 6, 8, 10, 12]
                            .map((g) => DropdownMenuItem(
                                value: g, child: Text('$g')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDlg(() => guests = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: _deco('Occasion / Notes (Birthday, Window...)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
              onPressed: () async {
                await widget.controller.updateTable(
                  table: t,
                  status: 'Reserved',
                  guestCount: guests,
                  reservationName: nameCtrl.text.trim().isEmpty
                      ? 'Reserved Guest'
                      : nameCtrl.text.trim(),
                  reservationTime: timeCtrl.text.trim(),
                  reservationNotes: notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save Reservation'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    timeCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showAddTableDialog() async {
    final labelCtrl = TextEditingController(
      text: '${widget.controller.tables.length + 1}',
    );
    final seatsCtrl = TextEditingController(text: '4');
    String zone = 'Main Hall';
    String floor = 'Ground Floor';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: PosColors.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Add New Table',
              style: PosText.display(18, color: PosColors.ink)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: _deco('Table Number / Label (e.g., 13)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: seatsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: _deco('Seats'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: zone,
                  decoration: _deco('Zone / Location'),
                  items: const ['Window', 'Main Hall', 'Patio', 'Bar', 'Private']
                      .map((z) => DropdownMenuItem(value: z, child: Text(z)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => zone = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: floor,
                  decoration: _deco('Floor'),
                  items: const ['Ground Floor', 'First Floor', 'Terrace']
                      .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => floor = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald),
              onPressed: () async {
                final lbl = labelCtrl.text.trim();
                if (lbl.isEmpty) return;
                final t = PosTableModel(
                  id: 'T-$lbl-${DateTime.now().millisecondsSinceEpoch % 1000}',
                  label: lbl,
                  seats: (int.tryParse(seatsCtrl.text.trim()) ?? 4)
                      .clamp(1, 24),
                  zone: zone,
                  floorName: floor,
                  status: 'Free',
                  guestCount: 0,
                  activeOrderRef: '',
                  activeAmount: 0,
                  sortOrder: widget.controller.tables.length + 1,
                );
                await widget.controller.saveTable(t);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Add Table'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    seatsCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.tables;
    final freeCount = all.where((t) => t.isFree).length;
    final occCount =
        all.where((t) => t.normalizedStatus == 'Occupied' || t.normalizedStatus == 'Billed').length;
    final resCount = all.where((t) => t.normalizedStatus == 'Reserved').length;
    final cleanCount =
        all.where((t) => t.normalizedStatus == 'Cleaning').length;

    final filtered = all.where((t) {
      return switch (_filter) {
        'Free' => t.isFree,
        'Occupied' =>
          t.normalizedStatus == 'Occupied' || t.normalizedStatus == 'Billed',
        'Reserved' => t.normalizedStatus == 'Reserved',
        'Cleaning' => t.normalizedStatus == 'Cleaning',
        _ => true,
      };
    }).toList();

    final selected =
        all.where((t) => t.id == _selectedTableId).firstOrNull ??
            (filtered.isNotEmpty ? filtered.first : null);
    final occupancyPct =
        all.isEmpty ? 0 : ((occCount / all.length) * 100).round();
    final isCompact = MediaQuery.sizeOf(context).width < 1100;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4 KPI Cards matching Tables mockup (teal, green + bar, amber + bar, coral)
          LayoutBuilder(builder: (context, box) {
            final cols =
                box.maxWidth < 640 ? 1 : (box.maxWidth < 1080 ? 2 : 4);
            final w = (box.maxWidth - (cols - 1) * 14) / cols;
            final freePct =
                all.isEmpty ? 0 : ((freeCount / all.length) * 100).round();
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.table_restaurant_outlined,
                    label: 'Total Tables',
                    value: '${all.length}',
                    subtext: 'Indoor • Main • Private',
                    accentColor: PosColors.emerald,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.person_outline_rounded,
                    label: 'Available',
                    value: '$freeCount',
                    badgeText: '$freePct% free now',
                    subtext: '',
                    accentColor: const Color(0xFF2FA873),
                    progress: all.isEmpty ? 0 : freeCount / all.length,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.chair_outlined,
                    label: 'Occupied',
                    value: '$occCount',
                    subtext: '$occupancyPct% occupancy',
                    accentColor: const Color(0xFFD69A2D),
                    progress: all.isEmpty ? 0 : occCount / all.length,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: PosKpiCard(
                    icon: Icons.event_available_outlined,
                    label: 'Reserved',
                    value: '$resCount',
                    subtext: '$cleanCount cleaning',
                    accentColor: const Color(0xFFE05A47),
                    progress: all.isEmpty ? 0 : resCount / all.length,
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 16),
          if (isCompact) ...[
            _buildTablesGridCard(
              allCount: all.length,
              freeCount: freeCount,
              occCount: occCount,
              resCount: resCount,
              cleanCount: cleanCount,
              occupancyPct: occupancyPct,
              filtered: filtered,
              selected: selected,
            ),
            if (selected != null) ...[
              const SizedBox(height: 16),
              _buildTableDetailsPanel(selected),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 8,
                  child: _buildTablesGridCard(
                    allCount: all.length,
                    freeCount: freeCount,
                    occCount: occCount,
                    resCount: resCount,
                    cleanCount: cleanCount,
                    occupancyPct: occupancyPct,
                    filtered: filtered,
                    selected: selected,
                  ),
                ),
                const SizedBox(width: 18),
                SizedBox(
                  width: 340,
                  child: selected != null
                      ? _buildTableDetailsPanel(selected)
                      : PosCard(
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Text('Select a table to manage seating.',
                                style:
                                    PosText.body(13, color: PosColors.muted)),
                          ),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTablesGridCard({
    required int allCount,
    required int freeCount,
    required int occCount,
    required int resCount,
    required int cleanCount,
    required int occupancyPct,
    required List<PosTableModel> filtered,
    required PosTableModel? selected,
  }) {
    final filters = [
      ('All', allCount),
      ('Free', freeCount),
      ('Occupied', occCount),
      ('Reserved', resCount),
      ('Cleaning', cleanCount),
    ];

    return PosCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Floor Layout',
                      style: PosText.display(20, color: PosColors.ink)),
                  Text('Tap a table to view details • $allCount tables live',
                      style: PosText.body(11.5, color: PosColors.muted)),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final f in filters)
                    ChoiceChip(
                      label: Text('${f.$1} (${f.$2})'),
                      selected: _filter == f.$1,
                      selectedColor: PosColors.emerald,
                      backgroundColor: PosColors.canvas,
                      side: const BorderSide(color: PosColors.border),
                      labelStyle: PosText.body(12,
                          color: _filter == f.$1
                              ? Colors.white
                              : PosColors.ink,
                          weight: FontWeight.w600),
                      onSelected: (_) => setState(() => _filter = f.$1),
                    ),
                  OutlinedButton.icon(
                    onPressed: _showAddTableDialog,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Table'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      side: const BorderSide(color: PosColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _legendDot(PosColors.successText, 'Free — ready to seat'),
                  _legendDot(PosColors.dangerText, 'Occupied — in service'),
                  _legendDot(PosColors.warningText, 'Reserved — upcoming'),
                  _legendDot(PosColors.infoText, 'Cleaning'),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Occupancy $occupancyPct%',
                      style: PosText.body(12,
                          color: PosColors.ink, weight: FontWeight.w700)),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 80,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (occupancyPct / 100.0).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: PosColors.borderLight,
                        color: PosColors.emerald,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'No tables match this filter. Tap "+ Add Table" or run pos_schema_and_rls.sql to seed tables.',
                  textAlign: TextAlign.center,
                  style: PosText.body(13, color: PosColors.muted),
                ),
              ),
            )
          else
            LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth < 460
                  ? 1
                  : (box.maxWidth < 720
                      ? 2
                      : (box.maxWidth < 960 ? 3 : 4));
              final cardW = (box.maxWidth - (cols - 1) * 14) / cols;
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: filtered.map((t) {
                  final st = t.normalizedStatus;
                  final isSel = selected?.id == t.id;
                  final bgTint = switch (st) {
                    'Occupied' || 'Billed' => const Color(0xFFFDF2D6),
                    'Reserved' => const Color(0xFFFDE6E6),
                    'Cleaning' => const Color(0xFFEEECE8),
                    _ => const Color(0xFFE4F4EB),
                  };
                  return SizedBox(
                    width: cardW,
                    child: InkWell(
                      onTap: () => setState(() {
                        _selectedTableId = t.id;
                        _selectedGuests =
                            t.guestCount > 0 ? t.guestCount : t.seats.clamp(2, 6);
                      }),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: bgTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSel
                                ? PosColors.emerald
                                : PosColors.border.withValues(alpha: 0.7),
                            width: isSel ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text('Table',
                                        style: PosText.body(11,
                                            color: PosColors.muted)),
                                    Text(t.label,
                                        style: PosText.display(26,
                                            color: PosColors.ink)),
                                  ],
                                ),
                                PosStatusBadge(label: st, showDot: true),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('${t.seats} Seats • ${t.zone}',
                                style: PosText.body(12,
                                    color: PosColors.ink,
                                    weight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            if (st == 'Occupied' || st == 'Billed')
                              Text(
                                '${t.guestCount} Guests${t.assignedServer.isNotEmpty ? ' • ${t.assignedServer}' : ''}${t.activeAmount > 0 ? ' • ₹${t.activeAmount.toStringAsFixed(0)}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(11.5,
                                    color: PosColors.body),
                              )
                            else if (st == 'Reserved')
                              Text(
                                '${t.reservationName.isNotEmpty ? t.reservationName : 'Reserved'}${t.reservationTime.isNotEmpty ? ' • ${t.reservationTime}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PosText.body(11.5,
                                    color: PosColors.warningText,
                                    weight: FontWeight.w500),
                              )
                            else
                              Text(t.floorName,
                                  style: PosText.body(11.5,
                                      color: PosColors.muted)),
                            const SizedBox(height: 12),
                            if (t.isFree)
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: PosColors.emerald,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 9),
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10)),
                                ),
                                onPressed: () => _seatGuests(t),
                                child: const Text('Seat Guests',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              )
                            else if (st == 'Reserved')
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: PosColors.warningText,
                                  side: BorderSide(
                                      color: PosColors.warningText
                                          .withValues(alpha: 0.4)),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 9),
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10)),
                                ),
                                onPressed: () => _seatGuests(t),
                                child: const Text('Check-In Guests',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              )
                            else
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: PosColors.ink,
                                  backgroundColor: PosColors.surface,
                                  side: const BorderSide(
                                      color: PosColors.border),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 9),
                                  shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(10)),
                                ),
                                onPressed: () =>
                                    widget.onStartTableBill(t.label),
                                child: const Text('View / Add Order',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTableDetailsPanel(PosTableModel t) {
    final servers = <String>[
      'Auto-assign',
      ...widget.controller.staffMembers
          .where((s) => s.isActive)
          .map((s) => s.fullName),
    ];
    if (!servers.contains(_selectedServer)) _selectedServer = 'Auto-assign';

    return PosCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('Table Details',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosText.display(17, color: PosColors.ink)),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: PosColors.emerald,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Table ${t.label}',
                    style: PosText.body(11,
                        color: Colors.white, weight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 135,
            decoration: BoxDecoration(
              color: PosColors.tealSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PosColors.tealBorder),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(t.zone,
                    style: PosText.body(11,
                        color: PosColors.emerald, weight: FontWeight.w600)),
                const SizedBox(height: 6),
                Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PosColors.surface,
                    border: Border.all(color: PosColors.emerald, width: 2),
                  ),
                  child: Text(t.label,
                      style: PosText.display(22, color: PosColors.ink)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _kv('Status', t.normalizedStatus),
          _kv('Seats', '${t.seats} Guests'),
          _kv('Location', t.zone),
          _kv('Floor', t.floorName),
          if (t.assignedServer.isNotEmpty) _kv('Server', t.assignedServer),
          if (t.reservationName.isNotEmpty)
            _kv('Reservation', '${t.reservationName} (${t.reservationTime})'),
          const Divider(height: 22, color: PosColors.borderLight),
          Text('Seating Options',
              style: PosText.body(12,
                  color: PosColors.ink, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [2, 3, 4, 6].map((g) {
              final sel = _selectedGuests == g;
              return ChoiceChip(
                label: Text(g == 6 ? '5+' : '$g Guests'),
                selected: sel,
                selectedColor: PosColors.emerald,
                backgroundColor: PosColors.canvas,
                labelStyle: PosText.body(11.5,
                    color: sel ? Colors.white : PosColors.ink,
                    weight: FontWeight.w600),
                onSelected: (_) => setState(() => _selectedGuests = g),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('Server (from Supabase Staff)',
              style: PosText.body(12,
                  color: PosColors.ink, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: ValueKey('srv_$_selectedServer'),
            initialValue: _selectedServer,
            decoration: _deco('Assign Server'),
            items: servers
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedServer = v);
            },
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PosColors.emerald,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
            onPressed: () => _seatGuests(t),
            child: Text(
              t.isFree ? 'Seat Guests  →' : 'Open Table Bill  →',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: PosColors.ink,
              side: const BorderSide(color: PosColors.border),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
            onPressed: () => _showReserveDialog(t),
            icon: const Icon(Icons.event_available_outlined, size: 16),
            label: const Text('Mark as Reserved'),
          ),
          if (!t.isFree) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _setTableStatus(t, 'Cleaning'),
                    child: const Text('Cleaning'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: PosColors.successText),
                    onPressed: () => _setTableStatus(t, 'Free'),
                    child: const Text('Mark Free'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: PosText.body(12.5, color: PosColors.muted)),
            Text(v,
                style: PosText.body(12.5,
                    color: PosColors.ink, weight: FontWeight.w600)),
          ],
        ),
      );

  Widget _legendDot(Color color, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 6),
          Text(text, style: PosText.body(11.5, color: PosColors.body)),
        ],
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
