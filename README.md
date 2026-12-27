# Dillia

Türk öğrenciler için çevrimdışı öncelikli (offline-first) İngilizce kelime öğrenme uygulaması.

## Mimari Özeti

- **Çevrimdışı Öncelikli Veri Modeli (Drift / SQLite):**
  - `content.db`: Salt okunur sistem kelime veritabanı (gömülü başlangıç paketi + Cloudflare R2 sürümlü güncellemeler).
  - `user_local.db` / `user_{uid}.db`: Hesap başına izole kullanıcı veritabanı. Öğrenme ilerlemesi yalnızca eklenebilir (append-only) `tekrar_olaylari` tablosundan ve FSRS motorundan hesaplanır.
- **Bulut Eşitleme ve Güvenlik (Firebase Auth + Firestore):**
  - Hesap oluşturma isteğe bağlıdır (yalnızca Google ile giriş).
  - `SyncCoordinator` oturum açıldığında, veri değiştiğinde, uygulama öne geldiğinde ve ağ hatalarında artan bekleme (`30 sn → 2 dk → 10 dk → 1 sa`) ile otomatik eşitler.
  - `firestore.rules` olayların güncellenmesini kesinlikle yasaklar (`allow update: if false`), silmeye yalnızca hesap silme veya açık ilerleme sıfırlama sırasında izin verir.
- **Gelir Altyapısı (RevenueCat + Google AdMob / UMP):**
  - `prod` ortamında ve yayın (`--release`) derlemelerinde sahte (mock) abonelik anahtarları tamamen devre dışıdır; abonelik durumu yalnızca RevenueCat üzerinden doğrulanır ve çevrimdışı kullanım için önbelleklenir.
- **Sürümlü İçerik ve Medya Paketleri (`ContentUpdater` + `ZipExtractor`):**
  - `manifest.json`, `content_v{N}.db` ve `pkg_XXX.zip` paketleri SHA-256 ve CRC-32 doğrulamasıyla indirilir, `ZipExtractor` ile yol-geçişi/zip-bomb korumalı olarak açılır ve atomik olarak aktif sürüme geçirilir.

## Geliştirme Komutları

```bash
# Bağımlılıklar ve yerelleştirme üretimi
flutter pub get
flutter gen-l10n

# Gömülü content.db üretimi (content_src/words.csv -> assets/content/content.db)
dart run tool/build_content_db.dart

# Statik analiz ve testler
flutter analyze
flutter test
```

## Ortam Değişkenleri ve Yayın Derlemesi (`--dart-define`)

Gizli anahtarlar (`.env`, `key.properties`, `*.jks`, R2 yazma anahtarları) depoya eklenmez. Yayın derlemesi için:

1. `android/key.properties.example` dosyasını `android/key.properties` olarak kopyalayıp keystore bilgilerinizi girin.
2. Firebase için `android/app/google-services.json` ve `ios/Runner/GoogleService-Info.plist` dosyalarını ekleyin (veya `--dart-define` ile `DILLIA_FIREBASE_*` parametrelerini geçin).
3. Yayın paketini derleyin:

```bash
flutter build appbundle --release --flavor prod \
  --obfuscate --split-debug-info=build/symbols \
  --dart-define=DILLIA_ENV=prod \
  --dart-define=DILLIA_R2_BASE_URL=https://dillia.yuksekstudio.workers.dev \
  --dart-define=DILLIA_RC_ANDROID_API_KEY=goog_xxx \
  --dart-define=DILLIA_RC_IOS_API_KEY=appl_xxx \
  --dart-define=DILLIA_ADMOB_REWARDED_ANDROID_ID=ca-app-pub-xxx/yyy \
  --dart-define=DILLIA_ADMOB_REWARDED_IOS_ID=ca-app-pub-xxx/zzz
```

## Yerel İçerik Yönetim Paneli (`admin/`)

Yalnızca `127.0.0.1:8765` üzerinde çalışan ve `Host` / `Origin` (CSRF & DNS-rebinding) korumalı yerel içerik hazırlama ve R2 yayınlama aracıdır:

```bash
python -m unittest discover -s admin/tests -p "test_*.py"
```
