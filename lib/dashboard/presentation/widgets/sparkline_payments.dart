import 'dart:math' as math;

import 'package:dentify_flutter/core/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Gráfico de tendencia de últimos pagos con línea continua, área suavizada
/// y puntos interactivos tanto en móvil (tap) como en web (hover/click).
class SparklinePayments extends StatefulWidget {
  final List<double> payments;
  final Color color;
  final double height;

  const SparklinePayments({
    required this.payments,
    required this.color,
    this.height = 104,
    super.key,
  });

  /// Calcula las coordenadas (x, y) de cada punto dentro del lienzo respetando
  /// márgenes internos para evitar recortes en los bordes y divisiones por cero.
  @visibleForTesting
  static List<Offset> computePoints(
    List<double> data,
    Size size, {
    double horizontalPadding = 16.0,
    double verticalPadding = 14.0,
  }) {
    if (data.isEmpty || size.width <= 0 || size.height <= 0) {
      return const [];
    }

    final usableWidth = math.max(1.0, size.width - 2 * horizontalPadding);
    final usableHeight = math.max(1.0, size.height - 2 * verticalPadding);

    final minv = data.reduce(math.min);
    final maxv = data.reduce(math.max);
    final hasRange = maxv > minv && maxv > 0;
    final rangeMin =
        hasRange ? math.max(0.0, minv - (maxv - minv) * 0.35) : 0.0;
    final span = hasRange ? math.max(1e-9, maxv - rangeMin) : 1.0;

    return List<Offset>.generate(data.length, (i) {
      final double x;
      if (data.length == 1) {
        x = size.width / 2;
      } else if (data.length <= 3) {
        final spacing = usableWidth / (data.length + 1);
        x = horizontalPadding + spacing * (i + 1);
      } else {
        x = horizontalPadding + usableWidth * (i / (data.length - 1));
      }

      final double norm;
      if (!hasRange) {
        norm = 0.5;
      } else {
        norm = ((data[i] - rangeMin) / span).clamp(0.0, 1.0);
      }
      final y = verticalPadding + usableHeight * (1 - norm);
      return Offset(x, y);
    });
  }

  @override
  State<SparklinePayments> createState() => _SparklinePaymentsState();
}

class _SparklinePaymentsState extends State<SparklinePayments> {
  int _activeIndex = -1;

  int _findClosestIndex(Offset localPosition, Size size) {
    final points = SparklinePayments.computePoints(widget.payments, size);
    if (points.isEmpty) return -1;
    var bestIdx = -1;
    var bestDist = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final dist = (points[i].dx - localPosition.dx).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  @override
  Widget build(BuildContext context) {
    final hasActive =
        _activeIndex >= 0 && _activeIndex < widget.payments.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasActive)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Pago #${_activeIndex + 1}: S/. ${widget.payments[_activeIndex].toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: widget.color,
                ),
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 300.0;
            final size = Size(width, widget.height);

            return MouseRegion(
              onHover: (evt) {
                final idx = _findClosestIndex(evt.localPosition, size);
                if (idx != _activeIndex) {
                  setState(() => _activeIndex = idx);
                }
              },
              onExit: (_) {
                if (_activeIndex != -1) {
                  setState(() => _activeIndex = -1);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (evt) {
                  final idx = _findClosestIndex(evt.localPosition, size);
                  setState(() => _activeIndex = _activeIndex == idx ? -1 : idx);
                },
                child: SizedBox(
                  width: width,
                  height: widget.height,
                  child: CustomPaint(
                    size: size,
                    painter: SparklinePainter(
                      data: widget.payments,
                      color: widget.color,
                      hoveredIndex: _activeIndex,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Painter dedicado para la línea de tendencia, área degradada, grilla sutil y puntos.
@visibleForTesting
class SparklinePainter extends CustomPainter {
  static const double horizontalPadding = 16.0;
  static const double verticalPadding = 14.0;

  final List<double> data;
  final Color color;
  final int hoveredIndex;

  SparklinePainter({
    required this.data,
    required this.color,
    required this.hoveredIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty || size.width <= 0 || size.height <= 0) return;

    final usableHeight = math.max(1.0, size.height - 2 * verticalPadding);
    final baseY = verticalPadding + usableHeight;

    // Líneas guía horizontales sutiles
    final gridPaint = Paint()
      ..color = AppColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final fraction in const [0.0, 0.5, 1.0]) {
      final gy = verticalPadding + usableHeight * fraction;
      canvas.drawLine(
        Offset(horizontalPadding, gy),
        Offset(size.width - horizontalPadding, gy),
        gridPaint,
      );
    }

    final points = SparklinePayments.computePoints(
      data,
      size,
      horizontalPadding: horizontalPadding,
      verticalPadding: verticalPadding,
    );
    if (points.isEmpty) return;

    if (points.length >= 2) {
      final linePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].dx, points[i].dy);
      }

      // Relleno suave debajo de la línea de tendencia
      final areaPath = Path.from(linePath)
        ..lineTo(points.last.dx, baseY)
        ..lineTo(points.first.dx, baseY)
        ..close();

      final areaPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.20),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(0, verticalPadding, size.width, usableHeight));

      canvas.drawPath(areaPath, areaPaint);

      // Trazo de la línea (PaintingStyle.stroke obligatorio para que dibuje la línea)
      final linePaint = Paint()
        ..color = color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(linePath, linePaint);
    }

    final haloPaint = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = AppColors.surface
      ..style = PaintingStyle.fill;
    final dotPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < points.length; i++) {
      final isHovered = i == hoveredIndex;
      final radius = isHovered ? 6.5 : 4.5;
      if (isHovered) {
        canvas.drawCircle(points[i], 11.0, haloPaint);
      }
      canvas.drawCircle(points[i], radius + 2.0, borderPaint);
      canvas.drawCircle(
        points[i],
        radius,
        dotPaint..color = isHovered ? color : color.withValues(alpha: 0.92),
      );
    }
  }

  @override
  bool shouldRepaint(covariant SparklinePainter oldDelegate) {
    return oldDelegate.hoveredIndex != hoveredIndex ||
        oldDelegate.color != color ||
        !listEquals(oldDelegate.data, data);
  }
}
