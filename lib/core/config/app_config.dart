import 'dart:convert';

import 'package:flutter/services.dart';

/// Spec'teki sabit sayılar ve sürüm özellik bayrakları.
/// Değerler `assets/config/app_config.json` dosyasından okunur; kodda sayı yazılmaz.
class AppConfig {
  const AppConfig({
    this.monetizationEnabled = false,
    required this.gunlukYeniKelimeHakki,
    required this.reklamBonusKelime,
    required this.gunlukReklamSiniri,
    this.kelimeSecimMin = 2,
    this.kelimeSecimMax = 10,
    this.kelimeSecimOnerilen = 5,
    required this.zorKelimeYanlisEsigi,
    required this.dinlenmeYanlisEsigi,
    required this.dinlenmeGunSayisi,
    required this.oturumZorKelimeSiniri,
    required this.oturumMinKelime,
    required this.premiumGrupMin,
    required this.premiumGrupMax,
    required this.eslestirmeMaxCift,
    required this.setCalismaMinKelime,
    required this.soruGecis,
    required this.cevapSonrasiBekleme,
    this.yanlisCevapBekleme = const Duration(seconds: 2),
    required this.eslestirmeYanlis,
    required this.kelimeMaxKarakter,
    required this.cumleMaxKarakter,
    required this.sunucuZamaniFarkEsigiGun,
    required this.yedekleKartiIlkKelime,
    required this.yedekleKartiTekrarGun,
  });

  static const String assetPath = 'assets/config/app_config.json';

  /// İlk sürümde (`false`) tüm özellikler sınırsız ve reklamsız olarak serbesttir;
  /// ekranlarda Premium/reklam gösterilmez. Sonraki sürümlerde `true` yapılarak
  /// arka planda hazır duran RevenueCat / AdMob / kota sistemi devreye alınır.
  final bool monetizationEnabled;

  /// Bölüm 3, 11, 17: günlük yeni kelime hakkı.
  final int gunlukYeniKelimeHakki;

  /// Bölüm 11: reklam izleyince eklenen hak.
  final int reklamBonusKelime;

  /// Bölüm 21: günde en çok ödüllü reklam.
  final int gunlukReklamSiniri;

  /// Kelime seçme oturum sınırları (en az 2, en çok 10, önerilen 5).
  final int kelimeSecimMin;
  final int kelimeSecimMax;
  final int kelimeSecimOnerilen;

  /// Bölüm 6: zor kelime eşiği (toplam yanlış).
  final int zorKelimeYanlisEsigi;

  /// Bölüm 6: dinlenme eşiği (toplam yanlış).
  final int dinlenmeYanlisEsigi;

  /// Bölüm 6: dinlenme süresi (gün).
  final int dinlenmeGunSayisi;

  /// Bölüm 6: oturum başına en fazla zor kelime.
  final int oturumZorKelimeSiniri;

  /// Bölüm 3: oturumdaki en az kelime.
  final int oturumMinKelime;

  /// Bölüm 3: premium grup alt ve üst sınırı.
  final int premiumGrupMin;
  final int premiumGrupMax;

  /// Bölüm 5, 13: eşleştirmede en çok çift.
  final int eslestirmeMaxCift;

  /// Bölüm 13: setin çalışılabilmesi için en az kelime.
  final int setCalismaMinKelime;

  /// Bölüm 3, 7: animasyon ve bekleme süreleri.
  final Duration soruGecis;
  final Duration cevapSonrasiBekleme;
  final Duration yanlisCevapBekleme;
  final Duration eslestirmeYanlis;

  /// Bölüm 20-21: kullanıcı metni uzunluk sınırları.
  final int kelimeMaxKarakter;
  final int cumleMaxKarakter;

  /// Bölüm 17, 21: sunucu zamanı fark eşiği (gün).
  final int sunucuZamaniFarkEsigiGun;

  /// Bölüm 21: "İlerlemeni yedekle" kartı.
  final int yedekleKartiIlkKelime;
  final int yedekleKartiTekrarGun;

  AppConfig copyWith({bool? monetizationEnabled}) => AppConfig(
        monetizationEnabled: monetizationEnabled ?? this.monetizationEnabled,
        gunlukYeniKelimeHakki: gunlukYeniKelimeHakki,
        reklamBonusKelime: reklamBonusKelime,
        gunlukReklamSiniri: gunlukReklamSiniri,
        kelimeSecimMin: kelimeSecimMin,
        kelimeSecimMax: kelimeSecimMax,
        kelimeSecimOnerilen: kelimeSecimOnerilen,
        zorKelimeYanlisEsigi: zorKelimeYanlisEsigi,
        dinlenmeYanlisEsigi: dinlenmeYanlisEsigi,
        dinlenmeGunSayisi: dinlenmeGunSayisi,
        oturumZorKelimeSiniri: oturumZorKelimeSiniri,
        oturumMinKelime: oturumMinKelime,
        premiumGrupMin: premiumGrupMin,
        premiumGrupMax: premiumGrupMax,
        eslestirmeMaxCift: eslestirmeMaxCift,
        setCalismaMinKelime: setCalismaMinKelime,
        soruGecis: soruGecis,
        cevapSonrasiBekleme: cevapSonrasiBekleme,
        yanlisCevapBekleme: yanlisCevapBekleme,
        eslestirmeYanlis: eslestirmeYanlis,
        kelimeMaxKarakter: kelimeMaxKarakter,
        cumleMaxKarakter: cumleMaxKarakter,
        sunucuZamaniFarkEsigiGun: sunucuZamaniFarkEsigiGun,
        yedekleKartiIlkKelime: yedekleKartiIlkKelime,
        yedekleKartiTekrarGun: yedekleKartiTekrarGun,
      );

  factory AppConfig.fromJson(Map<String, dynamic> json) {
    int oku(String anahtar) {
      final deger = json[anahtar];
      if (deger is! int) {
        throw FormatException('Ayar eksik veya hatalı: $anahtar');
      }
      return deger;
    }

    return AppConfig(
      monetizationEnabled: (json['monetizationAktif'] as bool?) ?? false,
      gunlukYeniKelimeHakki: oku('gunlukYeniKelimeHakki'),
      reklamBonusKelime: oku('reklamBonusKelime'),
      gunlukReklamSiniri: oku('gunlukReklamSiniri'),
      kelimeSecimMin: (json['kelimeSecimMin'] as int?) ?? 2,
      kelimeSecimMax: (json['kelimeSecimMax'] as int?) ?? 10,
      kelimeSecimOnerilen: (json['kelimeSecimOnerilen'] as int?) ?? 5,
      zorKelimeYanlisEsigi: oku('zorKelimeYanlisEsigi'),
      dinlenmeYanlisEsigi: oku('dinlenmeYanlisEsigi'),
      dinlenmeGunSayisi: oku('dinlenmeGunSayisi'),
      oturumZorKelimeSiniri: oku('oturumZorKelimeSiniri'),
      oturumMinKelime: oku('oturumMinKelime'),
      premiumGrupMin: oku('premiumGrupMin'),
      premiumGrupMax: oku('premiumGrupMax'),
      eslestirmeMaxCift: oku('eslestirmeMaxCift'),
      setCalismaMinKelime: oku('setCalismaMinKelime'),
      soruGecis: Duration(milliseconds: oku('soruGecisMs')),
      cevapSonrasiBekleme: Duration(milliseconds: oku('cevapSonrasiBeklemeMs')),
      yanlisCevapBekleme: Duration(
        milliseconds: (json['yanlisCevapBeklemeMs'] as int?) ?? 2000,
      ),
      eslestirmeYanlis: Duration(milliseconds: oku('eslestirmeYanlisMs')),
      kelimeMaxKarakter: oku('kelimeMaxKarakter'),
      cumleMaxKarakter: oku('cumleMaxKarakter'),
      sunucuZamaniFarkEsigiGun: oku('sunucuZamaniFarkEsigiGun'),
      yedekleKartiIlkKelime: oku('yedekleKartiIlkKelime'),
      yedekleKartiTekrarGun: oku('yedekleKartiTekrarGun'),
    );
  }

  factory AppConfig.fromJsonString(String source) =>
      AppConfig.fromJson(jsonDecode(source) as Map<String, dynamic>);

  /// Uygulama açılırken bir kez çağrılır.
  static Future<AppConfig> load(AssetBundle bundle) async =>
      AppConfig.fromJsonString(await bundle.loadString(assetPath));
}
