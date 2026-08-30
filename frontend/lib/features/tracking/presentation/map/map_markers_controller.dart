import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Geração de ícones de marcador para o mapa Sentinela GPS.
class MapMarkersController {
  static Future<BitmapDescriptor> generateNeonMarker(Color color) async {
    final double pixelRatio = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first.devicePixelRatio
        : 2.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(80 * pixelRatio, 80 * pixelRatio);
    final center = Offset(size.width / 2, size.height / 2);

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * pixelRatio);
    canvas.drawCircle(center, 28 * pixelRatio, glowPaint);
    canvas.drawCircle(center, 18 * pixelRatio, glowPaint);

    final ringPaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * pixelRatio;
    canvas.drawCircle(center, 12 * pixelRatio, ringPaint);

    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 6 * pixelRatio, corePaint);

    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 2 * pixelRatio, whitePaint);

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    picture.dispose();
    image.dispose();
    return BitmapDescriptor.fromBytes(bytes);
  }

  static Future<BitmapDescriptor> generateVehicleMarker(
    ui.Image img,
    Color color, {
    String? stoppedDuration,
  }) async {
    final double pixelRatio = ui.PlatformDispatcher.instance.views.isNotEmpty
        ? ui.PlatformDispatcher.instance.views.first.devicePixelRatio
        : 2.0;

    final double srcWidth = img.width.toDouble();
    final double srcHeight = img.height.toDouble();
    final double dstWidth = (kIsWeb ? 40.0 : 64.0) * pixelRatio;
    final double dstHeight = dstWidth * (srcHeight / srcWidth);
    final double extraHeight = stoppedDuration != null ? 30.0 * pixelRatio : 0.0;
    final size = Size(dstWidth, dstHeight + extraHeight);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    if (stoppedDuration != null) {
      final paintBg = Paint()
        ..color = const Color(0xFF1E222B).withValues(alpha: 0.95)
        ..style = PaintingStyle.fill;
      final paintBorder = Paint()
        ..color = const Color(0xFFFF6B00).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * pixelRatio;

      final textSpan = TextSpan(
        text: stoppedDuration,
        style: TextStyle(
          color: Colors.white,
          fontSize: 9.0 * pixelRatio,
          fontWeight: FontWeight.bold,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: ui.TextDirection.ltr,
      );
      textPainter.layout();

      final double bubbleWidth = textPainter.width + 12.0 * pixelRatio;
      final double bubbleHeight = textPainter.height + 6.0 * pixelRatio;
      final double bubbleLeft = (dstWidth - bubbleWidth) / 2;
      final double bubbleTop = 2.0 * pixelRatio;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bubbleLeft, bubbleTop, bubbleWidth, bubbleHeight),
        Radius.circular(6.0 * pixelRatio),
      );
      canvas.drawRRect(rect, paintBg);
      canvas.drawRRect(rect, paintBorder);

      final path = Path();
      final double arrowWidth = 6.0 * pixelRatio;
      final double arrowHeight = 4.0 * pixelRatio;
      final double arrowX = dstWidth / 2;
      final double arrowY = bubbleTop + bubbleHeight;
      path.moveTo(arrowX - arrowWidth / 2, arrowY);
      path.lineTo(arrowX + arrowWidth / 2, arrowY);
      path.lineTo(arrowX, arrowY + arrowHeight);
      path.close();
      canvas.drawPath(path, paintBg);

      textPainter.paint(
        canvas,
        Offset(
          bubbleLeft + (bubbleWidth - textPainter.width) / 2,
          bubbleTop + (bubbleHeight - textPainter.height) / 2,
        ),
      );
    }

    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, srcWidth, srcHeight),
      Rect.fromLTWH(0, extraHeight, dstWidth, dstHeight),
      Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.high,
    );

    final picture = recorder.endRecording();
    final imgMarker = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await imgMarker.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    imgMarker.dispose();
    return BitmapDescriptor.fromBytes(byteData!.buffer.asUint8List());
  }
}
