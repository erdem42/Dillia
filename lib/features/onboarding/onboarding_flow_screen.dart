import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Başlangıç (onboarding) akışı (spec bölüm 22, çizim: sayfa 22, 23, 24, 28, 37–40, 44).
///
/// İki giriş:
/// - **Öğren**: Dil seçimi (Türkçe) → Hesap oluştur (Google / "Şimdi değil")
///   → Nasıl çalışır → Hatırlatma → Ana sayfa.
/// - **Zaten hesabım var**: Google ile giriş → İlerlemen yükleniyor → Ana sayfa
///   (kayıt yoksa "Bu hesapla kayıt bulunamadı" ekranı).
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.onComplete,
    this.onGoogleSignUp,
    this.onGoogleSignIn,
  });

  final VoidCallback onComplete;

  /// `true` = yeni hesap açıldı, `false` = bu hesapla zaten kayıt var.
  final Future<bool> Function()? onGoogleSignUp;

  /// `true` = kayıt bulundu ve yüklendi, `false` = kayıt bulunamadı.
  final Future<bool> Function()? onGoogleSignIn;

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

enum _Step {
  welcome,
  language,
  createAccount,
  accountExists,
  signIn,
  accountNotFound,
  loadingProgress,
  howItWorks,
  reminder,
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  _Step _step = _Step.welcome;
  String _reminderHour = '20:00';
  String? _authError;

  Future<void> _trySignUp() async {
    setState(() => _authError = null);
    if (widget.onGoogleSignUp == null) {
      setState(() => _step = _Step.howItWorks);
      return;
    }
    try {
      final created = await widget.onGoogleSignUp!();
      if (!mounted) return;
      setState(
        () => _step = created ? _Step.howItWorks : _Step.accountExists,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _authError = 'Giriş yapılamadı. Tekrar dene.');
    }
  }

  Future<void> _trySignIn() async {
    setState(() {
      _authError = null;
      _step = _Step.loadingProgress;
    });
    if (widget.onGoogleSignIn == null) {
      widget.onComplete();
      return;
    }
    try {
      final found = await widget.onGoogleSignIn!();
      if (!mounted) return;
      if (found) {
        widget.onComplete();
      } else {
        setState(() => _step = _Step.accountNotFound);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _step = _Step.signIn;
        _authError = 'Giriş yapılamadı. Tekrar dene.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: Key('onboarding_${_step.name}'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: switch (_step) {
            _Step.welcome => _buildWelcome(context),
            _Step.language => _buildLanguage(context),
            _Step.createAccount => _buildCreateAccount(context),
            _Step.accountExists => _buildAccountExists(context),
            _Step.signIn => _buildSignIn(context),
            _Step.accountNotFound => _buildAccountNotFound(context),
            _Step.loadingProgress => _buildLoading(context),
            _Step.howItWorks => _buildHowItWorks(context),
            _Step.reminder => _buildReminder(context),
          },
        ),
      ),
    );
  }

  Widget _buildWelcome(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Text(
            'Dillia',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: AppColors.accentLight,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            'Kelimeleri sen seç, kalıcı öğren',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Günde 5 yeni kelime.\nİnternetsiz, telefonunda.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
          ),
          const Spacer(),
          FilledButton(
            key: const Key('onboarding_learn_button'),
            onPressed: () => setState(() => _step = _Step.language),
            child: const Text('Öğren'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: OutlinedButton(
              key: const Key('onboarding_existing_button'),
              onPressed: () => setState(() => _step = _Step.signIn),
              child: const Text('Zaten hesabım var'),
            ),
          ),
        ],
      );

  Widget _buildLanguage(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => setState(() => _step = _Step.welcome),
              icon: const Icon(Icons.chevron_left),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Hangi dili biliyorsun?',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Arayüz ve çeviriler bu dilde olacak. İngilizce öğreneceksin.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.accentLight, width: 2),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Türkçe',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                Icon(Icons.check, color: AppColors.accentLight),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Diğer diller yakında.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const Spacer(),
          FilledButton(
            key: const Key('onboarding_lang_continue'),
            onPressed: () => setState(() => _step = _Step.createAccount),
            child: const Text('Devam'),
          ),
        ],
      );

  Widget _buildCreateAccount(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => setState(() => _step = _Step.language),
              icon: const Icon(Icons.chevron_left),
            ),
          ),
          const Spacer(),
          const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
          const SizedBox(height: 20),
          Text(
            'Hesabını oluştur',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 10),
          const Text(
            'İlerlemen hesabına kaydedilir, telefonu değiştirsen de kaybolmaz. Hesap açmazsan ilerlemen sadece bu telefonda kalır.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const Spacer(),
          if (_authError != null) ...[
            Text(
              _authError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.wrong),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 54,
            child: OutlinedButton(
              key: const Key('onboarding_google_signup'),
              onPressed: _trySignUp,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.divider),
              ),
              child: const Text('Google ile devam et'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('onboarding_skip_account'),
            onPressed: () => setState(() => _step = _Step.howItWorks),
            child: const Text(
              'Şimdi değil',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      );

  Widget _buildAccountExists(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
          const SizedBox(height: 20),
          Text(
            'Bu hesapla kayıt var',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 10),
          const Text(
            "Bu hesapla daha önce Dillia'ya kayıt olmuşsun. Giriş yapıp ilerlemene devam edebilirsin.",
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const Spacer(),
          FilledButton(
            key: const Key('account_exists_signin'),
            onPressed: _trySignIn,
            child: const Text('Giriş yap'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: () => setState(() => _step = _Step.createAccount),
              child: const Text('Başka hesap seç'),
            ),
          ),
        ],
      );

  Widget _buildSignIn(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => setState(() => _step = _Step.welcome),
              icon: const Icon(Icons.chevron_left),
            ),
          ),
          const Spacer(),
          const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
          const SizedBox(height: 20),
          Text(
            'Tekrar hoş geldin',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hesabınla giriş yap, ilerlemen geri gelsin.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const Spacer(),
          if (_authError != null) ...[
            Text(
              _authError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.wrong),
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 54,
            child: OutlinedButton(
              key: const Key('onboarding_google_signin'),
              onPressed: _trySignIn,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.divider),
              ),
              child: const Text('Google ile giriş yap'),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() => _step = _Step.language),
            child: const Text(
              'Hesabın yok mu? Öğren ile başla',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      );

  Widget _buildAccountNotFound(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          const Icon(Icons.search, size: 56, color: AppColors.accentLight),
          const SizedBox(height: 20),
          Text(
            'Bu hesapla kayıt bulunamadı',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 10),
          const Text(
            "Bu hesapta Dillia ilerlemesi yok. Yeni başlamak için Öğren'i seç.",
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const Spacer(),
          FilledButton(
            onPressed: () => setState(() => _step = _Step.language),
            child: const Text('Öğren'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: OutlinedButton(
              onPressed: () => setState(() => _step = _Step.signIn),
              child: const Text('Başka hesap dene'),
            ),
          ),
        ],
      );

  Widget _buildLoading(BuildContext context) => const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.accent),
          SizedBox(height: 24),
          Text(
            'İlerlemen yükleniyor',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 8),
          Text(
            'Kelimelerin ve tekrar zamanların geri geliyor. Biraz sürebilir.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      );

  Widget _buildHowItWorks(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: widget.onComplete,
              child: const Text(
                'Geç',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
          const Spacer(),
          Text(
            'Nasıl çalışır?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 20),
          const _HowCard(
            title: '1. Kelimeni seç',
            subtitle: 'Bildiklerini atla, öğrenmek istediklerine Öğren de.',
          ),
          const SizedBox(height: 10),
          const _HowCard(
            title: '2. Kartla öğren',
            subtitle: 'Görsel, ses ve örnek cümleyle.',
          ),
          const SizedBox(height: 10),
          const _HowCard(
            title: '3. Tekrar et',
            subtitle: 'Zamanı gelen kelimeler sana sorulur.',
          ),
          const Spacer(),
          FilledButton(
            key: const Key('onboarding_how_next'),
            onPressed: () => setState(() => _step = _Step.reminder),
            child: const Text('İleri'),
          ),
        ],
      );

  Widget _buildReminder(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: widget.onComplete,
              child: const Text(
                'Geç',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.notifications_none,
            size: 52,
            color: AppColors.accentLight,
          ),
          const SizedBox(height: 18),
          Text(
            'Her gün hatırlatalım mı?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tekrarlar zamanında yapılınca kelimeler kalıcı olur.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              for (final hour in const ['09:00', '13:00', '20:00']) ...[
                if (hour != '09:00') const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: Center(child: Text(hour)),
                    selected: _reminderHour == hour,
                    selectedColor: AppColors.accent,
                    onSelected: (_) => setState(() => _reminderHour = hour),
                  ),
                ),
              ],
            ],
          ),
          const Spacer(),
          FilledButton(
            key: const Key('onboarding_finish_button'),
            onPressed: widget.onComplete,
            child: const Text('Hatırlat'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: widget.onComplete,
            child: const Text(
              'Şimdi değil',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      );
}

class _HowCard extends StatelessWidget {
  const _HowCard({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
