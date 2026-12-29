import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/pos_theme.dart';

class PosLotusMark extends StatelessWidget {
  const PosLotusMark({super.key, this.size = 44, this.color = PosColors.goldLight});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size * 0.56),
      painter: _PosLotusPainter(color),
    );
  }
}

class _PosLotusPainter extends CustomPainter {
  const _PosLotusPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.width * 0.5;
    final b = size.height * 0.92;
    final arch = Rect.fromCenter(
      center: Offset(cx, b + size.height * 0.08),
      width: size.width * 0.88,
      height: size.height * 1.6,
    );
    canvas.drawArc(arch, math.pi * 1.08, math.pi * 0.84, false, p..strokeWidth = 0.9);
    p.strokeWidth = 1.25;

    final center = Path()
      ..moveTo(cx, b)
      ..quadraticBezierTo(cx - 5, b - size.height * 0.48, cx, b - size.height * 0.78)
      ..quadraticBezierTo(cx + 5, b - size.height * 0.48, cx, b);
    canvas.drawPath(center, p);

    for (final s in [-1.0, 1.0]) {
      final inner = Path()
        ..moveTo(cx, b)
        ..quadraticBezierTo(cx + s * 11, b - size.height * 0.3, cx + s * 12, b - size.height * 0.62)
        ..quadraticBezierTo(cx + s * 5, b - size.height * 0.42, cx, b);
      canvas.drawPath(inner, p);
    }
    canvas.drawLine(Offset(cx - 2, b - size.height * 0.52), Offset(cx + 12, b - size.height * 0.92), p);
    canvas.drawLine(Offset(cx + 1, b - size.height * 0.46), Offset(cx + 16, b - size.height * 0.82), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PosCard extends StatelessWidget {
  const PosCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = PosColors.surface,
    this.borderColor = PosColors.border,
    this.radius = 18,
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
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: PosColors.emerald.withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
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
  });

  final IconData icon;
  final String label;
  final String value;
  final String subtext;
  final String? badgeText;
  final bool badgePositive;

  @override
  Widget build(BuildContext context) {
    return PosCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: PosColors.surfaceWarm,
              border: Border.all(color: PosColors.gold.withValues(alpha: 0.45)),
            ),
            child: Icon(icon, size: 20, color: PosColors.goldDark),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PosText.body(12, color: PosColors.muted, weight: FontWeight.w500)),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(value, style: PosText.display(26, color: PosColors.emerald, weight: FontWeight.w600)),
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgePositive ? PosColors.successBg : PosColors.dangerBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeText!,
                          style: PosText.body(
                            10.5,
                            color: badgePositive ? PosColors.successText : PosColors.dangerText,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtext, style: PosText.body(11, color: PosColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PosStatusBadge extends StatelessWidget {
  const PosStatusBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg = PosColors.surfaceWarm;
    Color fg = PosColors.body;
    final lower = label.toLowerCase();

    if (lower == 'preparing' ||
        lower == 'low stock' ||
        lower == 'billed' ||
        lower == 'ready' ||
        lower == 'default password') {
      bg = PosColors.warningBg;
      fg = PosColors.warningText;
    } else if (lower == 'completed' ||
        lower == 'in stock' ||
        lower == 'available' ||
        lower == 'paid' ||
        lower == 'online' ||
        lower == 'active' ||
        lower == 'allowed' ||
        lower == 'custom password' ||
        lower.startsWith('admin')) {
      bg = PosColors.successBg;
      fg = PosColors.successText;
    } else if (lower == 'new' ||
        lower == 'pending' ||
        lower == 'occupied' ||
        lower == 'critical' ||
        lower == 'out of stock' ||
        lower == 'cancelled' ||
        lower == 'disabled' ||
        lower == 'blocked') {
      bg = PosColors.dangerBg;
      fg = PosColors.dangerText;
    } else if (lower == 'served' || lower == 'web order') {
      bg = PosColors.infoBg;
      fg = PosColors.infoText;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: PosText.body(11, color: fg, weight: FontWeight.w600, height: 1.15),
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
      child = Image.asset(clean, fit: BoxFit.cover, errorBuilder: (_, _, _) => _fallback());
    } else if (clean.startsWith('https://')) {
      child = Image.network(clean, fit: BoxFit.cover, errorBuilder: (_, _, _) => _fallback());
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
      color: PosColors.surfaceWarm,
      alignment: Alignment.center,
      child: const Icon(Icons.restaurant_rounded, size: 22, color: PosColors.goldDark),
    );
  }
}

class PosAreaChart extends StatelessWidget {
  const PosAreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 200,
  });

  final List<double> values;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _PosAreaChartPainter(values: values, labels: labels)),
    );
  }
}

class _PosAreaChartPainter extends CustomPainter {
  _PosAreaChartPainter({required this.values, required this.labels});
  final List<double> values;
  final List<String> labels;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxVal = values.reduce(math.max).clamp(100.0, double.infinity);
    const padL = 42.0;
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
          text: labelVal >= 1000 ? '₹${(labelVal / 1000).toStringAsFixed(0)}k' : '₹$labelVal',
          style: const TextStyle(color: PosColors.muted, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - 6));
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
      final mid = Offset((pts[i].dx + pts[i + 1].dx) / 2, (pts[i].dy + pts[i + 1].dy) / 2);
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
            PosColors.emerald.withValues(alpha: 0.32),
            PosColors.gold.withValues(alpha: 0.08),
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
      canvas.drawCircle(pts[i], 4, Paint()..color = PosColors.gold);
      canvas.drawCircle(pts[i], 4, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1.6);

      if (i < labels.length) {
        final tp = TextPainter(
          text: TextSpan(text: labels[i], style: const TextStyle(color: PosColors.muted, fontSize: 10)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pts[i].dx - tp.width / 2, padT + chartH + 8));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PosAreaChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.labels != labels;
}

class PosDonutChart extends StatelessWidget {
  const PosDonutChart({
    super.key,
    required this.slices,
    required this.centerTitle,
    required this.centerSubtitle,
  });

  final List<({String label, double value, Color color})> slices;
  final String centerTitle;
  final String centerSubtitle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      height: 170,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(size: const Size(170, 170), painter: _PosDonutPainter(slices)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(centerTitle, style: PosText.display(20, color: PosColors.emerald, weight: FontWeight.w600)),
              Text(centerSubtitle, style: PosText.body(10.5, color: PosColors.muted)),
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
      radius: size.width * 0.42,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.butt;

    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = PosColors.border);
      return;
    }

    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = (s.value / total) * math.pi * 2;
      canvas.drawArc(rect, start, math.max(sweep - 0.04, 0.02), false, paint..color = s.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PosDonutPainter oldDelegate) => oldDelegate.slices != slices;
}
