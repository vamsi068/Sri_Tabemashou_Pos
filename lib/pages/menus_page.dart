import 'package:flutter/material.dart';
import '../models/pos_models.dart';
import '../state/pos_controller.dart';
import '../theme/pos_theme.dart';
import '../widgets/dish_image_picker_stub.dart'
    if (dart.library.js_interop) '../widgets/dish_image_picker_web.dart';
import '../widgets/pos_widgets.dart';

/// Live Menu Manager synced directly to Supabase `public.menu_items`,
/// featuring the 2-column `Edit Dish` / `Add New Dish` modal matching Mockup 1
/// with live photo preview, Browse Files upload to Supabase Storage, character
/// counter, pill toggles, and segmented Spice Level bar.
class PosMenusPage extends StatefulWidget {
  const PosMenusPage({
    super.key,
    required this.controller,
    required this.searchQuery,
    this.onViewPosTerminal,
  });

  final PosController controller;
  final String searchQuery;
  final VoidCallback? onViewPosTerminal;

  @override
  State<PosMenusPage> createState() => _PosMenusPageState();
}

class _PosMenusPageState extends State<PosMenusPage> {
  String _categoryFilter = 'All';
  String _sortBy = 'Most Popular';
  bool _gridView = true;
  bool _showUnavailable = true;

  static const List<String> _defaultCategories = <String>[
    'Burger',
    'Sandwich',
    'Pizza',
    'Shawarma',
    'Veg Fried Snacks',
    'Indo-Chinese',
    'Fried Chicken',
    'Waffles',
    'Mocktails',
    'Falooda',
    'Plain Scoops',
    'Milkshakes',
    'Thickshakes',
    'Japanese',
    'Thai',
    'Beverages',
  ];

  Future<void> _openDishEditor({PosMenuItem? existing}) async {
    final savedName = await showDialog<String>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (_) => _DishEditorDialog(
        controller: widget.controller,
        defaultCategories: _defaultCategories,
        existing: existing,
      ),
    );
    if (savedName != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved "$savedName" — now live on Web Storefront!'),
          backgroundColor: PosColors.emerald,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(PosMenuItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PosColors.surface,
        title: Text('Remove Dish?', style: PosText.display(20, color: PosColors.ink)),
        content: Text('Delete "${item.name}" from both POS and the Web Storefront?', style: PosText.body(13.5)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PosColors.dangerText),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.deleteMenuItem(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.controller.menuItems;
    final catCounts = <String, int>{};
    for (final m in all) {
      catCounts[m.category] = (catCounts[m.category] ?? 0) + 1;
    }
    final cats = <String>['All', ...catCounts.keys];
    if (!cats.contains(_categoryFilter)) _categoryFilter = 'All';

    // Compute live sold count per dish from Supabase orders
    final soldCounts = <String, int>{};
    for (final o in widget.controller.orders) {
      if (o.status == 'cancelled') continue;
      for (final item in o.items) {
        soldCounts[item.name] = (soldCounts[item.name] ?? 0) + item.qty;
      }
    }

    final q = widget.searchQuery.trim().toLowerCase();
    final filtered = all.where((m) {
      final catOk = _categoryFilter == 'All' || m.category == _categoryFilter;
      final availOk = _showUnavailable || m.isAvailable;
      final qOk = q.isEmpty ||
          m.name.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q) ||
          m.description.toLowerCase().contains(q);
      return catOk && availOk && qOk;
    }).toList();

    if (_sortBy == 'Most Popular') {
      filtered.sort((a, b) =>
          (soldCounts[b.name] ?? 0).compareTo(soldCounts[a.name] ?? 0));
    } else if (_sortBy == 'Name') {
      filtered.sort((a, b) => a.name.compareTo(b.name));
    } else if (_sortBy == 'Price Low') {
      filtered.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortBy == 'Price High') {
      filtered.sort((a, b) => b.price.compareTo(a.price));
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Row 1: Category Pills + Grid/List toggle + "+ Add New Item" (matching Menu mockup!)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: cats.map((cat) {
                          final active = _categoryFilter == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _categoryFilter = cat),
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(
                                  color: active
                                      ? PosColors.sidebarDeep
                                      : PosColors.surface
                                          .withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: active
                                        ? PosColors.sidebarDeep
                                        : PosColors.border,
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
                                      color: active
                                          ? Colors.white
                                          : PosColors.emerald,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      cat == 'All' ? 'All Items' : cat,
                                      style: PosText.body(
                                        12,
                                        color: active
                                            ? Colors.white
                                            : PosColors.ink,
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
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PosColors.sidebarDeep,
                            backgroundColor:
                                PosColors.surface.withValues(alpha: 0.94),
                            side: const BorderSide(color: PosColors.tealBorder),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 11),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: () => _openDishEditor(),
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Add New Item',
                              style: TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Row 2: "Showing X of Y items" | Grid/List toggle | Sort | Show Unavailable
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Showing ${filtered.length} of ${all.length} items',
                      style: PosText.body(12.5,
                          color: PosColors.body, weight: FontWeight.w500),
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: PosColors.surface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _viewModeBtn('Grid', _gridView,
                                  () => setState(() => _gridView = true)),
                              _viewModeBtn('List', !_gridView,
                                  () => setState(() => _gridView = false)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: PosColors.surface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: PosColors.border),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _sortBy,
                              isDense: true,
                              items: const [
                                'Most Popular',
                                'Name',
                                'Price Low',
                                'Price High'
                              ]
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
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: _showUnavailable,
                              activeTrackColor: PosColors.emerald,
                              onChanged: (v) =>
                                  setState(() => _showUnavailable = v),
                            ),
                            Text('Show Unavailable',
                                style: PosText.body(11.5,
                                    color: PosColors.ink,
                                    weight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (filtered.isEmpty)
                  PosCard(
                    padding: const EdgeInsets.all(42),
                    child: Center(
                      child: Column(
                        children: [
                          const Icon(Icons.restaurant_menu_rounded,
                              size: 36, color: PosColors.emerald),
                          const SizedBox(height: 10),
                          Text(
                            'No dishes yet. Tap "+ Add New Item" to add dishes live to POS & Web Storefront.',
                            textAlign: TextAlign.center,
                            style: PosText.body(13, color: PosColors.muted),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (_gridView)
                  _buildDishCardGrid(filtered, soldCounts)
                else
                  _buildDishListView(filtered),
              ],
            ),
          ),
        ),
        // Bottom Footer Bar matching Menu mockup
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          decoration: BoxDecoration(
            color: PosColors.surface.withValues(alpha: 0.92),
            border: const Border(top: BorderSide(color: PosColors.border)),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${all.length} items • Synced live with Web Storefront',
                style: PosText.body(11.5, color: PosColors.body),
              ),
              Text(
                '新鮮で美味しい  Fresh & Delicious Daily',
                style: PosText.body(11.5,
                    color: PosColors.muted, weight: FontWeight.w500),
              ),
              if (widget.onViewPosTerminal != null)
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PosColors.sidebarDeep,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: widget.onViewPosTerminal,
                  child: const Text('View POS Terminal  →',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _viewModeBtn(String label, bool active, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: active ? PosColors.emerald : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(label,
              style: PosText.body(11.5,
                  color: active ? Colors.white : PosColors.ink,
                  weight: FontWeight.w600)),
        ),
      );

  Widget _buildDishCardGrid(
      List<PosMenuItem> items, Map<String, int> soldCounts) {
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth < 500
          ? 1
          : (box.maxWidth < 780 ? 2 : (box.maxWidth < 1080 ? 3 : 4));
      const gap = 14.0;
      final cardW = (box.maxWidth - (cols - 1) * gap) / cols;

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: items.map((m) {
          final sold = soldCounts[m.name] ?? 0;
          final badgeText = m.isBestseller
              ? 'BEST SELLER'
              : (m.badge.isNotEmpty
                  ? m.badge.toUpperCase()
                  : (m.spiceLevel >= 3
                      ? 'SPICY'
                      : (m.isVeg ? 'VEG' : '')));
          final badgeBg = m.isBestseller
              ? const Color(0xFFD69A2D)
              : (m.spiceLevel >= 3
                  ? const Color(0xFFD6453A)
                  : (m.isVeg ? PosColors.successText : PosColors.emerald));

          return SizedBox(
            width: cardW,
            child: Opacity(
              opacity: m.isAvailable ? 1.0 : 0.68,
              child: PosCard(
                padding: EdgeInsets.zero,
                radius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Full-bleed dish photo with badge + quick Edit/Delete icons
                    Stack(
                      children: [
                        AspectRatio(
                          aspectRatio: 16 / 10,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(15)),
                            child: PosDishThumb(
                              url: m.imageUrl,
                              width: double.infinity,
                              height: double.infinity,
                              radius: 0,
                            ),
                          ),
                        ),
                        if (badgeText.isNotEmpty)
                          Positioned(
                            top: 9,
                            left: 9,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badgeText,
                                style: PosText.body(9,
                                    color: Colors.white,
                                    weight: FontWeight.w800,
                                    letterSpacing: 0.6),
                              ),
                            ),
                          ),
                        Positioned(
                          top: 7,
                          right: 7,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  tooltip: 'Edit dish',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 16,
                                  onPressed: () => _openDishEditor(existing: m),
                                  icon: const Icon(Icons.edit_outlined,
                                      color: Colors.white),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  tooltip: 'Delete dish',
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 16,
                                  onPressed: () => _confirmDelete(m),
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(14,
                                color: PosColors.ink, weight: FontWeight.w700),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            m.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(10.5,
                                color: PosColors.emerald,
                                weight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            m.description.isNotEmpty
                                ? m.description
                                : 'Freshly prepared at ${widget.controller.profile.brandName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PosText.body(11, color: PosColors.muted),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                m.formattedPrice,
                                style: PosText.display(17,
                                    color: PosColors.sidebarDeep,
                                    weight: FontWeight.w800),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scale: 0.78,
                                    child: Switch(
                                      value: m.isAvailable,
                                      activeTrackColor: PosColors.emerald,
                                      onChanged: (_) => widget.controller
                                          .toggleMenuAvailability(m),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _openDishEditor(existing: m),
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: m.isAvailable
                                            ? PosColors.emerald
                                            : PosColors.muted,
                                      ),
                                      child: const Icon(Icons.edit_rounded,
                                          size: 14, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '★ $sold sold',
                                style: PosText.body(10.5,
                                    color: PosColors.muted,
                                    weight: FontWeight.w600),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: m.isAvailable
                                          ? PosColors.successText
                                          : PosColors.dangerText,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    m.isAvailable ? 'Available' : 'Sold Out',
                                    style: PosText.body(
                                      10.5,
                                      color: m.isAvailable
                                          ? PosColors.successText
                                          : PosColors.dangerText,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _buildDishListView(List<PosMenuItem> filtered) => PosCard(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(builder: (context, box) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DataTable(
                showCheckboxColumn: false,
                headingRowHeight: 36,
                dataRowMinHeight: 60,
                dataRowMaxHeight: 68,
                horizontalMargin: 12,
                columnSpacing: 16,
                columns: const [
                  DataColumn(
                      label: Text('DISH',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PosColors.muted))),
                  DataColumn(
                      label: Text('CATEGORY',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PosColors.muted))),
                  DataColumn(
                      label: Text('PRICE',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PosColors.muted))),
                  DataColumn(
                      label: Text('WEB & POS LIVE',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PosColors.muted))),
                  DataColumn(
                      label: Text('ACTIONS',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: PosColors.muted))),
                ],
                rows: filtered.map((m) {
                  return DataRow(cells: [
                    DataCell(Row(
                      children: [
                        PosDishThumb(
                            url: m.imageUrl, width: 42, height: 42, radius: 10),
                        const SizedBox(width: 10),
                        Text(m.name,
                            style: PosText.body(13,
                                color: PosColors.ink, weight: FontWeight.w600)),
                      ],
                    )),
                    DataCell(Text(m.category,
                        style: PosText.body(12.5, color: PosColors.body))),
                    DataCell(Text(m.formattedPrice,
                        style: PosText.body(13,
                            color: PosColors.ink, weight: FontWeight.w700))),
                    DataCell(Switch(
                      value: m.isAvailable,
                      activeTrackColor: PosColors.emerald,
                      onChanged: (_) =>
                          widget.controller.toggleMenuAvailability(m),
                    )),
                    DataCell(Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit dish',
                          onPressed: () => _openDishEditor(existing: m),
                          icon: const Icon(Icons.edit_outlined,
                              size: 18, color: PosColors.ink),
                        ),
                        IconButton(
                          tooltip: 'Delete dish',
                          onPressed: () => _confirmDelete(m),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 18, color: PosColors.dangerText),
                        ),
                      ],
                    )),
                  ]);
                }).toList(),
              ),
            ),
          );
        }),
      );
}


class _DishEditorDialog extends StatefulWidget {
  const _DishEditorDialog({
    required this.controller,
    required this.defaultCategories,
    this.existing,
  });

  final PosController controller;
  final List<String> defaultCategories;
  final PosMenuItem? existing;

  @override
  State<_DishEditorDialog> createState() => _DishEditorDialogState();
}

class _DishEditorDialogState extends State<_DishEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _imageCtrl;
  late final TextEditingController _badgeCtrl;
  late final TextEditingController _servesCtrl;
  late final List<String> _categories;

  late String _category;
  late bool _isVeg;
  late bool _isAvailable;
  late bool _isBestseller;
  late int _spiceLevel;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _priceCtrl = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '',
    );
    _descCtrl = TextEditingController(text: existing?.description ?? '');
    _imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    _badgeCtrl = TextEditingController(text: existing?.badge ?? '');
    _servesCtrl = TextEditingController(text: existing?.serves ?? 'Serves 1-2');

    final cats = <String>{...widget.defaultCategories};
    if (existing != null && existing.category.isNotEmpty) {
      cats.add(existing.category);
    }
    _categories = cats.toList();
    _category = (existing != null && existing.category.isNotEmpty)
        ? existing.category
        : 'Burger';
    _isVeg = existing?.isVeg ?? false;
    _isAvailable = existing?.isAvailable ?? true;
    _isBestseller = existing?.isBestseller ?? false;
    _spiceLevel = (existing?.spiceLevel ?? 1).clamp(1, 3);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _imageCtrl.dispose();
    _badgeCtrl.dispose();
    _servesCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleBrowseFile() async {
    setState(() => _uploading = true);
    try {
      final picked = await pickDishImageFile();
      if (picked == null) return;
      final publicUrl = await widget.controller.uploadDishImage(
        bytes: picked.bytes,
        fileName: picked.fileName,
        contentType: picked.contentType,
      );
      _imageCtrl.text = publicUrl;
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dish photo uploaded to Supabase Storage!'),
            backgroundColor: PosColors.emerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: PosColors.dangerText,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _handleSave() async {
    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.trim());
    if (name.length < 2 || price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid dish name and positive price in ₹.'),
          backgroundColor: PosColors.dangerText,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      final id = existing?.id ?? 'ITEM-${DateTime.now().millisecondsSinceEpoch}';
      final item = PosMenuItem(
        id: id,
        name: name,
        category: _category,
        price: price,
        description: _descCtrl.text.trim(),
        imageUrl: _imageCtrl.text.trim(),
        isVeg: _isVeg,
        isAvailable: _isAvailable,
        isBestseller: _isBestseller,
        badge: _badgeCtrl.text.trim().toUpperCase(),
        serves: _servesCtrl.text.trim(),
        spiceLevel: _spiceLevel,
        sortOrder: existing?.sortOrder ?? (widget.controller.menuItems.length + 1),
      );
      await widget.controller.saveMenuItem(item);
      if (mounted) Navigator.of(context).pop(name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: PosColors.dangerText),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _pillToggle({
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
    required Widget leading,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading,
              const SizedBox(width: 7),
              Text(label, style: PosText.body(12.5, color: fg, weight: FontWeight.w600)),
            ],
          ),
        ),
      );

  InputDecoration _modalInput(
    String hint, {
    IconData? prefixIcon,
    String? prefixText,
    IconData? suffixIcon,
    Color? suffixColor,
  }) =>
      InputDecoration(
        hintText: hint,
        hintStyle: PosText.body(12.5, color: PosColors.muted),
        prefixText: prefixText,
        prefixStyle: PosText.body(13.5, color: PosColors.emerald, weight: FontWeight.w700),
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 17, color: PosColors.emerald) : null,
        suffixIcon: suffixIcon != null ? Icon(suffixIcon, size: 17, color: suffixColor ?? PosColors.muted) : null,
        filled: true,
        fillColor: PosColors.canvas,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: PosColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: PosColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: PosColors.gold)),
      );

  Widget _buildLeftPhotoColumn() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PosColors.border),
                color: PosColors.surfaceWarm,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosDishThumb(
                    url: _imageCtrl.text.trim(),
                    width: double.infinity,
                    height: double.infinity,
                    radius: 13,
                  ),
                  if (_badgeCtrl.text.trim().isNotEmpty)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: PosColors.sidebarDeep.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: PosColors.gold.withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_rounded, size: 12, color: PosColors.goldLight),
                            const SizedBox(width: 4),
                            Text(
                              _badgeCtrl.text.trim().toUpperCase(),
                              style: PosText.body(10, color: Colors.white, weight: FontWeight.w700, letterSpacing: 1.0),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F5EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PosColors.emerald.withValues(alpha: 0.35), width: 1.2),
            ),
            child: Column(
              children: [
                Icon(
                  _uploading ? Icons.cloud_sync_rounded : Icons.cloud_upload_outlined,
                  size: 26,
                  color: PosColors.emerald,
                ),
                const SizedBox(height: 6),
                Text(
                  _uploading ? 'Uploading photo to Supabase...' : 'Upload dish image',
                  style: PosText.body(12.5, color: PosColors.emerald, weight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.emerald,
                    backgroundColor: PosColors.surface,
                    side: const BorderSide(color: PosColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  ),
                  onPressed: _uploading ? null : _handleBrowseFile,
                  child: const Text('Browse Files', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 6),
                Text(
                  'PNG, JPG up to 5MB • 1200 × 900 recommended',
                  style: PosText.body(10, color: PosColors.muted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton.icon(
                onPressed: _uploading ? null : _handleBrowseFile,
                icon: const Icon(Icons.refresh_rounded, size: 15, color: PosColors.emerald),
                label: const Text('Replace', style: TextStyle(fontSize: 12, color: PosColors.emerald)),
              ),
              TextButton.icon(
                onPressed: () {
                  _imageCtrl.clear();
                  setState(() {});
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 15, color: PosColors.dangerText),
                label: const Text('Remove', style: TextStyle(fontSize: 12, color: PosColors.dangerText)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Image URL', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          TextField(
            controller: _imageCtrl,
            onChanged: (_) => setState(() {}),
            style: PosText.body(12.5, color: PosColors.ink),
            decoration: _modalInput('assets/menu/sushi.png or https://...', suffixIcon: Icons.link_rounded),
          ),
          const SizedBox(height: 10),
          Text('Badge (SIGNATURE, NEW)', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
          const SizedBox(height: 4),
          TextField(
            controller: _badgeCtrl,
            onChanged: (_) => setState(() {}),
            style: PosText.body(12.5, color: PosColors.ink),
            decoration: _modalInput('SIGNATURE', suffixIcon: Icons.workspace_premium_outlined, suffixColor: PosColors.goldDark),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 13, color: PosColors.muted),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'This image appears on the Web Storefront menu.',
                  style: PosText.body(10.5, color: PosColors.muted),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildRightFieldsColumn() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dish Name * (e.g. Double Smash Burger)', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    TextField(controller: _nameCtrl, style: PosText.body(13.5, color: PosColors.ink), decoration: _modalInput('Salmon Nigiri Set (8 pcs)')),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Price ₹ *', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      style: PosText.body(13.5, color: PosColors.ink, weight: FontWeight.w600),
                      decoration: _modalInput('649', prefixText: '₹ '),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Category *', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    DropdownButtonFormField<String>(
                      key: ValueKey('cat_$_category'),
                      initialValue: _category,
                      isExpanded: true,
                      decoration: _modalInput(''),
                      items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Serves (e.g. Serves 1-2)', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    const SizedBox(height: 5),
                    TextField(
                      controller: _servesCtrl,
                      style: PosText.body(13, color: PosColors.ink),
                      decoration: _modalInput('Serves 1-2', prefixIcon: Icons.groups_outlined),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Description shown on Web Storefront', style: PosText.body(11.5, color: PosColors.emerald, weight: FontWeight.w600)),
          const SizedBox(height: 5),
          TextField(
            controller: _descCtrl,
            maxLines: 4,
            maxLength: 140,
            onChanged: (_) => setState(() {}),
            style: PosText.body(13.5, color: PosColors.ink),
            decoration: _modalInput('Fresh Norwegian salmon, sushi rice, wasabi, nikiri glaze...').copyWith(
              counterText: '${_descCtrl.text.length} / 140',
              counterStyle: PosText.body(11, color: PosColors.muted),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _pillToggle(
                label: _isVeg ? 'Pure Veg' : 'Non-Veg',
                bg: _isVeg ? PosColors.successBg : const Color(0xFFFDF0ED),
                border: _isVeg ? PosColors.successText.withValues(alpha: 0.35) : PosColors.dangerText.withValues(alpha: 0.35),
                fg: _isVeg ? PosColors.successText : PosColors.ink,
                leading: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isVeg ? PosColors.successText : PosColors.dangerText,
                  ),
                ),
                onTap: () => setState(() => _isVeg = !_isVeg),
              ),
              _pillToggle(
                label: 'Available on Web',
                bg: _isAvailable ? const Color(0xFFD9EBE0) : PosColors.canvas,
                border: _isAvailable ? PosColors.emerald.withValues(alpha: 0.45) : PosColors.border,
                fg: PosColors.emerald,
                leading: Icon(
                  _isAvailable ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 16,
                  color: _isAvailable ? PosColors.emerald : PosColors.muted,
                ),
                onTap: () => setState(() => _isAvailable = !_isAvailable),
              ),
              _pillToggle(
                label: 'Bestseller',
                bg: _isBestseller ? const Color(0xFFFAF0D1) : PosColors.canvas,
                border: _isBestseller ? PosColors.gold : PosColors.border,
                fg: PosColors.ink,
                leading: Icon(
                  _isBestseller ? Icons.check_circle_rounded : Icons.star_outline_rounded,
                  size: 16,
                  color: _isBestseller ? PosColors.goldDark : PosColors.muted,
                ),
                onTap: () => setState(() => _isBestseller = !_isBestseller),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Spice Level:', style: PosText.body(13, color: PosColors.ink, weight: FontWeight.w600)),
              Container(
                decoration: BoxDecoration(
                  color: PosColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PosColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var lvl = 1; lvl <= 3; lvl++)
                      InkWell(
                        onTap: () => setState(() => _spiceLevel = lvl),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: _spiceLevel == lvl ? const Color(0xFFD9EBE0) : Colors.transparent,
                            border: lvl > 1
                                ? const Border(left: BorderSide(color: PosColors.border))
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                lvl == 1 ? '🌶 Mild' : (lvl == 2 ? '🌶🌶' : '🌶🌶🌶'),
                                style: PosText.body(
                                  12.5,
                                  color: PosColors.ink,
                                  weight: _spiceLevel == lvl ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                              if (_spiceLevel == lvl) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.check_circle_rounded, size: 15, color: PosColors.emerald),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;
    final existing = widget.existing;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 740),
        child: Container(
          decoration: BoxDecoration(
            color: PosColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: PosColors.border, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.24),
                blurRadius: 48,
                offset: const Offset(0, 24),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 20, 14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: PosColors.emerald,
                        border: Border.all(color: PosColors.gold, width: 1.2),
                      ),
                      child: const Icon(Icons.restaurant_rounded, size: 20, color: PosColors.goldLight),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            existing == null ? 'Add New Dish' : 'Edit Dish',
                            style: PosText.display(26, color: PosColors.emerald),
                          ),
                          Text(
                            'Update menu details for the web storefront',
                            style: PosText.body(12.5, color: PosColors.muted),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: _saving ? null : () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: PosColors.canvas,
                          border: Border.all(color: PosColors.border),
                        ),
                        child: const Icon(Icons.close_rounded, size: 18, color: PosColors.emerald),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: PosColors.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(width: 280, child: _buildLeftPhotoColumn()),
                            const SizedBox(width: 26),
                            Expanded(child: _buildRightFieldsColumn()),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildLeftPhotoColumn(),
                            const SizedBox(height: 20),
                            _buildRightFieldsColumn(),
                          ],
                        ),
                ),
              ),
              const Divider(height: 1, color: PosColors.border),
              Container(
                color: PosColors.canvas.withValues(alpha: 0.6),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 15, color: PosColors.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Changes publish live to Sri Tabemashou Web Storefront',
                        style: PosText.body(11.5, color: PosColors.muted),
                      ),
                    ),
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.of(context).pop(),
                      child: Text('Cancel', style: PosText.body(13.5, color: PosColors.emerald, weight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PosColors.emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: _saving ? null : _handleSave,
                      child: _saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(
                              existing == null ? 'Publish Dish  →' : 'Save Changes  →',
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
