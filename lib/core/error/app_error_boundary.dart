import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../navigation/navigation_providers.dart';
import 'unexpected_error_controller.dart';
import 'unexpected_error_screen.dart';

/// Uygulamanın tamamını saran hata sarmalayıcısı.
/// Beklenmeyen hata olunca Navigator'ı gizler ve hata ekranını gösterir.
/// Navigator yerinde kalır; "Ana sayfaya dön" yığını temizleyip ana
/// sekmeye geçer.
class AppErrorBoundary extends ConsumerWidget {
  const AppErrorBoundary({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasError = ref.watch(unexpectedErrorProvider);

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: hasError,
          child: TickerMode(enabled: !hasError, child: child),
        ),
        if (hasError)
          UnexpectedErrorScreen(onBackToHome: () => _backToHome(ref)),
      ],
    );
  }

  void _backToHome(WidgetRef ref) {
    ref.read(appNavigatorKeyProvider).currentState?.popUntil(
          (route) => route.isFirst,
        );
    ref.read(selectedTabProvider.notifier).select(AppTab.home);
    ref.read(unexpectedErrorProvider.notifier).reset();
  }
}
