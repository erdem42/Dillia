import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Dillia Premium ekranı (çizim: sayfa 21).
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({
    super.key,
    required this.onPurchase,
    required this.onRestore,
  });

  final Future<void> Function({required bool annual}) onPurchase;
  final Future<void> Function() onRestore;

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  bool _annual = true;
  bool _busy = false;
  String? _errorText;

  Future<void> _handlePurchase() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.onPurchase(annual: _annual);
    } catch (_) {
      if (mounted) setState(() => _errorText = 'Satın alma tamamlanamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRestore() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.onRestore();
    } catch (_) {
      if (mounted) setState(() => _errorText = 'Satın alma tamamlanamadı.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('screen_premium'),
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: const Text('Premium'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dillia Premium',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 24),
              const _BenefitRow('Sınırsız yeni kelime'),
              const SizedBox(height: 12),
              const _BenefitRow('Kendi kelimelerinde de sınır yok'),
              const SizedBox(height: 12),
              const _BenefitRow('Reklam izlemek yok'),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: _PlanCard(
                      title: 'Aylık',
                      price: '₺00 / ay',
                      selected: !_annual,
                      onTap: () => setState(() => _annual = false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PlanCard(
                      title: 'Yıllık',
                      price: '₺00 / yıl',
                      badge: 'En uygun',
                      selected: _annual,
                      onTap: () => setState(() => _annual = true),
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 14),
                Text(
                  _errorText!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.wrong),
                ),
              ],
              const Spacer(),
              FilledButton(
                key: const Key('premium_continue_button'),
                onPressed: _busy ? null : _handlePurchase,
                child: const Text('Devam et'),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    key: const Key('premium_restore_button'),
                    onPressed: _busy ? null : _handleRestore,
                    child: const Text(
                      'Satın alımı geri yükle',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Şimdi değil',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check, color: AppColors.accentLight, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    this.badge,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String price;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.accentLight : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Text(
              price,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (badge != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF4C4A26),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Color(0xFFEAB308),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
