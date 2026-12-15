import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    test('assets/config/app_config.json spec sayilarini dogru yukler', () {
      final raw = File(AppConfig.assetPath).readAsStringSync();
      final config = AppConfig.fromJsonString(raw);

      expect(config.gunlukYeniKelimeHakki, 5);
      expect(config.reklamBonusKelime, 5);
      expect(config.gunlukReklamSiniri, 1);

      expect(config.zorKelimeYanlisEsigi, 4);
      expect(config.dinlenmeYanlisEsigi, 8);
      expect(config.dinlenmeGunSayisi, 7);
      expect(config.oturumZorKelimeSiniri, 3);

      expect(config.oturumMinKelime, 5);
      expect(config.premiumGrupMin, 5);
      expect(config.premiumGrupMax, 9);
      expect(config.eslestirmeMaxCift, 5);
      expect(config.setCalismaMinKelime, 5);

      expect(config.soruGecis, const Duration(milliseconds: 250));
      expect(config.cevapSonrasiBekleme, const Duration(milliseconds: 600));
      expect(config.eslestirmeYanlis, const Duration(milliseconds: 700));

      expect(config.kelimeMaxKarakter, 60);
      expect(config.cumleMaxKarakter, 200);
      expect(config.sunucuZamaniFarkEsigiGun, 1);
      expect(config.yedekleKartiIlkKelime, 20);
      expect(config.yedekleKartiTekrarGun, 7);
    });

    test('eksik veya hatali anahtarda FormatException firlatir', () {
      expect(
        () => AppConfig.fromJson(const {'gunlukYeniKelimeHakki': 5}),
        throwsFormatException,
      );
      expect(
        () => AppConfig.fromJson(const {'gunlukYeniKelimeHakki': 'bes'}),
        throwsFormatException,
      );
    });
  });
}
