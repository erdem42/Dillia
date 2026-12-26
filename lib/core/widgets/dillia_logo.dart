import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Dillia marka renkleri (splash ekranı ve resmi logo gradyanı).
abstract final class DilliaBrandColors {
  static const Color splashBackground = Color(0xFF010216);
  static const Color splashGlow = Color(0xFF006DFC);
  static const Color logoCyan = Color(0xFF01CAFE);
  static const Color logoAzure = Color(0xFF0086FE);
  static const Color logoBlue = Color(0xFF0055FC);
}

/// Dillia resmi uygulama ikonu:
/// Yuvarlatılmış sol köşeli kalın "D" harfi ve içinde konuşma balonu boşluğu
/// (camgöbeği -> elektrik mavisi gradyan).
class DilliaLogoMark extends StatelessWidget {
  const DilliaLogoMark({
    super.key,
    this.size = 44,
    this.useBrandGradient = true,
  });

  final double size;

  /// `true` iken resmi mavi-camgöbeği Dillia marka gradyanını kullanır;
  /// `false` iken aktif tema vurgu rengini kullanır.
  final bool useBrandGradient;

  @override
  Widget build(BuildContext context) {
    final colors = useBrandGradient
        ? const <Color>[
            DilliaBrandColors.logoCyan,
            DilliaBrandColors.logoAzure,
            DilliaBrandColors.logoBlue,
          ]
        : <Color>[
            AppColors.accentLight,
            AppColors.accent,
          ];

    return Semantics(
      image: true,
      label: 'Dillia',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DilliaLogoPainter(colors: colors),
        ),
      ),
    );
  }
}

/// Dillia yatay marka kilidi: solda konuşma balonlu D logosu, sağda kalın "Dillia" yazısı.
class DilliaBrandLogo extends StatelessWidget {
  const DilliaBrandLogo({
    super.key,
    this.iconSize = 68,
    this.textColor,
    this.spacing,
  });

  final double iconSize;
  final Color? textColor;
  final double? spacing;

  @override
  Widget build(BuildContext context) {
    final effectiveGap = spacing ?? (iconSize * 0.22);
    final fontSize = iconSize * 0.76;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DilliaLogoMark(size: iconSize),
        SizedBox(width: effectiveGap),
        Text(
          'Dillia',
          style: TextStyle(
            fontFamily: 'Inter',
            color: textColor ?? Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            height: 1.0,
            letterSpacing: -fontSize * 0.025,
          ),
        ),
      ],
    );
  }
}

class _DilliaLogoPainter extends CustomPainter {
  const _DilliaLogoPainter({required this.colors});

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 100x100 referans koordinat sisteminde dış "D" formu
    final sx = w / 100.0;
    final sy = h / 100.0;

    const left = 6.0;
    const top = 4.0;
    const bottom = 96.0;
    const cornerR = 8.5;
    const flatRight = 47.0;
    const curveRadius = (bottom - top) / 2.0; // 46.0 -> sağ uç x = 93.0

    final outerD = Path()
      ..moveTo(left, top + cornerR)
      ..quadraticBezierTo(left, top, left + cornerR, top)
      ..lineTo(flatRight, top)
      ..arcTo(
        Rect.fromCircle(
          center: const Offset(flatRight, (top + bottom) / 2.0),
          radius: curveRadius,
        ),
        -math.pi / 2,
        math.pi,
        false,
      )
      ..lineTo(left + cornerR, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - cornerR)
      ..close();

    // İç konuşma balonu boşluğu (oval gövde + sol alta uzanan kuyruk)
    final bubbleOval = Path()
      ..addOval(
        Rect.fromCenter(
          center: const Offset(47.5, 48.0),
          width: 49.0,
          height: 43.0,
        ),
      );

    final bubbleTail = Path()
      ..moveTo(28.0, 57.5)
      ..lineTo(20.5, 76.5)
      ..quadraticBezierTo(19.8, 78.2, 21.6, 77.2)
      ..lineTo(40.5, 66.5)
      ..close();

    final innerSpeechBubble = Path.combine(
      PathOperation.union,
      bubbleOval,
      bubbleTail,
    );

    final combinedReference = Path.combine(
      PathOperation.difference,
      outerD,
      innerSpeechBubble,
    );

    final matrix = Matrix4.diagonal3Values(sx, sy, 1.0);
    final scaledPath = combinedReference.transform(matrix.storage);

    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: colors.length == 3 ? const [0.0, 0.52, 1.0] : null,
      ).createShader(Offset.zero & size);

    canvas.drawPath(scaledPath, paint);
  }

  @override
  bool shouldRepaint(covariant _DilliaLogoPainter oldDelegate) {
    if (oldDelegate.colors.length != colors.length) return true;
    for (var i = 0; i < colors.length; i++) {
      if (oldDelegate.colors[i] != colors[i]) return true;
    }
    return false;
  }
}
