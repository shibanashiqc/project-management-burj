import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Tiny trend line for KPI cards.
class Sparkline extends StatelessWidget {
  const Sparkline(this.values, {super.key, required this.color});
  final List<double> values;
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (_, t, _) => CustomPaint(painter: _SparkPainter(values, color, t)),
      );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.t);
  final List<double> values;
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final maxV = values.reduce(math.max), minV = values.reduce(math.min);
    final range = (maxV - minV).abs() < 1e-9 ? 1 : maxV - minV;
    final pts = [
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1), size.height - 3 - (size.height - 6) * ((values[i] - minV) / range) * t),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]).createShader(Offset.zero & size));
    canvas.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.t != t || old.values != values;
}

class ChartSlice {
  const ChartSlice(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Donut chart with a centre label and a legend.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, required this.centerValue, required this.centerLabel, this.size = 150});
  final List<ChartSlice> slices;
  final String centerValue;
  final String centerLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = slices.fold<double>(0, (s, x) => s + x.value);
    final chart = SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, t, _) => CustomPaint(
          painter: _DonutPainter(slices, total, t, p.neutralSoft),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(centerValue, style: context.tt.headlineMedium),
              Text(centerLabel, style: context.tt.bodySmall),
            ]),
          ),
        ),
      ),
    );
    final legend = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      for (final s in slices)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            SizedBox(width: 92, child: Text(s.label, style: context.tt.bodySmall?.copyWith(color: p.text))),
            Text(s.value.toStringAsFixed(0), style: context.tt.labelLarge),
            const SizedBox(width: 6),
            Text(total == 0 ? '' : '${(s.value / total * 100).round()}%', style: context.tt.bodySmall),
          ]),
        ),
    ]);
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < size + 220) return Column(children: [chart, const SizedBox(height: 16), legend]);
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [chart, const SizedBox(width: 28), legend]);
    });
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.total, this.t, this.track);
  final List<ChartSlice> slices;
  final double total, t;
  final Color track;
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    if (total <= 0) return;
    var start = -math.pi / 2;
    const gap = 0.04;
    for (final s in slices) {
      if (s.value <= 0) continue;
      final sweep = (s.value / total) * math.pi * 2 * t;
      canvas.drawArc(rect, start + gap / 2, math.max(sweep - gap, 0.001), false, Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.t != t || old.total != total;
}

class BarSeries {
  const BarSeries(this.label, this.color, this.values);
  final String label;
  final Color color;
  final List<double> values;
}

/// Grouped bar chart with grid lines, axis labels and a legend.
class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.labels, required this.series, this.height = 220, this.formatValue});
  final List<String> labels;
  final List<BarSeries> series;
  final double height;
  final String Function(double)? formatValue;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 16, children: [
        for (final s in series)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: s.color, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Text(s.label, style: context.tt.bodySmall?.copyWith(color: p.text)),
          ]),
      ]),
      const SizedBox(height: 14),
      SizedBox(
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, t, _) => CustomPaint(
            painter: _BarPainter(labels, series, t, p, context.tt.labelMedium!, formatValue ?? _compact),
            size: Size.infinite,
          ),
        ),
      ),
    ]);
  }

  static String _compact(double v) {
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(v >= 1e7 ? 0 : 1)}M';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(v >= 1e4 ? 0 : 1)}K';
    return v.toStringAsFixed(0);
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.labels, this.series, this.t, this.p, this.labelStyle, this.fmt);
  final List<String> labels;
  final List<BarSeries> series;
  final double t;
  final Palette p;
  final TextStyle labelStyle;
  final String Function(double) fmt;

  TextPainter _text(String s, [TextStyle? style]) => TextPainter(text: TextSpan(text: s, style: style ?? labelStyle), textDirection: TextDirection.ltr)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final maxRaw = series.expand((s) => s.values).fold<double>(0, math.max);
    final niceMax = _niceCeil(maxRaw <= 0 ? 1 : maxRaw);
    const leftPad = 44.0, bottomPad = 24.0, ticks = 4;
    final chartH = size.height - bottomPad;
    final chartW = size.width - leftPad;
    final grid = Paint()
      ..color = p.border
      ..strokeWidth = 1;
    for (var i = 0; i <= ticks; i++) {
      final y = chartH - chartH * i / ticks;
      _dashed(canvas, Offset(leftPad, y), Offset(size.width, y), grid);
      final tp = _text(fmt(niceMax * i / ticks), labelStyle.copyWith(color: p.faint, fontSize: 11));
      tp.paint(canvas, Offset(leftPad - tp.width - 8, y - tp.height / 2));
    }
    final groupW = chartW / labels.length;
    final barW = math.min(18.0, (groupW * 0.6) / series.length);
    for (var g = 0; g < labels.length; g++) {
      final gx = leftPad + groupW * g + groupW / 2;
      final totalBarsW = barW * series.length + 4 * (series.length - 1);
      for (var s = 0; s < series.length; s++) {
        final v = g < series[s].values.length ? series[s].values[g] : 0.0;
        final h = chartH * (v / niceMax) * t;
        final x = gx - totalBarsW / 2 + s * (barW + 4);
        if (h > 0) {
          canvas.drawRRect(
            RRect.fromRectAndCorners(Rect.fromLTWH(x, chartH - h, barW, h), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)),
            Paint()..color = series[s].color,
          );
        }
      }
      final tp = _text(labels[g], labelStyle.copyWith(color: p.muted, fontSize: 11));
      tp.paint(canvas, Offset(gx - tp.width / 2, chartH + 8));
    }
  }

  void _dashed(Canvas c, Offset a, Offset b, Paint paint) {
    const dash = 4.0, gap = 4.0;
    var x = a.dx;
    while (x < b.dx) {
      c.drawLine(Offset(x, a.dy), Offset(math.min(x + dash, b.dx), a.dy), paint);
      x += dash + gap;
    }
  }

  static double _niceCeil(double v) {
    final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 2.5, 5, 10]) {
      if (m * exp >= v) return m * exp;
    }
    return 10 * exp;
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.t != t || old.series != series || old.p != p;
}

/// Circular progress ring with the percentage in the centre.
class ProgressRing extends StatelessWidget {
  const ProgressRing(this.percent, {super.key, this.size = 64, this.stroke = 7});
  final int percent;
  final double size, stroke;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Stack(fit: StackFit.expand, children: [
          CircularProgressIndicator(value: 1, strokeWidth: stroke, color: p.neutralSoft),
          CircularProgressIndicator(value: v, strokeWidth: stroke, color: percent >= 100 ? p.success : p.brand, strokeCap: StrokeCap.round),
          Center(child: Text('${(v * 100).round()}%', style: context.tt.titleSmall?.copyWith(fontSize: size * 0.22))),
        ]),
      ),
    );
  }
}
