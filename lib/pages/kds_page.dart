import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/pos_widgets.dart';

class PosKdsPage extends StatelessWidget {
  const PosKdsPage({
    super.key,
    required this.controller,
    required this.searchQuery,
  });

  final PosController controller;
  final String searchQuery;

  String _elapsedLabel(DateTime createdAt) {
    final mins = DateTime.now().difference(createdAt).inMinutes.clamp(0, 999);
    return mins == 0 ? 'Just now' : '$mins min';
  }

  @override
  Widget build(BuildContext context) {
    final q = searchQuery.trim().toLowerCase();
    final orders = controller.orders.where((o) {
      if (q.isEmpty) return true;
      return o.orderNumber.toLowerCase().contains(q) ||
          o.customerName.toLowerCase().contains(q) ||
          o.items.any((i) => i.name.toLowerCase().contains(q));
    }).toList();

    final colNew = orders.where((o) => o.status == 'pending').toList();
    final colPrep = orders.where((o) => o.status == 'preparing').toList();
    final colReady = orders.where((o) => o.status == 'ready').toList();
    final servedToday = orders.where((o) => o.status == 'served' || o.status == 'completed').length;
    final isCompact = MediaQuery.sizeOf(context).width < 1020;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PosCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Wrap(
              spacing: 24,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 9, height: 9, decoration: const BoxDecoration(shape: BoxShape.circle, color: PosColors.successText)),
                        const SizedBox(width: 6),
                        Text('Live Kitchen Feed', style: PosText.body(12.5, color: PosColors.successText, weight: FontWeight.w700)),
                      ],
                    ),
                    Text('In Kitchen: ${colNew.length + colPrep.length}', style: PosText.body(12.5, color: PosColors.ink, weight: FontWeight.w600)),
                    Text('Ready: ${colReady.length}', style: PosText.body(12.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    Text('Served Today: $servedToday', style: PosText.body(12.5, color: PosColors.muted, weight: FontWeight.w500)),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: controller.loadAll,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Refresh KDS'),
                  style: OutlinedButton.styleFrom(foregroundColor: PosColors.emerald, side: const BorderSide(color: PosColors.border)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (isCompact) ...[
            _buildColumn(context, title: 'New', subtitle: 'Just received', accent: const Color(0xFFD98A2B), orders: colNew, nextStatus: 'preparing', actionLabel: 'Start Preparing  →'),
            const SizedBox(height: 16),
            _buildColumn(context, title: 'Preparing', subtitle: 'On the fire', accent: PosColors.emerald, orders: colPrep, nextStatus: 'ready', actionLabel: '✓ Mark Ready'),
            const SizedBox(height: 16),
            _buildColumn(context, title: 'Ready', subtitle: 'Ready to serve', accent: const Color(0xFF4F8A5B), orders: colReady, nextStatus: 'served', actionLabel: 'Serve Now'),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildColumn(context, title: 'New', subtitle: 'Just received', accent: const Color(0xFFD98A2B), orders: colNew, nextStatus: 'preparing', actionLabel: 'Start Preparing  →')),
                const SizedBox(width: 16),
                Expanded(child: _buildColumn(context, title: 'Preparing', subtitle: 'On the fire', accent: PosColors.emerald, orders: colPrep, nextStatus: 'ready', actionLabel: '✓ Mark Ready')),
                const SizedBox(width: 16),
                Expanded(child: _buildColumn(context, title: 'Ready', subtitle: 'Ready to serve', accent: const Color(0xFF4F8A5B), orders: colReady, nextStatus: 'served', actionLabel: 'Serve Now')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildColumn(
    BuildContext context, {
    required String title,
    required String subtitle,
    required Color accent,
    required List<PosOrder> orders,
    required String nextStatus,
    required String actionLabel,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: PosColors.surfaceWarm.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PosColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                      child: Text(title, style: PosText.body(12, color: Colors.white, weight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: PosText.body(11, color: PosColors.muted)),
                  ],
                ),
                CircleAvatar(
                  radius: 14,
                  backgroundColor: PosColors.surface,
                  child: Text('${orders.length}', style: PosText.body(12, color: PosColors.emerald, weight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (orders.isEmpty)
              PosCard(padding: const EdgeInsets.all(24), child: Center(child: Text('No tickets in $title', style: PosText.body(12, color: PosColors.muted))))
            else
              for (final o in orders)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: PosColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: PosColors.border)),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(height: 4, color: accent),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(o.orderNumber, style: PosText.display(17, color: PosColors.emerald, weight: FontWeight.w600)),
                                      PosStatusBadge(
                                        label: o.isWebOrder ? 'Web Order' : (o.tableLabel.isNotEmpty ? o.tableLabel : o.orderType),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(_elapsedLabel(o.createdAt), style: PosText.body(11, color: PosColors.muted, weight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final item in o.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('${item.qty}x  ${item.name}', style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w600)),
                              ),
                            if (o.notes.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(color: PosColors.surfaceWarm, borderRadius: BorderRadius.circular(8)),
                                child: Text('Note: ${o.notes}', style: PosText.body(11.5, color: PosColors.body)),
                              ),
                            ],
                            const Divider(height: 18, color: PosColors.borderLight),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${o.customerName} • ${o.customerPhone}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PosText.body(11.5, color: PosColors.muted, weight: FontWeight.w500),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () => controller.advanceOrderStatus(o, nextStatus),
                                  child: Text(actionLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      );
}
