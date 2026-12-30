import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Dillia marka renkleri (doğal, mat arduvaz zemin ve sade turkuaz-yeşim marka tonu).
abstract final class DilliaBrandColors {
  static const Color splashBackground = Color(0xFF162123);
  static const Color splashGlow = Color(0xFF14B8A6);
  static const Color logoTealLight = Color(0xFF1EC4B0);
  static const Color logoTeal = Color(0xFF14B8A6);
  static const Color logoTealDeep = Color(0xFF0F9D8E);
}

/// Dillia resmi uygulama ikonu:
/// Yuvarlatılmış sol köşeli kalın "D" harfi ve içinde konuşma balonu boşluğu
/// (abartısız, doğal marka yeşimi/turkuazı).
class DilliaLogoMark extends StatelessWidget {
  const DilliaLogoMark({
    super.key,
    this.size = 44,
    this.useBrandGradient = true,
  });

  final double size;

  /// `true` iken resmi Dillia marka rengini kullanır;
  /// `false` iken aktif tema vurgu rengini kullanır.
  final bool useBrandGradient;

  @override
  Widget build(BuildContext context) {
    final colors = useBrandGradient
        ? const <Color>[
            DilliaBrandColors.logoTealLight,
            DilliaBrandColors.logoTealDeep,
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
    final fontSize = iconSize * 0.74;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        DilliaLogoMark(size: iconSize),
        SizedBox(width: effectiveGap),
        Text(
          'Dillia',
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToFirstAscent: false,
            applyHeightToLastDescent: false,
          ),
          style: TextStyle(
            fontFamily: 'Inter',
            color: textColor ?? const Color(0xFFF3F7F6),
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

    const left = 7.0;
    const top = 6.0;
    const bottom = 94.0;
    const cornerR = 10.0;
    const flatRight = 48.0;
    const curveRadius = (bottom - top) / 2.0; // 44.0 -> sağ uç x = 92.0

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

    // İç konuşma balonu boşluğu (yumuşak kapsül gövde + sol alta uzanan temiz kuyruk)
    final bubbleBody = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(48.0, 48.0),
            width: 46.0,
            height: 39.0,
          ),
          const Radius.circular(18.5),
        ),
      );

    final bubbleTail = Path()
      ..moveTo(29.5, 57.0)
      ..lineTo(22.0, 74.5)
      ..quadraticBezierTo(21.2, 76.2, 23.0, 75.2)
      ..lineTo(41.0, 65.5)
      ..close();

    final innerSpeechBubble = Path.combine(
      PathOperation.union,
      bubbleBody,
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
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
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

/// Resmi 4 renkli Google "G" vektör logosu.
class GoogleLogoMark extends StatelessWidget {
  const GoogleLogoMark({
    super.key,
    this.size = 20,
    this.opacity = 1.0,
  });

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    Widget mark = SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: _GoogleLogoPainter(),
      ),
    );
    if (opacity < 1.0) {
      mark = Opacity(opacity: opacity, child: mark);
    }
    return ExcludeSemantics(child: mark);
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  static const Color _blue = Color(0xFF4285F4);
  static const Color _green = Color(0xFF34A853);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = s * 0.47;
    final innerR = s * 0.278;

    // Ana halka: -41° ile 0° arası sağ üst açıklık hariç tam daire halkası
    const gapStartRad = -41.0 * math.pi / 180.0;
    const ringStartRad = 0.0;

    final outerCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: outerR));
    final innerCircle = Path()
      ..addOval(Rect.fromCircle(center: center, radius: innerR));

    // Sağ üst açıklık kama kesiti (-41° .. 0°)
    final gapWedge = _wedge(center, outerR * 1.3, gapStartRad, -gapStartRad);

    final openRing = Path.combine(
      PathOperation.difference,
      Path.combine(PathOperation.difference, outerCircle, innerCircle),
      gapWedge,
    );

    // Sağ yatay çubuk (dış daire sınırıyla kırpılmış)
    final barHalfH = (outerR - innerR) * 0.48;
    final barRect = Path()
      ..addRect(
        Rect.fromLTRB(
          center.dx,
          center.dy - barHalfH,
          center.dx + outerR,
          center.dy + barHalfH,
        ),
      );
    final clippedBar = Path.combine(
      PathOperation.intersect,
      barRect,
      outerCircle,
    );

    // 4 resmi renk dilimi açıları (derece -> radyan)
    double deg(double d) => d * math.pi / 180.0;
    final rSlice = outerR * 1.4;

    final bluePart = Path.combine(
      PathOperation.union,
      clippedBar,
      Path.combine(
        PathOperation.intersect,
        openRing,
        _wedge(center, rSlice, ringStartRad, deg(52)),
      ),
    );
    final greenPart = Path.combine(
      PathOperation.intersect,
      openRing,
      _wedge(center, rSlice, deg(52), deg(96)),
    );
    final yellowPart = Path.combine(
      PathOperation.intersect,
      openRing,
      _wedge(center, rSlice, deg(148), deg(64)),
    );
    final redPart = Path.combine(
      PathOperation.intersect,
      openRing,
      _wedge(center, rSlice, deg(212), deg(107)),
    );

    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    canvas.drawPath(bluePart, paint..color = _blue);
    canvas.drawPath(greenPart, paint..color = _green);
    canvas.drawPath(yellowPart, paint..color = _yellow);
    canvas.drawPath(redPart, paint..color = _red);
  }

  static Path _wedge(
    Offset center,
    double radius,
    double startRad,
    double sweepRad,
  ) {
    return Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        startRad,
        sweepRad,
        false,
      )
      ..close();
  }

  @override
  bool shouldRepaint(covariant _GoogleLogoPainter oldDelegate) => false;
}
