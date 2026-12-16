import 'package:material_ui/material_ui.dart';

/// Çizimlerdeki kesikli kenarlıklı kutu (Görsel ekle, Harf sırala & Cümle kur
/// kullanılmış yuvalar — sayfa 12, 13, 27).
class DashedRoundedBox extends StatelessWidget {
  const DashedRoundedBox({
    super.key,
    required this.child,
    required this.borderColor,
    this.backgroundColor = Colors.transparent,
    this.radius = 14,
    this.strokeWidth = 1.4,
    this.dashWidth = 5,
    this.dashSpace = 4,
  });

  final Widget child;
  final Color borderColor;
  final Color backgroundColor;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        borderColor: borderColor,
        backgroundColor: backgroundColor,
        radius: radius,
        strokeWidth: strokeWidth,
        dashWidth: dashWidth,
        dashSpace: dashSpace,
      ),
      child: child,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.borderColor,
    required this.backgroundColor,
    required this.radius,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashSpace,
  });

  final Color borderColor;
  final Color backgroundColor;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    if (backgroundColor != Colors.transparent) {
      canvas.drawRRect(rrect, Paint()..color = backgroundColor);
    }

    final path = Path()..addRRect(rrect.deflate(strokeWidth / 2));
    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.radius != radius;
}
