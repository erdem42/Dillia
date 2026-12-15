import 'package:material_ui/material_ui.dart';

/// Elle fotoğraf kaydırıyormuş gibi tam genişlikte sağdan sola kayma geçişi.
///
/// - Yeni gelen ekran: sağdan (`Offset(1, 0)`) ortaya (`Offset.zero`) kayar.
/// - Çıkan eski ekran: ortadan (`Offset.zero`) sola (`Offset(-1, 0)`) kayar.
class PhotoSlideSwitcher extends StatelessWidget {
  const PhotoSlideSwitcher({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 580),
    this.reverse = false,
  });

  final Widget child;
  final Duration duration;
  final bool reverse;

  @override
  Widget build(BuildContext context) {
    final currentKey = child.key;

    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeInOutCubic,
        switchOutCurve: Curves.easeInOutCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          fit: StackFit.expand,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        ),
        transitionBuilder: (widget, animation) {
          final isIncoming = widget.key == currentKey;
          // Reverse animation (çıkış): 1 -> 0 gider, bu yüzden Tween'de
          // begin = hedef (sol), end = başlangıç (orta).
          final incomingBegin =
              reverse ? const Offset(-1.0, 0.0) : const Offset(1.0, 0.0);
          final outgoingEnd =
              reverse ? const Offset(1.0, 0.0) : const Offset(-1.0, 0.0);

          final position = isIncoming
              ? Tween<Offset>(
                  begin: incomingBegin,
                  end: Offset.zero,
                ).animate(animation)
              : Tween<Offset>(
                  begin: outgoingEnd,
                  end: Offset.zero,
                ).animate(animation);

          return SlideTransition(
            position: position,
            child: widget,
          );
        },
        child: child,
      ),
    );
  }
}
