import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosKdsPage extends StatefulWidget {
  const PosKdsPage({
    super.key,
    required this.controller,
    required this.searchQuery,
  });

  final PosController controller;
  final String searchQuery;

  @override
  State<PosKdsPage> createState() => _PosKdsPageState();
}

class _PosKdsPageState extends State<PosKdsPage> {
  String _station = 'All';
  String _stageFilter = 'All';

  int _elapsedMins(DateTime createdAt) =>
      DateTime.now().difference(createdAt).inMinutes.clamp(0, 999);

  String _elapsedClock(DateTime createdAt) {
    final sec = DateTime.now().difference(createdAt).inSeconds.clamp(0, 5999);
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final stations = <String>[
      'All',
      ...{for (final m in c.menuItems) m.category}.take(4),
    ];
    if (!stations.contains(_station)) _station = 'All';

    final q = widget.searchQuery.trim().toLowerCase();
    final orders = c.orders.where((o) {
      final qOk = q.isEmpty ||
          o.orderNumber.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.items.any((i) => i.name.toLowerCase().contains(q));
      if (!qOk) return false;
      if (_station == 'All') return true;
      return o.items.any((item) {
        final menu = c.menuItems.where((m) => m.name == item.name).firstOrNull;
        return menu?.category == _station;
      });
    }).toList();

    final colPrep = orders
        .where((o) => o.status == 'pending' || o.status == 'preparing')
        .toList();
    final colReady = orders.where((o) => o.status == 'ready').toList();
    final colDone = orders
        .where((o) => o.status == 'served' || o.status == 'completed')
        .take(8)
        .toList();
    final delayedCount =
        colPrep.where((o) => _elapsedMins(o.createdAt) >= 15).length;

    final activeList = [...colPrep, ...colReady];
    final oldestOrder = activeList.isEmpty
        ? null
        : activeList.reduce(
            (a, b) => a.createdAt.isBefore(b.createdAt) ? a : b);
    final avgPrep = activeList.isEmpty
        ? 0
        : (activeList.fold<int>(0, (s, o) => s + _elapsedMins(o.createdAt)) /
                activeList.length)
            .round();

    final showPrep = _stageFilter == 'All' ||
        _stageFilter == 'Preparing' ||
        _stageFilter == 'Delayed';
    final showReady = _stageFilter == 'All' || _stageFilter == 'Ready';
    final showDone = _stageFilter == 'All';
    final filteredPrep = _stageFilter == 'Delayed'
        ? colPrep.where((o) => _elapsedMins(o.createdAt) >= 15).toList()
        : colPrep;

    final isCompact = MediaQuery.sizeOf(context).width < 1040;
    final onlinePrinter =
        c.printers.where((p) => p.isOnline).firstOrNull;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 4 KPI Cards matching Kitchen Display mockup (coral, gold, teal, mint medallions)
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
                          icon: Icons.room_service_outlined,
                          label: 'Active KOTs',
                          value: '${activeList.length}',
                          subtext:
                              '${colPrep.length} preparing • ${colReady.length} ready',
                          accentColor: const Color(0xFFE05A47),
                          progress: activeList.isEmpty
                              ? 0
                              : (colReady.length / activeList.length),
                        ),
                      ),
                      SizedBox(
                        width: w,
                        child: PosKpiCard(
                          icon: Icons.schedule_rounded,
                          label: 'Avg Prep Time',
                          value: '$avgPrep min',
                          subtext: 'live queue average',
                          accentColor: const Color(0xFFD69A2D),
                        ),
                      ),
                      SizedBox(
                        width: w,
                        child: PosKpiCard(
                          icon: Icons.local_fire_department_outlined,
                          label: 'Oldest Ticket',
                          value: oldestOrder != null
                              ? '${_elapsedMins(oldestOrder.createdAt)} min'
                              : '0 min',
                          subtext: oldestOrder != null
                              ? oldestOrder.orderNumber
                              : 'Queue clear',
                          accentColor: PosColors.emerald,
                        ),
                      ),
                      SizedBox(
                        width: w,
                        child: PosKpiCard(
                          icon: Icons.check_circle_outline_rounded,
                          label: 'Completed Today',
                          value: '${colDone.length}',
                          badgeText: 'Live',
                          subtext: 'served & closed',
                          accentColor: const Color(0xFF2FA873),
                        ),
                      ),
                    ],
                  );
                }),
                const SizedBox(height: 14),
                // Filter & Station Strip matching Image 8
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _stageChip('All', 'All (${activeList.length})'),
                        _stageChip('Preparing', 'Preparing (${colPrep.length})'),
                        _stageChip('Ready', 'Ready (${colReady.length})'),
                        _stageChip('Delayed', 'Delayed ($delayedCount)'),
                      ],
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final st in stations)
                          ChoiceChip(
                            label: Text(st),
                            selected: _station == st,
                            selectedColor: PosColors.emerald,
                            backgroundColor: PosColors.surface,
                            side: const BorderSide(color: PosColors.border),
                            labelStyle: PosText.body(11.5,
                                color: _station == st
                                    ? Colors.white
                                    : PosColors.ink,
                                weight: FontWeight.w600),
                            onSelected: (_) => setState(() => _station = st),
                          ),
                        const SizedBox(width: 6),
                        const PosStatusBadge(label: 'Online', showDot: true),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (isCompact) ...[
                  if (showPrep)
                    _column('PREPARING', 'In progress', PosColors.warningText,
                        filteredPrep, 'preparing'),
                  if (showReady) ...[
                    const SizedBox(height: 14),
                    _column('READY TO SERVE', 'Waiting for pickup',
                        PosColors.successText, colReady, 'ready'),
                  ],
                  if (showDone) ...[
                    const SizedBox(height: 14),
                    _column('COMPLETED', 'Recently served',
                        PosColors.emerald, colDone, 'done'),
                  ],
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showPrep)
                        Expanded(
                          child: _column('PREPARING', 'In progress',
                              PosColors.warningText, filteredPrep, 'preparing'),
                        ),
                      if (showPrep && showReady) const SizedBox(width: 14),
                      if (showReady)
                        Expanded(
                          child: _column('READY TO SERVE', 'Waiting for pickup',
                              PosColors.successText, colReady, 'ready'),
                        ),
                      if (showDone) ...[
                        const SizedBox(width: 14),
                        Expanded(
                          child: _column('COMPLETED', 'Recently served',
                              PosColors.emerald, colDone, 'done'),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          decoration: const BoxDecoration(
            color: PosColors.surface,
            border: Border(top: BorderSide(color: PosColors.border)),
          ),
          child: Wrap(
            spacing: 18,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dot(PosColors.successText, 'Under 10 min'),
                  const SizedBox(width: 12),
                  _dot(PosColors.warningText, '10-15 min'),
                  const SizedBox(width: 12),
                  _dot(PosColors.dangerText, 'Over 15 min'),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    onlinePrinter != null
                        ? 'Kitchen Printer: ${onlinePrinter.name} • Online'
                        : 'Kitchen Display Live • ${c.profile.brandName}',
                    style: PosText.body(11.5, color: PosColors.body),
                  ),
                  const SizedBox(width: 14),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.ink,
                      side: const BorderSide(color: PosColors.border),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () {
                      setState(() => _stageFilter = 'All');
                    },
                    child: const Text('Recall Completed →',
                        style: TextStyle(fontSize: 11.5)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PosColors.emerald,
                      side: const BorderSide(color: PosColors.tealBorder),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Test KOT sent to kitchen printer!'),
                          backgroundColor: PosColors.emerald,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: const Text('Print Test',
                        style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stageChip(String key, String label) {
    final active = _stageFilter == key;
    return InkWell(
      onTap: () => setState(() => _stageFilter = key),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? PosColors.emerald : PosColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: active ? PosColors.emerald : PosColors.border),
        ),
        child: Text(label,
            style: PosText.body(11.5,
                color: active ? Colors.white : PosColors.ink,
                weight: FontWeight.w600)),
      ),
    );
  }

  Widget _dot(Color color, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 5),
          Text(text, style: PosText.body(11, color: PosColors.body)),
        ],
      );

  Widget _column(
    String title,
    String sub,
    Color accent,
    List<PosOrder> list,
    String stage,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: PosText.body(12.5,
                          color: PosColors.ink,
                          weight: FontWeight.w800,
                          letterSpacing: 0.8)),
                  Text(sub, style: PosText.body(11, color: PosColors.muted)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                      width: 8,
                      height: 8,
                      decoration:
                          BoxDecoration(shape: BoxShape.circle, color: accent)),
                  const SizedBox(width: 6),
                  Text('${list.length}',
                      style: PosText.body(13,
                          color: PosColors.ink, weight: FontWeight.w800)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            PosCard(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text('No tickets here',
                    style: PosText.body(12, color: PosColors.muted)),
              ),
            )
          else
            for (final o in list) _ticketCard(o, stage),
        ],
      );

  Widget _ticketCard(PosOrder o, String stage) {
    final mins = _elapsedMins(o.createdAt);
    final isUrgent = stage == 'preparing' && mins >= 15;
    final badgeColor = stage == 'done'
        ? PosColors.neutralText
        : (stage == 'ready'
            ? PosColors.successText
            : (isUrgent ? PosColors.dangerText : PosColors.warningText));
    final firstImg = o.items.isNotEmpty
        ? (widget.controller.menuItems
                .where((m) => m.name == o.items.first.name)
                .firstOrNull
                ?.imageUrl ??
            '')
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PosColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isUrgent ? PosColors.dangerText : PosColors.border,
          width: isUrgent ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: PosColors.sidebarDeep.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(o.orderNumber,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 6),
              if (stage != 'done')
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(_elapsedClock(o.createdAt),
                      style: PosText.body(10.5,
                          color: badgeColor, weight: FontWeight.w700)),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  o.tableLabel.isNotEmpty
                      ? 'Table ${o.tableLabel}'
                      : (o.isWebOrder ? 'Web Order' : o.orderType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(11.5,
                      color: PosColors.ink, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PosDishThumb(url: firstImg, width: 40, height: 40, radius: 9),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final item in o.items)
                      Text('${item.qty}x  ${item.name}',
                          style: PosText.body(12.5,
                              color: PosColors.ink, weight: FontWeight.w600)),
                    if (o.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(o.notes,
                            style:
                                PosText.body(11, color: PosColors.warningText)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (stage == 'preparing')
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (mins / 15.0).clamp(0.15, 1.0),
                      minHeight: 5,
                      backgroundColor: PosColors.borderLight,
                      color: badgeColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.emerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 7),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () =>
                      widget.controller.advanceOrderStatus(o, 'ready'),
                  child: const Text('Bump', style: TextStyle(fontSize: 12)),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.ink,
                    side: const BorderSide(color: PosColors.border),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () =>
                      widget.controller.advanceOrderStatus(o, 'pending'),
                  child: const Text('Hold', style: TextStyle(fontSize: 12)),
                ),
              ],
            )
          else if (stage == 'ready')
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PosColors.tealSoft,
                foregroundColor: PosColors.emerald,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 9),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
              ),
              onPressed: () =>
                  widget.controller.advanceOrderStatus(o, 'served'),
              icon: const Icon(Icons.notifications_active_outlined, size: 15),
              label: const Text('Ready • Tap to Serve',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            )
          else
            Text(
              'Served • ${_formatTime(o.createdAt)} • ${o.customerName}',
              style: PosText.body(11, color: PosColors.muted),
            ),
        ],
      ),
    );
  }
}
