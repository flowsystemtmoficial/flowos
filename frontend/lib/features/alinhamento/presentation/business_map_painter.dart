import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'business_map_layout.dart';

class BizMapPainter extends CustomPainter {
  final BizMapLayout layout;
  final List<Map<String, dynamic>> stages;
  final String? selected;
  BizMapPainter({required this.layout, required this.stages, this.selected});

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFF8BAAFF).withValues(alpha: .10);
    for (var x = 12.0; x < size.width; x += 28) {
      for (var y = 12.0; y < size.height; y += 28) {
        canvas.drawCircle(Offset(x, y), 1, grid);
      }
    }
    for (final stage in stages) {
      final id = stage['id'].toString();
      final origin = layout.positions[id];
      if (origin == null) continue;
      for (final edge in stage['transitions'] as List? ?? []) {
        final destination = layout.positions[edge['to']];
        if (destination == null) continue;
        final active = selected == id || selected == edge['to'];
        final color = bizMapColors[bizStageLane(id)];
        final back = destination.dx <= origin.dx;
        final start = back
            ? origin + Offset(122, bizNodeSize.height)
            : origin + const Offset(244, 86);
        final end = destination + const Offset(0, 86);
        final path = Path()..moveTo(start.dx, start.dy);
        if (back) {
          final bottom = math.max(start.dy, end.dy) + 90;
          final detourX = end.dx - 42;
          path.cubicTo(start.dx, bottom, detourX, bottom, detourX, bottom);
          path.lineTo(detourX, end.dy + 45);
          path.quadraticBezierTo(detourX, end.dy, end.dx, end.dy);
        } else {
          final bend = math.max(65.0, (end.dx - start.dx) / 2);
          path.cubicTo(
            start.dx + bend,
            start.dy,
            end.dx - bend,
            end.dy,
            end.dx,
            end.dy,
          );
        }
        final paint = Paint()
          ..color = color.withValues(
            alpha: selected == null || active ? .7 : .12,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 3 : 1.8;
        if (back) {
          for (final metric in path.computeMetrics()) {
            for (var distance = 0.0; distance < metric.length; distance += 14) {
              canvas.drawPath(
                metric.extractPath(
                  distance,
                  math.min(distance + 7, metric.length),
                ),
                paint,
              );
            }
          }
        } else {
          canvas.drawPath(path, paint);
        }
        final tangent = path.computeMetrics().first.getTangentForOffset(
          path.computeMetrics().first.length - 1,
        );
        if (tangent == null) continue;
        final angle = tangent.angle;
        final arrow = Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(
            end.dx - 10 * math.cos(angle - .5),
            end.dy - 10 * math.sin(angle - .5),
          )
          ..lineTo(
            end.dx - 10 * math.cos(angle + .5),
            end.dy - 10 * math.sin(angle + .5),
          )
          ..close();
        canvas.drawPath(arrow, Paint()..color = paint.color);
        if (active) {
          final metric = path.computeMetrics().first;
          final center = metric
              .getTangentForOffset(metric.length / 2)!
              .position;
          final text = TextPainter(
            text: TextSpan(
              text: edge['condition'].toString(),
              style: TextStyle(color: color, fontSize: 12, fontFamily: 'Inter'),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 2,
          )..layout(maxWidth: 200);
          final rect = Rect.fromCenter(
            center: center,
            width: text.width + 18,
            height: text.height + 12,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(8)),
            Paint()..color = const Color(0xFF111723),
          );
          text.paint(canvas, rect.topLeft + const Offset(9, 6));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant BizMapPainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.stages != stages ||
      oldDelegate.layout != layout;
}
