import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Oturum özeti ve tamamlanma bilgi ekranı + konfeti kutlaması:
/// - Egzersizler tamamlanınca konfeti patlaması ([ConfettiBurstOverlay]) eşliğinde açılır.
/// - Çalışılan kelime sayısı, Yeni / Pekişiyor / Oturmuş kutuları ve yarınki tekrar bilgisi.
/// - Alt kısımda yan yana "Oyna" ve "Bitir" düğmeleri.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({
    super.key,
    required this.totalWorked,
    required this.newCount,
    this.reinforcingCount = 0,
    this.masteredCount = 0,
    this.tomorrowDueCount,
    this.onPlay,
    required this.onFinish,
  });

  final int totalWorked;
  final int newCount;
  final int reinforcingCount;
  final int masteredCount;
  final int? tomorrowDueCount;
  final VoidCallback? onPlay;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final statsTomorrow =
        ref.watch(homeDashboardStatsProvider).asData?.value.tomorrowDueCount;
    final effectiveTomorrow = tomorrowDueCount ?? statsTomorrow ?? 0;

    return Scaffold(
      key: const Key('screen_session_summary'),
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  Center(
                    child: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: 0.45),
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.celebration_rounded,
                        size: 44,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    l10n.sessionSummaryTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.sessionSummarySubtitle(totalWorked),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppColors.accentLight,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.sessionSummaryCelebrationNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: _StageBox(
                          count: newCount,
                          label: l10n.sessionStageNew,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StageBox(
                          count: reinforcingCount,
                          label: l10n.sessionStageReinforcing,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StageBox(
                          count: masteredCount,
                          label: l10n.sessionStageMastered,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('session_summary_tomorrow_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 15,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Text(
                      l10n.sessionSummaryTomorrowDue(effectiveTomorrow),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            key: const Key('session_summary_play_button'),
                            onPressed: onPlay ??
                                () {
                                  ref
                                      .read(selectedTabProvider.notifier)
                                      .select(AppTab.play);
                                  onFinish();
                                },
                            child: Text(l10n.sessionSummaryPlayButton),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('session_summary_finish_button'),
                          onPressed: onFinish,
                          child: Text(l10n.sessionSummaryFinish),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Tek seferlik (sonlu süreli) konfeti patlaması: tıklamaları engellemez
          const Positioned.fill(
            child: IgnorePointer(
              child: ConfettiBurstOverlay(
                key: Key('confetti_celebration_overlay'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StageBox extends StatelessWidget {
  const _StageBox({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

/// Oturum bittiğinde patlayan renkli konfeti katmanı (2.2 sn tek seferlik animasyon).
class ConfettiBurstOverlay extends StatefulWidget {
  const ConfettiBurstOverlay({super.key});

  @override
  State<ConfettiBurstOverlay> createState() => _ConfettiBurstOverlayState();
}

class _ConfettiBurstOverlayState extends State<ConfettiBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  static const List<Color> _palette = [
    Color(0xFF2DD4BF),
    Color(0xFFFBBF24),
    Color(0xFFF43F5E),
    Color(0xFF38BDF8),
    Color(0xFFA855F7),
    Color(0xFF4ADE80),
    Color(0xFFFB923C),
  ];

  @override
  void initState() {
    super.initState();
    final rng = math.Random(42);
    _particles = List.generate(72, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.15;
      final speed = 260 + rng.nextDouble() * 440;
      return _ConfettiParticle(
        originXFactor: 0.18 + rng.nextDouble() * 0.64,
        originYFactor: 0.22 + rng.nextDouble() * 0.16,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 6 + rng.nextDouble() * 7,
        spin: (rng.nextDouble() - 0.5) * 14,
        color: _palette[i % _palette.length],
        isCircle: i % 3 == 0,
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        if (_controller.isCompleted) return const SizedBox.shrink();
        return CustomPaint(
          painter: _ConfettiPainter(
            progress: _controller.value,
            particles: _particles,
          ),
        );
      },
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.originXFactor,
    required this.originYFactor,
    required this.vx,
    required this.vy,
    required this.size,
    required this.spin,
    required this.color,
    required this.isCircle,
  });

  final double originXFactor;
  final double originYFactor;
  final double vx;
  final double vy;
  final double size;
  final double spin;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particles,
  });

  final double progress;
  final List<_ConfettiParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress * 1.8;
    const gravity = 520.0;
    final fade = (1.0 - Curves.easeInQuad.transform(progress)).clamp(0.0, 1.0);
    if (fade <= 0) return;

    final paint = Paint();
    for (final p in particles) {
      final x = p.originXFactor * size.width + p.vx * t * 0.55;
      final y =
          p.originYFactor * size.height + p.vy * t * 0.55 + 0.5 * gravity * t * t;
      if (y > size.height + 24 || x < -24 || x > size.width + 24) continue;

      paint.color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.58,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
