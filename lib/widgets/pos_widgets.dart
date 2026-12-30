import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/pos_theme.dart';

/// Official Sri Tabemashou logo widget.
/// Uses the backend-stored `logoUrl` (Supabase Storage) when configured,
/// falling back cleanly to the bundled official `assets/logo/sri_tabemashou_logo.jpg`.
class PosBrandLogo extends StatelessWidget {
  const PosBrandLogo({
    super.key,
    this.size = 40,
    this.logoUrl = '',
    this.radius = 12,
  });

  static const String defaultLogoAsset = 'assets/logo/sri_tabemashou_logo.jpg';

  final double size;
  final String logoUrl;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final clean = logoUrl.trim();
    Widget img;
    if (clean.startsWith('https://')) {
      img = Image.network(
        clean,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Image.asset(
          defaultLogoAsset,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    } else {
      img = Image.asset(
        defaultLogoAsset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: PosColors.gold.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: PosColors.emerald.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: img,
    );
  }

  Widget _fallback() => Container(
        color: PosColors.emerald,
        alignment: Alignment.center,
        child: const Icon(Icons.ramen_dining_rounded,
            color: Colors.white, size: 22),
      );
}

/// Backward-compatible alias that now renders the official Sri Tabemashou logo.
class PosLotusMark extends StatelessWidget {
  const PosLotusMark({
    super.key,
    this.size = 44,
    this.color = PosColors.goldLight,
    this.logoUrl = '',
  });

  final double size;
  final Color color;
  final String logoUrl;

  @override
  Widget build(BuildContext context) {
    return PosBrandLogo(size: size, logoUrl: logoUrl, radius: size * 0.28);
  }
}

class PosCard extends StatelessWidget {
  const PosCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = PosColors.surface,
    this.borderColor = PosColors.border,
    this.radius = 16,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color == PosColors.surface
            ? PosColors.surface.withValues(alpha: 0.94)
            : color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor.withValues(alpha: 0.9)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4A3B28).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Dark Japanese pine-teal illustrated banner/card matching the mockups
/// (used in Customers loyalty card/banner, Inventory reorder card, Settings System & Devices, Reports footer).
class PosIllustratedBanner extends StatelessWidget {
  const PosIllustratedBanner({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? PosColors.goldLight.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: PosColors.sidebarDeep.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/logo/sidebar_bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.topRight,
              errorBuilder: (_, _, _) => const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [PosColors.sidebarDeep, PosColors.emerald],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    PosColors.sidebarDeep.withValues(alpha: 0.88),
                    PosColors.sidebarDeep.withValues(alpha: 0.68),
                    PosColors.sidebar.withValues(alpha: 0.45),
                  ],
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

class PosKpiCard extends StatelessWidget {
  const PosKpiCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.subtext,
    this.badgeText,
    this.badgePositive = true,
    this.accentColor = PosColors.emerald,
    this.progress,
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtext;
  final String? badgeText;
  final bool badgePositive;
  final Color accentColor;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return PosCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Circular pastel-halo gradient medallion matching all 9 mockups
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accentColor.withValues(alpha: 0.88),
                  accentColor,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.65),
                width: 2,
              ),
            ),
            child: Icon(icon, size: 22, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.body(12,
                      color: PosColors.body, weight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosText.display(25,
                      color: PosColors.sidebarDeep, weight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgePositive
                              ? PosColors.successBg
                              : PosColors.dangerBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeText!,
                          style: PosText.body(
                            10,
                            color: badgePositive
                                ? PosColors.successText
                                : PosColors.dangerText,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Text(
                      subtext,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PosText.body(11, color: PosColors.muted),
                    ),
                  ],
                ),
                if (progress != null) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 4.5,
                      backgroundColor: PosColors.borderLight,
                      color: accentColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PosStatusBadge extends StatelessWidget {
  const PosStatusBadge({super.key, required this.label, this.showDot = false});

  final String label;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    Color bg = PosColors.neutralBg;
    Color fg = PosColors.neutralText;
    final lower = label.toLowerCase();

    if (lower == 'preparing' ||
        lower == 'low stock' ||
        lower == 'billed' ||
        lower == 'reserved' ||
        lower == 'default password') {
      bg = PosColors.warningBg;
      fg = PosColors.warningText;
    } else if (lower == 'ready' ||
        lower == 'in stock' ||
        lower == 'available' ||
        lower == 'free' ||
        lower == 'paid' ||
        lower == 'online' ||
        lower == 'active' ||
        lower == 'allowed' ||
        lower == 'custom password' ||
        lower == 'bestseller' ||
        lower == 'veg' ||
        lower == 'vegetarian' ||
        lower.startsWith('admin')) {
      bg = PosColors.successBg;
      fg = PosColors.successText;
    } else if (lower == 'occupied' ||
        lower == 'critical' ||
        lower == 'out of stock' ||
        lower == 'cancelled' ||
        lower == 'disabled' ||
        lower == 'blocked') {
      bg = PosColors.dangerBg;
      fg = PosColors.dangerText;
    } else if (lower == 'new' ||
        lower == 'pending' ||
        lower == 'cleaning' ||
        lower == 'web order') {
      bg = PosColors.infoBg;
      fg = PosColors.infoText;
    } else if (lower == 'served') {
      bg = PosColors.tealSoft;
      fg = PosColors.emerald;
    } else if (lower == 'completed' || lower == 'offline') {
      bg = PosColors.neutralBg;
      fg = PosColors.neutralText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: fg),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: PosText.body(11,
                color: fg, weight: FontWeight.w600, height: 1.15),
          ),
        ],
      ),
    );
  }
}

class PosDishThumb extends StatelessWidget {
  const PosDishThumb({
    super.key,
    required this.url,
    this.width = 48,
    this.height = 48,
    this.radius = 12,
  });

  final String url;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final clean = url.trim();
    Widget child;
    if (clean.startsWith('assets/')) {
      child = Image.asset(clean,
          fit: BoxFit.cover, errorBuilder: (_, _, _) => _fallback());
    } else if (clean.startsWith('https://')) {
      child = Image.network(clean,
          fit: BoxFit.cover, errorBuilder: (_, _, _) => _fallback());
    } else {
      child = _fallback();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: child),
    );
  }

  Widget _fallback() {
    return Container(
      color: PosColors.tealSoft,
      alignment: Alignment.center,
      child: const Icon(Icons.restaurant_rounded,
          size: 20, color: PosColors.emerald),
    );
  }
}

class PosAreaChart extends StatelessWidget {
  const PosAreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.comparisonValues,
    this.height = 200,
  });

  final List<double> values;
  final List<String> labels;
  final List<double>? comparisonValues;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _PosAreaChartPainter(
          values: values,
          labels: labels,
          comparisonValues: comparisonValues,
        ),
      ),
    );
  }
}

class _PosAreaChartPainter extends CustomPainter {
  _PosAreaChartPainter({
    required this.values,
    required this.labels,
    this.comparisonValues,
  });

  final List<double> values;
  final List<String> labels;
  final List<double>? comparisonValues;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final allVals = [...values, ...?comparisonValues];
    final maxVal = allVals.reduce(math.max).clamp(100.0, double.infinity);
    const padL = 46.0;
    const padR = 14.0;
    const padT = 18.0;
    const padB = 26.0;
    final chartW = size.width - padL - padR;
    final chartH = size.height - padT - padB;

    final gridPaint = Paint()
      ..color = PosColors.borderLight
      ..strokeWidth = 1;

    for (var i = 0; i <= 3; i++) {
      final y = padT + (chartH / 3) * i;
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);
      final labelVal = ((3 - i) / 3 * maxVal).round();
      final tp = TextPainter(
        text: TextSpan(
          text: labelVal >= 1000
              ? '₹${(labelVal / 1000).toStringAsFixed(1)}k'
              : '₹$labelVal',
          style: const TextStyle(color: PosColors.muted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - 6));
    }

    // Optional comparison line (dashed muted gray like reference chart)
    if (comparisonValues != null && comparisonValues!.length == values.length) {
      final compPts = <Offset>[];
      final stepX = values.length > 1 ? chartW / (values.length - 1) : chartW;
      for (var i = 0; i < comparisonValues!.length; i++) {
        final x = padL + stepX * i;
        final y = padT + chartH - (comparisonValues![i] / maxVal) * chartH;
        compPts.add(Offset(x, y));
      }
      final compPath = Path()..moveTo(compPts.first.dx, compPts.first.dy);
      for (var i = 0; i < compPts.length - 1; i++) {
        final mid = Offset((compPts[i].dx + compPts[i + 1].dx) / 2,
            (compPts[i].dy + compPts[i + 1].dy) / 2);
        compPath.quadraticBezierTo(compPts[i].dx, compPts[i].dy, mid.dx, mid.dy);
      }
      compPath.lineTo(compPts.last.dx, compPts.last.dy);
      canvas.drawPath(
        compPath,
        Paint()
          ..color = PosColors.muted.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    final pts = <Offset>[];
    final stepX = values.length > 1 ? chartW / (values.length - 1) : chartW;
    for (var i = 0; i < values.length; i++) {
      final x = padL + stepX * i;
      final y = padT + chartH - (values[i] / maxVal) * chartH;
      pts.add(Offset(x, y));
    }

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final mid = Offset(
          (pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
      line.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    line.lineTo(pts.last.dx, pts.last.dy);

    final fill = Path.from(line)
      ..lineTo(pts.last.dx, padT + chartH)
      ..lineTo(pts.first.dx, padT + chartH)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            PosColors.emerald.withValues(alpha: 0.30),
            PosColors.gold.withValues(alpha: 0.05),
          ],
        ).createShader(Rect.fromLTWH(padL, padT, chartW, chartH)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = PosColors.emerald
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(pts[i], 4.0, Paint()..color = PosColors.gold);
      canvas.drawCircle(
          pts[i],
          4.0,
          Paint()
            ..color = PosColors.surface
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);

      if (i < labels.length) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: const TextStyle(color: PosColors.muted, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pts[i].dx - tp.width / 2, padT + chartH + 8));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PosAreaChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labels != labels ||
      oldDelegate.comparisonValues != comparisonValues;
}

class PosDonutChart extends StatelessWidget {
  const PosDonutChart({
    super.key,
    required this.slices,
    required this.centerTitle,
    required this.centerSubtitle,
    this.size = 164,
  });

  final List<({String label, double value, Color color})> slices;
  final String centerTitle;
  final String centerSubtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: Size(size, size), painter: _PosDonutPainter(slices)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(centerTitle,
                  style: PosText.display(18,
                      color: PosColors.ink, weight: FontWeight.w800)),
              Text(centerSubtitle,
                  style: PosText.body(10.5, color: PosColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PosDonutPainter extends CustomPainter {
  _PosDonutPainter(this.slices);
  final List<({String label, double value, Color color})> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold(0.0, (s, e) => s + e.value);
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width * 0.41,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.butt;

    if (total <= 0) {
      canvas.drawArc(
          rect, 0, math.pi * 2, false, paint..color = PosColors.border);
      return;
    }

    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * math.pi * 2;
      canvas.drawArc(rect, start, math.max(sweep - 0.03, 0.02), false,
          paint..color = s.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PosDonutPainter oldDelegate) =>
      oldDelegate.slices != slices;
}
