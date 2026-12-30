import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/dillia_logo.dart';

/// Uygulama açılış (Splash) ekranı:
/// Mat arduvaz zemin (#162123) üzerinde Dillia logosunu ve marka yazısını
/// hiçbir ölçekleme veya konum kayması olmadan sabit yerinde aydınlatarak gösterir.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 1350),
  });

  final VoidCallback onFinished;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.forward();

    _finishTimer = Timer(widget.duration, () {
      if (mounted) {
        widget.onFinished();
      }
    });
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: DilliaBrandColors.splashBackground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        key: const Key('screen_splash'),
        backgroundColor: DilliaBrandColors.splashBackground,
        resizeToAvoidBottomInset: false,
        body: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          removeBottom: true,
          removeLeft: true,
          removeRight: true,
          child: SizedBox.expand(
            child: Center(
              child: RepaintBoundary(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: const DilliaBrandLogo(
                    key: Key('splash_brand_logo'),
                    iconSize: 68,
                    textColor: Color(0xFFF3F7F6),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
