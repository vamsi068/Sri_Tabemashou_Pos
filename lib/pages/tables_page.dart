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
  String _filter = 'All Tables';

  Future<void> _seatGuests(PosTableModel t) async {
    await widget.controller.updateTable(
      table: t,
      status: 'Occupied',
      guestCount: t.seats.clamp(2, 6),
      activeOrderRef: 'Walk-in',
      activeAmount: 0,
    );
    widget.onStartTableBill(t.label);
  }

  Future<void> _freeTable(PosTableModel t) async {
    await widget.controller.updateTable(
      table: t,
      status: 'Available',
      guestCount: 0,
      activeOrderRef: '',
      activeAmount: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.tables;
    final avail = all.where((t) => t.status == 'Available').length;
    final occ = all.where((t) => t.status == 'Occupied').length;
    final billed = all.where((t) => t.status == 'Billed').length;
    final filtered = _filter == 'All Tables' ? all : all.where((t) => t.status == _filter).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _chip('All Tables', all.length),
              _chip('Available', avail),
              _chip('Occupied', occ),
              _chip('Billed', billed),
            ],
          ),
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            PosCard(
              padding: const EdgeInsets.all(36),
              child: Center(child: Text('No tables found in Supabase `pos_tables`. Run pos_schema_and_rls.sql to seed T1–T12.', style: PosText.body(13.5, color: PosColors.muted))),
            )
          else
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth < 560 ? 1 : (c.maxWidth < 880 ? 2 : (c.maxWidth < 1160 ? 3 : 4));
              final cardW = (c.maxWidth - (cols - 1) * 16) / cols;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: filtered.map((t) {
                  final isAvail = t.status == 'Available';
                  final isBilled = t.status == 'Billed';
                  return SizedBox(
                    width: cardW,
                    child: PosCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(t.label, style: PosText.display(26, color: PosColors.emerald, weight: FontWeight.w600)),
                              PosStatusBadge(label: t.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('${t.seats} Seats  •  ${t.zone}', style: PosText.body(12.5, color: PosColors.body, weight: FontWeight.w500)),
                          const SizedBox(height: 12),
                          if (isAvail)
                            Text('Ready to seat', style: PosText.body(12.5, color: PosColors.muted))
                          else ...[
                            Text('${t.guestCount} Guests', style: PosText.body(12, color: PosColors.muted)),
                            const SizedBox(height: 4),
                            Text('${t.activeOrderRef.isNotEmpty ? "${t.activeOrderRef}  •  " : ""}₹${t.activeAmount.toStringAsFixed(0)}', style: PosText.body(13, color: PosColors.emerald, weight: FontWeight.w700)),
                          ],
                          const SizedBox(height: 16),
                          if (isAvail)
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: PosColors.emerald, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                              onPressed: () => _seatGuests(t),
                              child: const Text('Seat Guests  →'),
                            )
                          else if (isBilled)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(foregroundColor: PosColors.emerald, side: const BorderSide(color: PosColors.gold), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                              onPressed: () => _freeTable(t),
                              child: const Text('Mark Paid & Free Table'),
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: PosColors.emerald, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                    onPressed: () => widget.onStartTableBill(t.label),
                                    child: const Text('Add Order'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(tooltip: 'Clear table', onPressed: () => _freeTable(t), icon: const Icon(Icons.check_circle_outline_rounded, color: PosColors.goldDark)),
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
      ),
    );
  }

  Widget _chip(String label, int count) {
    final active = _filter == label;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: active,
      selectedColor: PosColors.emerald,
      backgroundColor: PosColors.surface,
      side: const BorderSide(color: PosColors.border),
      labelStyle: PosText.body(12.5, color: active ? Colors.white : PosColors.ink, weight: FontWeight.w600),
      onSelected: (_) => setState(() => _filter = label),
    );
  }
}
