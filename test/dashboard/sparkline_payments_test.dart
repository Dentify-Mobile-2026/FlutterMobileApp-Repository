import 'package:dentify_flutter/core/theme/app_theme.dart';
import 'package:dentify_flutter/dashboard/presentation/widgets/sparkline_payments.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CapturedPathDraw {
  final Path path;
  final PaintingStyle style;
  final double strokeWidth;

  _CapturedPathDraw(this.path, this.style, this.strokeWidth);
}

class _SpyCanvas implements Canvas {
  final List<_CapturedPathDraw> paths = [];
  final List<Offset> circles = [];
  final List<Offset> lines = [];

  @override
  void drawPath(Path path, Paint paint) {
    paths.add(_CapturedPathDraw(path, paint.style, paint.strokeWidth));
  }

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    circles.add(c);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    lines.add(p1);
    lines.add(p2);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('SparklinePayments geometry', () {
    test('returns empty list for empty payments', () {
      expect(
        SparklinePayments.computePoints([], const Size(300, 104)),
        isEmpty,
      );
    });

    test('handles zero and equal values without NaN or edge clipping', () {
      final zeroPts = SparklinePayments.computePoints(
        [0.0, 0.0, 0.0],
        const Size(300, 104),
      );
      expect(zeroPts, hasLength(3));
      for (final p in zeroPts) {
        expect(p.dx.isFinite, isTrue);
        expect(p.dy.isFinite, isTrue);
        expect(p.dy, closeTo(52.0, 0.01));
      }

      final flatPts = SparklinePayments.computePoints(
        [100.0, 100.0],
        const Size(300, 104),
      );
      expect(flatPts, hasLength(2));
      expect(flatPts[0].dy, closeTo(52.0, 0.01));
      expect(flatPts[1].dy, closeTo(52.0, 0.01));
    });

    test('places two ascending payments inside vertical padding', () {
      final pts = SparklinePayments.computePoints(
        [100.0, 120.0],
        const Size(400, 104),
      );
      expect(pts, hasLength(2));
      // 120 está más arriba (menor Y) que 100, ambos con margen interno >= 14px
      expect(pts[0].dy, greaterThan(pts[1].dy));
      expect(pts[1].dy, greaterThanOrEqualTo(14.0));
      expect(pts[0].dy, lessThanOrEqualTo(90.0));
    });
  });

  group('SparklinePainter rendering', () {
    test('draws stroked connecting line and area fill for 2+ payments', () {
      final canvas = _SpyCanvas();
      final painter = SparklinePainter(
        data: const [100.0, 120.0],
        color: AppColors.success,
        hoveredIndex: -1,
      );

      painter.paint(canvas, const Size(400, 104));

      // 3 líneas guía horizontales = 6 extremos
      expect(canvas.lines, hasLength(6));

      // Debe existir al menos un Path trazado con PaintingStyle.stroke y ancho > 0
      final stroked =
          canvas.paths.where((p) => p.style == PaintingStyle.stroke).toList();
      final filled =
          canvas.paths.where((p) => p.style == PaintingStyle.fill).toList();
      expect(stroked, hasLength(1));
      expect(stroked.first.strokeWidth, greaterThan(0));
      expect(filled, hasLength(1));

      // Verifica que el trazo pase por los dos puntos
      final expected =
          SparklinePayments.computePoints([100.0, 120.0], const Size(400, 104));
      final bounds = stroked.first.path.getBounds();
      expect(bounds.left, closeTo(expected[0].dx, 0.5));
      expect(bounds.right, closeTo(expected[1].dx, 0.5));
    });

    test('draws single point without stroked line path', () {
      final canvas = _SpyCanvas();
      final painter = SparklinePainter(
        data: const [150.0],
        color: AppColors.success,
        hoveredIndex: -1,
      );

      painter.paint(canvas, const Size(300, 104));
      expect(
        canvas.paths.where((p) => p.style == PaintingStyle.stroke),
        isEmpty,
      );
      expect(canvas.circles, isNotEmpty);
    });
  });

  group('SparklinePayments widget interaction', () {
    testWidgets('shows and toggles selected payment tooltip on tap',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: SparklinePayments(
                payments: [100.0, 120.0],
                color: AppColors.success,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.textContaining('S/.'), findsNothing);

      // Tocar cerca del primer punto (aprox. 1/3 izquierdo)
      final paintFinder = find.byType(SparklinePayments);
      final topLeft = tester.getTopLeft(paintFinder);
      final size = tester.getSize(paintFinder);
      await tester.tapAt(
        Offset(topLeft.dx + size.width * 0.33, topLeft.dy + size.height / 2),
      );
      await tester.pump();

      expect(find.text('Pago #1: S/. 100.00'), findsOneWidget);

      // Volver a tocar el mismo punto oculta el tooltip
      await tester.tapAt(
        Offset(topLeft.dx + size.width * 0.33, topLeft.dy + size.height / 2),
      );
      await tester.pump();

      expect(find.text('Pago #1: S/. 100.00'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
