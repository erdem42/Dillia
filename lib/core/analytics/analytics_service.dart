import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kişisel veri (UID, e-posta, kelime/liste metni) içermeyen anonim kullanım
/// analitiği arayüzü. Çevrimdışı durumda ve test ortamında hiçbir zaman hata
/// fırlatmaz veya arayüzü bekletmez.
abstract interface class AnalyticsService {
  NavigatorObserver? get navigatorObserver;

  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  });

  Future<void> logSignUp({String method = 'google'});

  Future<void> logLogin({String method = 'google'});

  Future<void> logSignOut();

  Future<void> logAccountDeleted();

  Future<void> logProgressReset();

  Future<void> logOnboardingCompleted({
    String? level,
    required int dailyGoal,
  });

  Future<void> logFirstLearningCompleted({
    required String source,
    required int wordCount,
  });

  Future<void> logReviewCompleted({
    required String source,
    required int wordCount,
  });

  Future<void> logCustomWordAdded({
    required bool hasImage,
    required bool hasAudio,
  });

  Future<void> logCustomListCreated();
}

/// Test ortamları ve Firebase'in desteklenmediği masaüstü hedefleri için sessiz
/// (no-op) analitik uygulaması.
class NoopAnalyticsService implements AnalyticsService {
  const NoopAnalyticsService();

  @override
  NavigatorObserver? get navigatorObserver => null;

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {}

  @override
  Future<void> logSignUp({String method = 'google'}) async {}

  @override
  Future<void> logLogin({String method = 'google'}) async {}

  @override
  Future<void> logSignOut() async {}

  @override
  Future<void> logAccountDeleted() async {}

  @override
  Future<void> logProgressReset() async {}

  @override
  Future<void> logOnboardingCompleted({
    String? level,
    required int dailyGoal,
  }) async {}

  @override
  Future<void> logFirstLearningCompleted({
    required String source,
    required int wordCount,
  }) async {}

  @override
  Future<void> logReviewCompleted({
    required String source,
    required int wordCount,
  }) async {}

  @override
  Future<void> logCustomWordAdded({
    required bool hasImage,
    required bool hasAudio,
  }) async {}

  @override
  Future<void> logCustomListCreated() async {}
}

/// Gerçek Firebase Analytics uygulaması.
/// Firebase Analytics SDK çevrimdışı olayları yerel olarak kuyruklar ve ağ
/// bağlantısı geldiğinde kendiliğinden toplu olarak gönderir.
class FirebaseAnalyticsService implements AnalyticsService {
  FirebaseAnalyticsService({FirebaseAnalytics? analytics})
      : _analytics = analytics ?? FirebaseAnalytics.instance;

  final FirebaseAnalytics _analytics;
  FirebaseAnalyticsObserver? _observer;

  @override
  NavigatorObserver get navigatorObserver =>
      _observer ??= FirebaseAnalyticsObserver(
        analytics: _analytics,
        onError: (_) {},
      );

  Future<void> _safeRun(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      // Çevrimdışı veya platform kanal hataları kullanıcı akışını kesmez.
    }
  }

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) =>
      _safeRun(
        () => _analytics.logScreenView(
          screenName: screenName,
          screenClass: screenClass,
        ),
      );

  @override
  Future<void> logSignUp({String method = 'google'}) =>
      _safeRun(() => _analytics.logSignUp(signUpMethod: method));

  @override
  Future<void> logLogin({String method = 'google'}) =>
      _safeRun(() => _analytics.logLogin(loginMethod: method));

  @override
  Future<void> logSignOut() =>
      _safeRun(() => _analytics.logEvent(name: 'sign_out'));

  @override
  Future<void> logAccountDeleted() =>
      _safeRun(() => _analytics.logEvent(name: 'account_deleted'));

  @override
  Future<void> logProgressReset() =>
      _safeRun(() => _analytics.logEvent(name: 'progress_reset'));

  @override
  Future<void> logOnboardingCompleted({
    String? level,
    required int dailyGoal,
  }) =>
      _safeRun(
        () => _analytics.logEvent(
          name: 'onboarding_completed',
          parameters: <String, Object>{
            'preferred_level': (level == null || level.isEmpty) ? 'all' : level,
            'daily_goal': dailyGoal,
          },
        ),
      );

  @override
  Future<void> logFirstLearningCompleted({
    required String source,
    required int wordCount,
  }) =>
      _safeRun(
        () => _analytics.logEvent(
          name: 'first_learning_completed',
          parameters: <String, Object>{
            'source': source,
            'word_count': wordCount,
          },
        ),
      );

  @override
  Future<void> logReviewCompleted({
    required String source,
    required int wordCount,
  }) =>
      _safeRun(
        () => _analytics.logEvent(
          name: 'review_completed',
          parameters: <String, Object>{
            'source': source,
            'word_count': wordCount,
          },
        ),
      );

  @override
  Future<void> logCustomWordAdded({
    required bool hasImage,
    required bool hasAudio,
  }) =>
      _safeRun(
        () => _analytics.logEvent(
          name: 'custom_word_added',
          parameters: <String, Object>{
            'has_image': hasImage ? 1 : 0,
            'has_audio': hasAudio ? 1 : 0,
          },
        ),
      );

  @override
  Future<void> logCustomListCreated() =>
      _safeRun(() => _analytics.logEvent(name: 'custom_list_created'));
}

final analyticsServiceProvider = Provider<AnalyticsService>(
  (ref) => const NoopAnalyticsService(),
);
