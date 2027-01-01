part of 'charts_screen.dart';

// --- Data Model for Pie Slices ---
class _PieSliceData {
  final String categoryName;
  final double amount;
  final double percentage;
  final Color color;
  final String? iconId;

  const _PieSliceData({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    required this.color,
    this.iconId,
  });
}

// --- Custom Painter for Annual Trend Chart (3 Lines) ---
class _AnnualTrendPainter extends CustomPainter {
  final List<double> incomes;
  final List<double> expenses;
  final List<double> nets;
  final int? selectedMonthIndex;
  final List<String> monthLabels;

  _AnnualTrendPainter({
    required this.incomes,
    required this.expenses,
    required this.nets,
    required this.selectedMonthIndex,
    required this.monthLabels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padding = EdgeInsets.fromLTRB(40.0, 16.0, 16.0, 26.0);
    final plotW = size.width - padding.left - padding.right;
    final plotH = size.height - padding.top - padding.bottom;

    if (plotW <= 0 || plotH <= 0) return;

    // Find min and max for scaling
    double maxVal = 100.0;
    double minVal = 0.0;

    for (int i = 0; i < 12; i++) {
      maxVal = math.max(maxVal, math.max(incomes[i], math.max(expenses[i], nets[i])));
      minVal = math.min(minVal, nets[i]);
    }

    // Add 12% headroom
    final double range = (maxVal - minVal) * 1.15;
    final double safeRange = range <= 0.0001 ? 100.0 : range;

    double getY(double val) {
      final norm = (val - minVal) / safeRange;
      return padding.top + plotH - (norm * plotH);
    }

    double getX(int idx) {
      return padding.left + (plotW / 11) * idx;
    }

    // 1. Draw horizontal grid lines & Y labels
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    const gridLines = 4;
    for (int i = 0; i <= gridLines; i++) {
      final v = minVal + (safeRange / gridLines) * i;
      final y = getY(v);

      canvas.drawLine(Offset(padding.left, y), Offset(size.width - padding.right, y), gridPaint);

      // Y Label
      final span = TextSpan(
        text: _formatYValue(v),
        style: const TextStyle(fontSize: 10, color: Colors.white38),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(padding.left - tp.width - 6, y - tp.height / 2));
    }

    // 2. Draw Zero baseline if minVal < 0
    if (minVal < 0) {
      final zeroY = getY(0.0);
      final zeroPaint = Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(padding.left, zeroY), Offset(size.width - padding.right, zeroY), zeroPaint);
    }

    // 3. Highlight column for selected month
    if (selectedMonthIndex != null && selectedMonthIndex! >= 0 && selectedMonthIndex! < 12) {
      final selX = getX(selectedMonthIndex!);
      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..strokeWidth = plotW / 12;
      canvas.drawLine(
        Offset(selX, padding.top),
        Offset(selX, padding.top + plotH),
        highlightPaint,
      );

      final lineIndicator = Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(selX, padding.top),
        Offset(selX, padding.top + plotH),
        lineIndicator,
      );
    }

    // 4. Draw Incomes curve (Green)
    _drawCurve(
      canvas: canvas,
      values: incomes,
      color: const Color(0xFF10B981),
      strokeWidth: 2.2,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: true,
    );

    // 5. Draw Expenses curve (Red)
    _drawCurve(
      canvas: canvas,
      values: expenses,
      color: const Color(0xFFEF4444),
      strokeWidth: 2.2,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: true,
    );

    // 6. Draw Net profit curve (Orange)
    _drawCurve(
      canvas: canvas,
      values: nets,
      color: const Color(0xFFF97316),
      strokeWidth: 2.8,
      getX: getX,
      getY: getY,
      plotH: plotH,
      paddingTop: padding.top,
      showGradient: false,
    );

    // 7. Draw X Axis Month Labels
    for (int i = 0; i < 12; i++) {
      final x = getX(i);
      final isSel = selectedMonthIndex == i;
      final span = TextSpan(
        text: monthLabels[i],
        style: TextStyle(
          fontSize: 10.5,
          color: isSel ? Colors.white : Colors.white54,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
      );
      final tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - padding.bottom + 6));
    }
  }

  void _drawCurve({
    required Canvas canvas,
    required List<double> values,
    required Color color,
    required double strokeWidth,
    required double Function(int) getX,
    required double Function(double) getY,
    required double plotH,
    required double paddingTop,
    required bool showGradient,
  }) {
    final path = Path();
    final points = <Offset>[];

    for (int i = 0; i < 12; i++) {
      points.add(Offset(getX(i), getY(values[i])));
    }

    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX1 = p0.dx + (p1.dx - p0.dx) / 2;
      final controlY1 = p0.dy;
      final controlX2 = p0.dx + (p1.dx - p0.dx) / 2;
      final controlY2 = p1.dy;
      path.cubicTo(controlX1, controlY1, controlX2, controlY2, p1.dx, p1.dy);
    }

    // Gradient fill under curve
    if (showGradient) {
      final fillPath = Path.from(path)
        ..lineTo(points.last.dx, paddingTop + plotH)
        ..lineTo(points.first.dx, paddingTop + plotH)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(points.first.dx, paddingTop, points.last.dx - points.first.dx, plotH))
        ..style = PaintingStyle.fill;

      canvas.drawPath(fillPath, fillPaint);
    }

    // Stroke line
    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, strokePaint);

    // Draw dots at points
    final dotPaint = Paint()..color = color;
    final dotBorderPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      final isSel = selectedMonthIndex == i;
      final radius = isSel ? 5.5 : 3.0;

      canvas.drawCircle(pt, radius, dotPaint);
      canvas.drawCircle(pt, radius, dotBorderPaint);
    }
  }

  String _formatYValue(double val) {
    if (val.abs() >= 1000) {
      return '${(val / 1000).toStringAsFixed(1)}k';
    }
    return val.toStringAsFixed(0);
  }

  @override
  bool shouldRepaint(covariant _AnnualTrendPainter oldDelegate) {
    return oldDelegate.selectedMonthIndex != selectedMonthIndex ||
        oldDelegate.incomes != incomes ||
        oldDelegate.expenses != expenses ||
        oldDelegate.nets != nets;
  }
}

// --- Custom Painter for Donut Pie Chart ---
class _MonthlyExpensePiePainter extends CustomPainter {
  final List<_PieSliceData> slices;
  final int? selectedIndex;

  _MonthlyExpensePiePainter({
    required this.slices,
    this.selectedIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 8;
    final innerRadius = outerRadius * 0.58;

    double total = 0.0;
    for (final s in slices) {
      total += s.amount;
    }
    if (total <= 0.0001) return;

    double startAngle = -math.pi / 2;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      final sweepAngle = (slice.amount / total) * 2 * math.pi;
      final isSelected = selectedIndex == i;

      final currentOuter = isSelected ? outerRadius + 5.0 : outerRadius;
      final currentInner = isSelected ? innerRadius - 2.0 : innerRadius;

      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.fill;

      // Build donut slice path
      final path = Path()
        ..arcTo(
          Rect.fromCircle(center: center, radius: currentOuter),
          startAngle + 0.015,
          sweepAngle - 0.03,
          false,
        )
        ..arcTo(
          Rect.fromCircle(center: center, radius: currentInner),
          startAngle + sweepAngle - 0.015,
          -(sweepAngle - 0.03),
          false,
        )
        ..close();

      canvas.drawPath(path, paint);

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyExpensePiePainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex || oldDelegate.slices != slices;
  }
}
