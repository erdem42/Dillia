import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/entitlements/entitlements.dart';
import 'package:dillia/core/entitlements/entitlements_provider.dart';
import 'package:dillia/core/quota/daily_quota_calculator.dart';
import 'package:dillia/core/quota/local_day.dart';
import 'package:dillia/core/quota/quota_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  late AppConfig config;
  late DailyQuotaCalculator calc;

  setUp(() {
    config = _loadConfig();
    calc = DailyQuotaCalculator(config);
  });

  QuotaEvent learnEvent(String id, String day) => QuotaEvent(
        olayId: id,
        yerelGun: day,
        tur: ReviewEventType.ilkOgrenmeTamam,
      );

  QuotaEvent adEvent(String id, String day) => QuotaEvent(
        olayId: id,
        yerelGun: day,
        tur: ReviewEventType.reklamOdulu,
      );

  test('hak 5ten duser, reklamla +5 artar (gunde 1), ertesi gun 5e sifirlanir',
      () {
    const day1 = LocalDay(2026, 12, 16);
    const day2 = LocalDay(2026, 12, 17);

    final events = [
      learnEvent('e1', day1.iso),
      learnEvent('e2', day1.iso),
      learnEvent('e3', day1.iso),
    ];

    final s1 = calc.calculate(
      deviceLocalDay: day1,
      maxSeenDay: null,
      events: events,
      entitlements: Entitlements.free,
    );
    expect(s1.remaining, 2);
    expect(s1.canWatchAd, isTrue);

    // 2 reklam olayi olsa bile gunde en cok 1 reklam bonusu (+5) sayilir.
    final withAds = [
      ...events,
      adEvent('ad1', day1.iso),
      adEvent('ad2', day1.iso),
    ];
    final sAd = calc.calculate(
      deviceLocalDay: day1,
      maxSeenDay: day1,
      events: withAds,
      entitlements: Entitlements.free,
    );
    expect(sAd.totalAllowance, 10);
    expect(sAd.remaining, 7);
    expect(sAd.canWatchAd, isFalse);

    // Ertesi gun hak 5e sifirlanir (reklam bonusu ertesi gune tasinmaz).
    final sNextDay = calc.calculate(
      deviceLocalDay: day2,
      maxSeenDay: day1,
      events: withAds,
      entitlements: Entitlements.free,
    );
    expect(sNextDay.totalAllowance, 5);
    expect(sNextDay.remaining, 5);
  });

  test('saat geri alininca hak yenilenmez', () {
    const today = LocalDay(2026, 12, 16);
    const yesterday = LocalDay(2026, 12, 15);
    final events = [
      for (var i = 1; i <= 5; i++) learnEvent('e$i', today.iso),
    ];

    final status = calc.calculate(
      deviceLocalDay: yesterday,
      maxSeenDay: today,
      events: events,
      entitlements: Entitlements.free,
    );
    expect(status.effectiveDay, today);
    expect(status.remaining, 0);
  });

  test('saat ileri alinip hak kullanilip geri alininca ek hak olusmaz', () {
    const today = LocalDay(2026, 12, 16);
    const futureDay = LocalDay(2026, 12, 18);

    // 1. Saat ileri alindi, 18 Aralik hakki kullanildi.
    final futureEvents = [
      for (var i = 1; i <= 5; i++) learnEvent('f$i', futureDay.iso),
    ];
    final atFuture = calc.calculate(
      deviceLocalDay: futureDay,
      maxSeenDay: today,
      events: futureEvents,
      entitlements: Entitlements.free,
    );
    expect(atFuture.updatedMaxSeenDay, futureDay);
    expect(atFuture.remaining, 0);

    // 2. Saat gercek gune (16 Aralik) geri alindi -> en buyuk gun 18 Aralik kalir.
    final backToToday = calc.calculate(
      deviceLocalDay: today,
      maxSeenDay: atFuture.updatedMaxSeenDay,
      events: futureEvents,
      entitlements: Entitlements.free,
    );
    expect(backToToday.effectiveDay, futureDay);
    expect(backToToday.remaining, 0);
  });

  test('saat dilimi degisince yerel tarih ve en buyuk gun kurali bozulmaz', () {
    const istanbulDay = LocalDay(2026, 12, 16);
    const newYorkPrevDay = LocalDay(2026, 12, 15);
    final events = [learnEvent('e1', istanbulDay.iso)];

    // Batiya ucus: yerel tarih bir gun geri gorunse de en buyuk gun korunur.
    final status = calc.calculate(
      deviceLocalDay: newYorkPrevDay,
      maxSeenDay: istanbulDay,
      events: events,
      entitlements: Entitlements.free,
    );
    expect(status.effectiveDay, istanbulDay);
    expect(status.remaining, 4);
  });

  test('10 gun kapali kaldiktan sonra hak birikmez, 5 olur', () {
    const day1 = LocalDay(2026, 12, 1);
    const day11 = LocalDay(2026, 12, 11);

    final status = calc.calculate(
      deviceLocalDay: day11,
      maxSeenDay: day1,
      events: [for (var i = 1; i <= 5; i++) learnEvent('e$i', day1.iso)],
      entitlements: Entitlements.free,
    );
    expect(status.totalAllowance, 5);
    expect(status.remaining, 5);
  });

  test('sunucu zamaniyla fark 1 gunden buyukse sunucu gunu esas alinir', () {
    const spoofedFuture = LocalDay(2026, 12, 25);
    const realServerDay = LocalDay(2026, 12, 16);

    final status = calc.calculate(
      deviceLocalDay: spoofedFuture,
      maxSeenDay: spoofedFuture,
      serverLocalDay: realServerDay,
      events: [learnEvent('s1', realServerDay.iso)],
      entitlements: Entitlements.free,
    );
    expect(status.effectiveDay, realServerDay);
    expect(status.updatedMaxSeenDay, realServerDay);
    expect(status.remaining, 4);
  });

  test('iki ayri cihazin olaylari birlesince hak ortak hesaplanir', () {
    const today = LocalDay(2026, 12, 16);
    final mergedEvents = [
      // Cihaz A'dan 2 kelime
      learnEvent('devA-1', today.iso),
      learnEvent('devA-2', today.iso),
      // Cihaz B'den 2 kelime + 1 yinelenen olay (olay_id ile tekillesir)
      learnEvent('devB-1', today.iso),
      learnEvent('devB-2', today.iso),
      learnEvent('devA-1', today.iso),
    ];

    final status = calc.calculate(
      deviceLocalDay: today,
      maxSeenDay: today,
      events: mergedEvents,
      entitlements: Entitlements.free,
    );
    expect(status.usedToday, 4);
    expect(status.remaining, 1);
  });

  test('premium acilip kapaninca ucretsiz kural dogru isler', () async {
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(userDb.close);
    final container = ProviderContainer.test(
      overrides: [
        monetizationEnabledProvider.overrideWithValue(true),
        dbProvider.overrideWithValue(userDb),
      ],
    );
    final sub = container.listen(subscriptionActiveStreamProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      container.read(entitlementsProvider).hasUnlimitedDailyNewWords,
      isFalse,
    );

    await container
        .read(entitlementStatusSourceProvider)
        .setSubscriptionActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      container.read(entitlementsProvider).hasUnlimitedDailyNewWords,
      isTrue,
    );

    const today = LocalDay(2026, 12, 16);
    final events = [for (var i = 1; i <= 7; i++) learnEvent('p$i', today.iso)];

    final whilePremium = calc.calculate(
      deviceLocalDay: today,
      maxSeenDay: today,
      events: events,
      entitlements: container.read(entitlementsProvider),
    );
    expect(whilePremium.hasUnlimitedNewWords, isTrue);

    // Premium biterse o gunun hakki ucretsiz kurala gore hesaplanir (7 >= 5 -> 0).
    await container
        .read(entitlementStatusSourceProvider)
        .setSubscriptionActive(false);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final afterPremium = calc.calculate(
      deviceLocalDay: today,
      maxSeenDay: today,
      events: events,
      entitlements: container.read(entitlementsProvider),
    );
    expect(afterPremium.hasUnlimitedNewWords, isFalse);
    expect(afterPremium.remaining, 0);
  });

  test('uygulama yeniden baslayinca hak user.db olaylarindan dogru hesaplanir',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('dillia_quota_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final dbFile = File(p.join(tempDir.path, 'user_local.db'));

    final now = DateTime(2026, 12, 16, 14);
    final todayIso = LocalDay.fromDateTime(now).iso;

    // 1. Oturum: 2 kelime ogren + 1 reklam odulu yaz, db'yi kapat.
    final db1 = UserDatabase(NativeDatabase(dbFile));
    final reviewRepo1 = ReviewRepository(db1);
    final quotaRepo1 = QuotaRepository(db1, config);

    await quotaRepo1.loadTodayStatus(
      nowLocal: now,
      entitlements: Entitlements.free,
    );
    for (var i = 1; i <= 2; i++) {
      await reviewRepo1.recordAnswer(
        AnswerRecordInput(
          olayId: 'restart-learn-$i',
          cihazId: 'dev-1',
          cihazZamaniMs: now.toUtc().millisecondsSinceEpoch + i,
          yerelGun: todayIso,
          kelimeId: 'w000$i',
          kaynak: WordSource.sistem,
          tur: ReviewEventType.ilkOgrenmeTamam,
          sonuc: AnswerResult.dogru,
          fsrsNotu: FsrsGrade.good,
          fsrsSurumu: 'fsrs:2.0.1',
          ilkOgrenmeBitti: true,
          dogruSayaci: 0,
          yanlisSayisi: 0,
          zor: false,
        ),
      );
    }
    await db1.close();

    // 2. Oturum (yeniden baslama): ayni dosyayi ac, kalan hak 3 olmali.
    final db2 = UserDatabase(NativeDatabase(dbFile));
    addTearDown(db2.close);
    final quotaRepo2 = QuotaRepository(db2, config);

    final status = await quotaRepo2.loadTodayStatus(
      nowLocal: now,
      entitlements: Entitlements.free,
    );
    expect(status.usedToday, 2);
    expect(status.remaining, 3);

    // Saat geri alinsa bile kalici en_buyuk_yerel_gun sayesinde hak yenilenmez.
    final rolledBack = await quotaRepo2.loadTodayStatus(
      nowLocal: DateTime(2026, 12, 15, 14),
      entitlements: Entitlements.free,
    );
    expect(rolledBack.effectiveDay, const LocalDay(2026, 12, 16));
    expect(rolledBack.remaining, 3);
  });
}
