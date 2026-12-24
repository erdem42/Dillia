# Dillia — R2 Sürümlü İçerik ve Paket Formatı

Bu belge, Dillia admin panelinin Cloudflare R2'ye yüklediği ve Flutter uygulamasının (`ContentDatabase` / `ContentManifest` / `ContentUpdater`) okuduğu sürümlü içerik formatını tanımlar.

---

## 1. Kaynak Tablo (`content_src/words.csv`) ve Drift Karşılığı

Tek gerçek kaynak `content_src/words.csv` dosyasıdır (UTF-8 kodlamalı).

### Sütunlar (15 Sütun)

| Sıra | Sütun | Zorunlu mu? | `content.db` (Drift) içine girer mi? | Açıklama ve Kurallar |
| --- | --- | --- | --- | --- |
| 1 | `id` | Evet | Evet (`PRIMARY KEY`) | Kalıcı kelime kimliği (`w0001`, `w0002`...). **Yayınlanmış bir `id` asla değişmez, silinmez ve başka kelimeye verilmez.** |
| 2 | `en` | Evet | Evet (`TEXT NOT NULL`) | İngilizce kelime (`coffee`). Aynı `en + pos` tekrar sayılır (engellenir); aynı `en`, farklı `pos` uyarı verir ama engellenmez. |
| 3 | `tr` | Evet | Evet (`TEXT NOT NULL`) | Türkçe karşılığı (`kahve`). |
| 4 | `pos` | Evet | Evet (`TEXT NOT NULL`) | Sözcük türü (`isim`, `fiil`, `sıfat`, `sayı`, `zarf` vb.). |
| 5 | `gorsel_tip` | Hayır | Evet (`TEXT NULL`) | Boş (soyut kelime) veya `emoji`, `renk`, `yazi`, `dosya`. |
| 6 | `gorsel` | Hayır | Evet (`TEXT NULL`) | `emoji` ise `☕`, `renk` ise `#EF4444`, `yazi` ise `7`, `dosya` ise `content_src/gorsel/` içindeki dosya adı (`coffee.webp`). |
| 7 | `kategori` | Evet | Evet (`TEXT NOT NULL`) | Çeldirici şıkların seçildiği kategori (`içecek`, `ev`, `fiil` vb.). |
| 8 | `seviye` | Evet | Evet (`TEXT NOT NULL`) | CEFR seviyesi (`A1`, `A2`, `B1`, `B2`, `C1`, `C2`). |
| 9 | `ornek_en` | Hayır | Evet (`TEXT NULL`) | İngilizce örnek cümle. Doluysa içinde `ornek_form` (yoksa `en`) kelimesi geçmelidir. |
| 10 | `ornek_tr` | Örnek varsa evet | Evet (`TEXT NULL`) | Örnek cümlenin Türkçe çevirisi. |
| 11 | `ornek_form` | Hayır | Evet (`TEXT NULL`) | Örnek cümlede kelime çekimli geçiyorsa o biçim (`go` → `went`). Doluysa uygulamada *Cümlede boşluk* egzersizi çıkmaz. |
| 12 | `alt_siralar` | Hayır | Evet (`TEXT NULL`) | *Cümle kur* egzersizi için kabul edilen alternatif dizilimler (birden fazlaysa `\|` ile ayrılır). |
| 13 | `ses_kelime` | Yayında evet | Evet (`TEXT NOT NULL`) | `content_src/ses/` içindeki kelime ses dosyası (`coffee.mp3`). Dosya yoksa kelime listede görünür ama **yayınlanmaz**. |
| 14 | `ses_ornek` | Örnek varsa yayında evet | Evet (`TEXT NULL`) | `content_src/ses/` içindeki örnek cümle ses dosyası (`coffee_ex.mp3`). `ornek_en` doluysa yayına girmesi için bu ses de zorunludur. |
| 15 | `aktif` | Evet (`1` / `0`) | **Hayır** (filtre olarak kullanılır) | `1` = aktif, `0` = pasif. Silme yoktur; pasife alınan (`0`) veya sesi eksik olan kelimeler `words.csv`'de durur ancak üretilen `content.db` ve R2 paketlerine dahil edilmez. |

> **Not (`okunus` sütunu hakkında):** Uygulamanın Drift tablosunda (`lib/core/database/content_database.dart`) `okunus` sütunu **yoktur** (telaffuz yalnızca sesle verilir). Dışarıdan `okunus` sütunu içeren eski bir CSV yüklenirse admin paneli bu sütunu otomatik olarak yok sayar.

---

## 2. R2'de Yayınlanan Dosyalar

Cloudflare R2 bucket'ında dosyalar düz ve sürümlü adlarla tutulur:

### A. SQLite İçerik Veritabanı: `content_v{sürüm}.db`
Örnek: `content_v1.db`, `content_v2.db`

Drift `ContentDatabase` (`schemaVersion = 1`) ile birebir uyumlu SQLite dosyasıdır:

```sql
PRAGMA user_version = 1;

CREATE TABLE words (
  id TEXT NOT NULL PRIMARY KEY,
  en TEXT NOT NULL,
  tr TEXT NOT NULL,
  pos TEXT NOT NULL,
  gorsel_tip TEXT,
  gorsel TEXT,
  kategori TEXT NOT NULL,
  seviye TEXT NOT NULL,
  ornek_en TEXT,
  ornek_tr TEXT,
  ornek_form TEXT,
  alt_siralar TEXT,
  ses_kelime TEXT NOT NULL,
  ses_ornek TEXT
);

CREATE INDEX idx_words_kategori ON words (kategori);
CREATE INDEX idx_words_seviye ON words (seviye);
```

- Yalnızca **`aktif = 1`** olan ve **zorunlu ses dosyaları (`ses_kelime` ve örnek cümle varsa `ses_ornek`) diskte mevcut olan** hatasız kelimeler bu tabloya yazılır.

### B. Parmak İzli (Hash'li) Medya Paketleri: `pkg_{sıra}_{hash12}.zip`
Örnek: `pkg_001_8f3a2c91b04e.zip`, `pkg_002_41d9e07aa12c.zip`

- Yayına giren kelimeler `id` sırasına göre (`w0001` → `w0100`, `w0101` → `w0200`...) **100 kelimelik** gruplara bölünür.
- Her grup standart bir `.zip` arşividir ve iç yapısı şöyledir:
  ```text
  ses/coffee.mp3
  ses/coffee_ex.mp3
  gorsel/coffee.webp   (yalnızca gorsel_tip == 'dosya' ve görsel dosyası mevcutsa)
  ```
- ZIP dosyasının içeriğinden SHA-256 özeti hesaplanır ve ilk 12 karakteri dosya adına eklenir (`pkg_001_{hash12}.zip`).
- **Neden sürüm numarası yerine parmak izi (hash) kullanılıyor?**
  1. **Değişmeyen paket tekrar yüklenmez:** Yeni bir sürüm yayınlarken ilk 100 kelimenin sesi/görseli hiç değişmediyse `pkg_001_8f3a2c91b04e.zip` adı ve SHA-256 değeri aynı kalır. Panel R2'de bu dosyanın zaten var olduğunu görür (`HEAD` kontrolü) ve tekrar yüklemez.
  2. **Güvenli geri dönüş (Rollback):** Eski sürümlerin `.zip` paketleri R2'de ezilmediği için önceki bir sürüme anında geri dönülebilir.

### C. Sürüm Bildirim Dosyası: `manifest.json` (ve arşiv kopyası `manifests/manifest_v{sürüm}.json`)

Flutter uygulamasındaki `lib/core/content_update/content_manifest.dart` sınıfıyla %100 aynı JSON şemasıdır:

```json
{
  "version": 2,
  "publishedAt": "2026-12-24T16:30:00Z",
  "wordCount": 120,
  "contentDb": {
    "name": "content_v2.db",
    "size": 40960,
    "sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
  },
  "packages": [
    {
      "id": "pkg_001",
      "fromWordId": "w0001",
      "toWordId": "w0100",
      "name": "pkg_001_8f3a2c91b04e.zip",
      "size": 1458290,
      "sha256": "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08"
    },
    {
      "id": "pkg_002",
      "fromWordId": "w0101",
      "toWordId": "w0120",
      "name": "pkg_002_41d9e07aa12c.zip",
      "size": 312400,
      "sha256": "2c26b46b68ffc68ff99b453c1d30413413422d706483bfa0f98a5e886266e7ae"
    }
  ]
}
```

*(Not: Dart'taki `ContentManifest.fromJson` yalnızca `version`, `contentDb` ve `packages` alanlarını zorunlu tutar, ek bilgi alanlarını (`publishedAt`, `wordCount`) sorunsuz kabul eder.)*

---

## 3. Atomik Yükleme Sırası ve Geri Dönüş (Rollback)

Yükleme sırasında internet kesilirse veya bilgisayar kapanırsa canlıdaki uygulamanın **asla bozulmaması** için admin paneli şu sırayı zorunlu uygular:

1. **Adım 1 — Medya paketleri:** Yalnızca R2'de henüz bulunmayan `pkg_XXX_{hash12}.zip` dosyaları yüklenir.
2. **Adım 2 — Veritabanı:** `content_v{sürüm}.db` dosyası yüklenir.
3. **Adım 3 — Arşiv manifesti:** Geri dönüş (rollback) tarihçesi için `manifests/manifest_v{sürüm}.json` kopyası yüklenir.
4. **Adım 4 — Canlıya geçiş (Atomik adım):** En son kök `manifest.json` dosyası güncellenir. Uygulama güncellemeyi sadece `manifest.json` üzerinden kontrol ettiği için, ilk 3 adımda bir hata olursa canlıdaki kullanıcılar eski sürümü kullanmaya kesintisiz devam eder.

### Önceki Sürüme Dönme (Rollback)
- Önceki bir sürüme (ör. Sürüm 3'ten Sürüm 2'ye) dönmek istendiğinde:
  1. Sürüm 2'nin `content_v2.db` ve `pkg_...zip` dosyalarının R2'de yerinde olduğu doğrulanır.
  2. Sürüm 2'nin içeriği, uygulamanın sürüm karşılaştırma kuralına (`manifest.version > currentVersion`) takılmaması için **yeni bir sürüm numarasıyla** (ör. Sürüm 4 olarak, Sürüm 2'nin aynı veritabanı ve medya paketlerine işaret eden yeni `manifest.json` ile) yayınlanır. Böylece hem henüz güncellememiş hem de Sürüm 3'ü indirmiş telefonlar güvenli şekilde Sürüm 2 içeriğine döner ve kullanıcı ilerlemesi (`user.db`) hiç bozulmaz.
