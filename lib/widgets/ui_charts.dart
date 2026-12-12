import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../core/theme/tokens.dart';

class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlight,
    this.height = 140,
    this.format,
  });

  final List<double> values;
  final List<String> labels;
  final int? highlight;
  final double height;
  final String Function(double)? format;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final maxVal = widget.values.isEmpty
        ? 1.0
        : max(widget.values.reduce(max), 1.0);
    final hi = _hover ?? widget.highlight ?? (widget.values.length - 1);
    final fmt = widget.format ?? (double v) => '${v.round()}';

    return Column(
      children: [
        const SizedBox(height: 22),
        SizedBox(
          height: widget.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < widget.values.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i < widget.values.length - 1 ? 8 : 0,
                    ),
                    child: GestureDetector(
                      onTap: () => setState(() => _hover = i),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomCenter,
                        children: [
                          if (i == hi)
                            Positioned(
                              top: -22,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.fg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  fmt(widget.values[i]),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          FractionallySizedBox(
                            heightFactor: max(0.04, widget.values[i] / maxVal),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              decoration: BoxDecoration(
                                color: i == hi
                                    ? AppColors.lime
                                    : AppColors.forest,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (int i = 0; i < widget.labels.length; i++)
              Expanded(
                child: Text(
                  widget.labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: i == hi ? AppColors.fg : AppColors.muted,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.values,
    this.labels,
    this.height = 160,
  });

  final List<double> values;
  final List<String>? labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LineChartPainter(values),
          ),
        ),
        if (labels != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final l in labels!)
                Text(
                  l,
                  style: const TextStyle(fontSize: 11, color: AppColors.muted),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (final f in [0.25, 0.5, 0.75]) {
      canvas.drawLine(
        Offset(0, size.height * f),
        Offset(size.width, size.height * f),
        gridPaint,
      );
    }

    final maxV = values.reduce(max) * 1.1;
    final minV = values.reduce(min) * 0.8;
    final span = max(maxV - minV, 1e-6);

    final pts = <Offset>[
      for (int i = 0; i < values.length; i++)
        Offset(
          (i / (values.length - 1)) * size.width,
          size.height - ((values[i] - minV) / span) * size.height,
        ),
    ];

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final dx = size.width / values.length / 2;
      path.cubicTo(
        pts[i - 1].dx + dx,
        pts[i - 1].dy,
        pts[i].dx - dx,
        pts[i].dy,
        pts[i].dx,
        pts[i].dy,
      );
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.lime.withValues(alpha: 0.28),
          AppColors.lime.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter old) => old.values != values;
}

class DonutPart {
  const DonutPart({required this.value, required this.color});
  final double value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.parts, this.size = 140});

  final List<DonutPart> parts;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DonutPainter(parts)),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts);
  final List<DonutPart> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.12;
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    final total = parts.fold<double>(0, (a, p) => a + p.value);
    if (total <= 0) return;

    var start = -pi / 2;
    const gap = 0.04;
    for (final p in parts) {
      final sweep = (p.value / total) * 2 * pi;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = p.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawArc(rect, start, max(0.02, sweep - gap), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.parts != parts;
}

class PgProgress extends StatelessWidget {
  const PgProgress({super.key, required this.value, this.height = 8});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final frac = (value.clamp(0, 100)) / 100.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (_, constraints) => Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 700),
            width: constraints.maxWidth * frac,
            height: height,
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}

class MapPinData {
  const MapPinData({required this.x, required this.y});
  final double x;
  final double y;
}

class MiniMap extends StatelessWidget {
  const MiniMap({
    super.key,
    this.height = 144,
    this.pins = const [MapPinData(x: 50, y: 50)],
  });

  final double height;
  final List<MapPinData> pins;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.mapBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (_, c) => Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _MapGridPainter())),
            for (final p in pins)
              Positioned(
                left: (c.maxWidth * (p.x / 100)) - 15,
                top: (c.maxHeight * (p.y / 100)) - 30,
                child: const Icon(
                  LucideIcons.mapPin,
                  size: 30,
                  color: AppColors.lime,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.lime.withValues(alpha: 0.045)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final road1 = Paint()
      ..color = AppColors.mapRoad1
      ..strokeWidth = 8;
    canvas.drawLine(
      Offset(size.width * 0.45, 0),
      Offset(size.width * 0.55, size.height),
      road1,
    );

    final road2 = Paint()
      ..color = AppColors.mapRoad2
      ..strokeWidth = 6;
    canvas.drawLine(
      Offset(0, size.height * 0.68),
      Offset(size.width, size.height * 0.55),
      road2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
