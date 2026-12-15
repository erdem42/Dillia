# Dillia — Master Spec

Sürüm 0.5 · 10 Aralık 2026 · Durum: ilk sürüm gramersiz, deneme içeriği 100 kelime, gerçek içerik hedefi 10.000 kelime. ⚠ işaretli maddeler onay bekleyen kararlardır.

## 0. 0.3'ten değişenler

- **İlk sürümde gramer yok.** Gramer durakları (bölüm 8) v1.1'e taşındı, taslak olarak duruyor.
- **Kendi kelimeleri v1'de** (bölüm 13). Kelime elle yazılarak eklenir: İngilizce ve Türkçesi. **Sözlük ilk sürümde yok.** Metin, PDF ve fotoğraftan ekleme v1.1.
- **100 kelime sadece deneme içeriği** (bölüm 10). Gerçek içerik uygulama bittikten sonra toplu yüklenecek.
- **Ekranlar çizildi** (bölüm 14): koyu tema, alt çubukta 3 sekme (Ana sayfa, Kelime ekle, Listeler). Oyunlar sekme değil, ana sayfada Oyna kartı.
- **Kelime seçme ekranı değişti** (bölüm 3): kayan liste, her kelime kendi dikdörtgeninde Biliyorum / Öğren. Öğren flash kart açar.
- 0.3'teki diğer değişiklikler (basamak kuralı, hak, FSRS eşlemesi, ornek\_form, yazma normalizasyonu, hesap ve reklam) geçerli. Mimari ve backend kuralları bölüm 16'da: ChatGPT'yle hazırlanan belgeden, düzeltilerek alındı.

## 1. Ürün

Türk öğrenciler için İngilizce öğrenme uygulaması. Flutter, offline-first. İlk sürüm bir kelime uygulaması: seç, öğren, tekrar et. Ayırt edici özellik, Türk öğrencinin hata sıklığına göre sıralanmış gramer durakları, v1.1'de gelir. Blarma gramer yapmıyor.

Gramer ilk sürümde yok. Mağaza metninde gramer vaadi yazma, v1.1'de eklenince yaz.

## 2. Teknik yığın

- Flutter, Riverpod, Drift/SQLite
- Firebase: Auth (sadece Google girişi, Apple girişi v1'de yok), Firestore (ilerleme yedeği), Crashlytics (hata izleme, bölüm 19)
- Cloudflare R2 (sürümlü ses ve görsel)
- RevenueCat (ücretsiz/premium). Giriş yapılana kadar RevenueCat'in anonim kimliği, girişten sonra Firebase uid (bölüm 22)
- dart-fsrs (tekrar zamanı)
- Ödüllü reklam: google\_mobile\_ads (AdMob)
- Telaffuz: speech\_to\_text paketi, telefonun kendi konuşma tanıması
- Emoji: Noto Color Emoji fontu pakete konur, Android ve iOS aynı görünür
- flutter\_tts: kendi kelimelerinin telefon sesi

## 3. Kilit ürün kararları

### Kelime seçme

- Kelimeyi kullanıcı seçer. Ekranda kelimeler kayan bir liste olarak durur, her kelime kendi dikdörtgeninde.
- Her dikdörtgende solda Biliyorum, sağda Öğren. Düğme sadece basınca renklenir (Öğren turkuaz, Biliyorum yeşil).
- Biliyorum kelimeyi atlar, kart açılmaz.
- Öğren'e basınca flash kart açılır: görsel ve İngilizce kelime. Karta dokununca alt alan çevrilir. Dinle ve Tamam düğmeleri var, Tamam listeye döner.
- Arama yok. Geri (son seçimi geri alır) ve Bitti var.
- Öğren'e basılan kelime günün kuyruğuna girer. Ekrandaki sayaç “kalan hak − kuyruktaki kelime” gösterir. Hak bitince Öğren pasif olur.

### Kart

- Üstte görsel, altta İngilizce kelime. Okunuş yazısı yok, telaffuz sesle verilir (Dinle düğmesi).
- Karta dokununca alt alan çevrilir: Türkçe anlam ve örnek cümle.
- Dokununca görselde renk veya vurgu çıkmaz.

### Egzersiz geri bildirimi

- “Doğru” ve “Yanlış” yazısı yok. Doğruysa yeşil, yanlışsa kırmızı. Sonra otomatik sıradaki.
- Yanlışta doğru cevap yeşil olarak gösterilir.

### Yol

- İlk sürümde sadece kelime adımı. Gramer adımı v1.1'de eklenir.

### Ücretsiz ve premium

- Ücretsiz: günde 5 yeni kelime + reklamla 5 kelime daha.
- Premium: sınırsız.
- **Hak ilk öğrenme bitince harcanır**, Öğren'e basınca değil. Kuyrukta bekleyen kelime hak yemez.
- Günlük yeni kelime sınırı sadece yeni kelimeyi sayar, tekrarı saymaz.
- Sayaç sistem ve kendi kelimeleri için ortaktır (bölüm 13).

### Gruplar (sistem kelimeleri)

- İlk öğrenme günün grubuyla yapılır. Grup, o gün öğrenmeye hakkın olan yeni kelimelerdir.
- ⚠ Premium: grup 5 ile 9 kelime arasıdır. Artan 1-4 kelime son gruba katılır (12 = 5 + 7, 14 = 5 + 9, 15 = 5 + 5 + 5). Kullanıcı “Sonra devam” ile bırakabilir, kaldığı yerden sürer.
- Ücretsiz: grup günlük hakka göre belirlenir (5, reklamla 10). Grup 5'ten küçükse eşleştirme ve çeldiriciler daha önce öğrenilmiş kelimelerle tamamlanır. Bu kelimeler sadece şık veya çift olur, puan vermez.

### Oturum

- Her oturumda en az 5 kelime olur, eksiği sistem tamamlar.

* **Egzersiz geçişi:** Soru değişirken eski kart sola kayıp solar, yenisi sağdan gelir (250 ms). Cevap verilince doğru şık yeşil, yanlış kırmızı olur, 600 ms sonra sonraki soruya geçilir. Sıradaki sorunun ses ve görseli önceden yüklenir. Cevabın veritabanına yazılması ekranı bekletmez, ama olay yine de kaybolmaz (bölüm 16).

## 4. Kelime basamakları

**Tek kaynak: dogru\_sayaci.** Basamak sayaçtan hesaplanır, ayrıca saklanmaz.

| Basamak | Sayaç | Anlamı |
| --- | --- | --- |
| Yeni | 0 | Henüz doğru tekrarı yok |
| Pekişiyor | 1-2 | 1-2 doğru tekrar |
| Oturmuş | 3 ve üstü | 3 veya daha fazla doğru tekrar |

- Basamak egzersizi seçer. FSRS zamanı seçer. İkisi birbirini bozmaz.
- **Doğru cevap:** sayaç +1. FSRS'e Good.
- **Yanlış cevap veya Bilmiyorum:** FSRS'e Again. Sayaç şöyle düşer:
  - Oturmuş (3+) → sayaç 1 (Pekişiyor)
  - Pekişiyor (1-2) → sayaç 0 (Yeni)
  - Yeni (0) → 0 kalır
- Yeni basamaktaki kelime yanlış cevaplanırsa oturumun sonunda bir kez daha sorulur. ⚠ Bu ikinci soru FSRS'e girmez ve sayacı artırmaz.
- “Yeni” sözü iki yerde geçer: ilk öğrenme turları (sayaç 0, tekrar sayılmaz) ve Tekrar 1 (sayaç 0 ama ilk öğrenme bitmiş). İkisini karıştırma.
- Eşleştirme, Söyle, cümle telaffuz ve cümle kur puan vermez (sayacı ve FSRS'i etkilemez).

## 5. Egzersiz havuzları

### Yeni (ilk öğrenme): sabit tur sırası

İlk öğrenmede seçim rastgele değildir. Turlar tüm grup için aynı anda ilerler: önce grubun hepsi Tur 1'de, sonra hepsi Tur 2'de.

| Sıra | Egzersiz | Puan |
| --- | --- | --- |
| Tur 1 | Seçmeli: görsel + Türkçe → İngilizce + ses, 2 şık | Hayır (ilk öğrenme) |
| Tur 2 | Seçmeli: İngilizce + ses + görsel → Türkçe, 3 şık | Hayır |
| Tur 3 | Eşleştirme: grubun kelimeleri (en çok 5 çift) | Hayır |
| Tur 4 | Söyle (isteğe bağlı) | Hayır |
| Son | Örnek cümlelerin tekrarı: sesle ve Türkçesiyle | Hayır |

- Yanlış cevaplanan kelime turun sonunda bir kez daha sorulur.
- ⚠ İlk öğrenme tamamlanınca kelime FSRS'e bir kez Good olarak girer, sayaç 0 kalır. İlk tekrar zamanını FSRS verir.

### Tekrar basamakları: her kelime için tek egzersiz

Seçim rastgele, ama bir önceki seferki egzersiz tekrar çıkmaz.

**Tekrar 1 (sayaç 0, ilk öğrenme bitmiş)**

- İngilizce → Türkçe seçmeli
- Ses + Türkçe → karışık harfleri sırala
- Cümlede boşluk: ses + Türkçe anlam açık, İngilizce kelimeyi seç (4 şık)

**Tekrar 2 (Pekişiyor, sayaç 1)**

- Ses + Türkçe → İngilizce seçmeli
- Cümle telaffuz: puansız, FSRS'e girmez, kelimenin egzersizinin yerine geçmez

**Tekrar 3 (Pekişiyor, sayaç 2)**

- Görsel + Türkçe → İngilizce klavye ile yazma
- ⚠ Cümle kur puansız ek egzersizdir (aşağıya bak), puanlı havuzda yazma kalır

**Tekrar 4 ve sonrası (Oturmuş)**

- Türkçe → İngilizce klavye ile yazma: sadece Türkçe görünür, görsel ve harf kutusu ipucu yok
- Cümle kur: puansız ek

**Cümle kur (puansız ek)**

- Çeldirici yok, sırayı bilmek yeter, kelimeyi ölçmez. Çeldirici gelene kadar puan vermez.
- Sadece örnek cümlesi olan kelimede, oturumda kelime başına en çok bir kez, Tekrar 3 ve sonrasında çıkar.

**Ara egzersiz: Eşleştirme**

- Her oturumda bir kez, oturumdaki 5 kelimeyle. Yazılı veya sesli olabilir.
- Elemeyle çözülebildiği için puan vermez.

## 6. Özel durumlar

### Soyut kelime (görseli olmayan)

- Görsel gerektiren her egzersiz bu kelime için havuzdan çıkarılır. Yeni'nin görselli turları görselsiz çalışır.
- Yazmada sadece Türkçe kelime görünür.
- Tekrar 3'te görselli klavye yerine sadece Türkçe görünen klavye ile yazma gelir.

### Ses kapalı veya kulaklık yok

- Sesli egzersizlerin yerine yazılı karşılıkları gelir (Türkçe → İngilizce seçmeli, Türkçe anlamlı harf sırala).

### Zor kelime

- Toplam 4 yanlışta kelime “zor” işaretlenir. Ağır ipucuyla gelir (görsel + ses + Türkçe), ipucu azalmaz.
- Oturum başına en fazla 3 zor kelime girer.
- Toplam 8 yanlışta kelime 7 gün dinlenir. Sonra “Yeni” gibi baştan öğretilir, yanlış sayacı sıfırlanır. Dinlenmeye girerken dogru\_sayaci 0 olur, zor işareti temizlenir ve FSRS durumu sıfırlanır (yeni kart gibi). Baştan öğretilince ilk\_ogrenme\_tamam olayı yeniden Good olarak girer. Sıfırlama olay günlüğünden de aynı sonucu vermelidir: yeniden hesaplama (bölüm 17) 8. yanlışı gördüğünde aynı sıfırlamayı uygular, olaylar silinmez.
- Kelimelerim ekranında sakin bir “Zor” etiketi görünür. Kullanıcıya hiçbir yerde “bilmiyorsun” yazılmaz.
- Sayılar (4, 8, 7 gün, 3) kodda sabit değil, ayar olur.

## 7. Ekran davranışları

### Seçmeli

- Tek ekran, ayarla değişir: soru tipi (görsel, ses, İngilizce, Türkçe) ve şık tipi.
- Yeni'nin Tur 1'i 2 şık, Tur 2'si 3 şık, diğerleri 4 şık. Çeldiriciler aynı kategoriden rastgele seçilir.

### Cümlede boşluk

- Cümlede en kelimesi boşluğa çevrilir. Altında Türkçe anlam, yanında ses düğmesi. Ses ve Türkçe birer açma-kapama.
- 4 şık, aynı kategoriden çeldirici.
- ornek\_form dolu kelimede bu egzersiz çıkmaz (bölüm 9).

### Yazma

- Küçük görsel + Türkçe kelime üstte, harf sayısı kadar kutu, bir yazı alanı, Dinle düğmesi.
- Düğmeler: Bilmiyorum ve Kontrol et. Boş gönderilirse “Bir kelime yaz” uyarısı. Bilmiyorum = yanlış.
- Yanlışta doğru yazım yeşil olarak çıkar. v1'de tam eşleşme aranır.
- **Normalizasyon (şart):** yazı alanında otomatik düzeltme, öneri ve otomatik büyük harf kapalı. Karşılaştırmadan önce baştaki ve sondaki boşluk kırpılır, küçük harfe çevrilir, ’ işareti ' yapılır, Türkçe klavyeden gelen İ ve ı harfleri i'ye çevrilir. Aksi hâlde doğru yazan kullanıcı yanlış sayılır.

### Cümle kur

- Türkçe cümle üstte. Kelimeler dokunarak sıraya dizilir, yerleri silik kalır. Dizilmiş kelimeye dokununca geri döner.
- Çeldirici kelime yok (v1). Puansız.
- Bir cümlenin birden fazla doğru sıralaması olabilir: alt\_siralar sütunundaki sıralar da kabul edilir.

### Harf sırala

- Karışık harfler dokunarak sıralanır. Tekrar 1'de ses ve Türkçe anlam birlikte görünür (sadece sesle çok zor).

### Eşleştirme

- Solda İngilizce (hoparlör simgeli, dokununca ses çalar), sağda Türkçe, ikisi ayrı karışık.
- Doğruysa çift yeşil olup silikleşir, yanlışsa 0,7 saniye kırmızı yanıp eski hâline döner.
- Üstte kalan çift sayacı. Hepsi eşleşince otomatik sıradaki.

### Söyle

- speech\_to\_text, dil en\_US, kısa kelime ve cümle.
- Puan vermez, FSRS'e girmez. “Anlaşıldı mı?” der. Atla var.
- Konuşma tanıma hazır değilse (internet yok veya İngilizce paketi yok) egzersiz o oturumda hiç gösterilmez.
- Cümle telaffuz (Tekrar 2): aynı mantık, örnek cümleyle. Android duraksamada hızlı dinlemeyi bıraktığı için cümle kısa tutulur.

## 8. Gramer durakları (v1.1, ilk sürümde yok)

Durak = Türk öğrencinin sık yaptığı tek bir hata kalıbı. Spec'in ayırt edici özelliği bu bölümdür, ama ilk sürümde yok. v1.1'de gelir, bu bölüm o zamana kadar taslak olarak saklanır.

### Akış

Yolda kelime adımından sonra gramer adımı gelir. Durak girişi (“neden karıştırıyorsun”):

1. **Neden:** Türkçe 2-3 cümle. Türkçede ne olduğu, İngilizcede neden farklı olduğu.
2. **Yanlış ↔ doğru:** yan yana, yanlış kırmızı, doğru yeşil.
3. **6 soru:** yeni ekran yok, mevcut ekranlarla: seçmeli (doğru cümleyi seç) ve cümlede boşluk.
4. **Özet:** sonuç ve kuralın tek cümlesi.

### Skor ve tekrar

- Gramer soruları FSRS'e girmez (v1).
- 6 sorudan 5 veya fazlası doğruysa durak “tamam”. Altındaysa ertesi gün bir kez önerilir.

### Sıralama

- sira sütunu hata sıklığını temsil eder. v1.0'da elle yazılır (tahmin).
- Yayından sonra Firebase Analytics ile anonim sayım: durak\_id, soru\_id, doğru/yanlış. Veri geldikçe sira güncellenir ve content.db yeni sürümle çıkar.

### Tablolar

**gramer\_duraklari**

| Sütun | Örnek |
| --- | --- |
| id | g001 |
| baslik | a / an / the |
| neden\_tr | Türkçede artikel yok... |
| yanlis\_en, yanlis\_tr | I have dog. |
| dogru\_en, dogru\_tr | I have a dog. |
| seviye | A1 |
| sira | 1 |

**gramer\_sorulari**

| Sütun | Örnek |
| --- | --- |
| id | q0001 |
| durak\_id | g001 |
| tip | secmeli veya bosluk |
| soru\_en | She is \_\_\_ teacher. |
| soru\_tr | O bir öğretmen. |
| dogru | a |
| yanlislar | an\|the |
| aciklama\_tr | Ünsüzle başlayan sözcükte a. |

### Aday duraklar (sıra tahmindir)

1. a / an / the
2. am / is / are (Türkçedeki “-dir” gibi değil, cümlede zorunlu)
3. Present Simple 3. tekil -s
4. do / does ve olumsuz cümle
5. have / has
6. in / on / at
7. much / many / a lot of
8. Sayıdan sonra çoğul (two books)

İçerik sayısı v1.1 için ⚠ 8-10 durak, durak başına 6 soru. Sorular elle yazılır, toplu içe aktarma betiği kelime tablosuyla aynı mantıkla kontrol eder.

## 9. İçerik tablosu: words.csv

Tek tablo. Kelime, örnek cümle ve egzersizlerin ihtiyacı olan her şey aynı satırda.

| Sütun | Örnek |
| --- | --- |
| id | w0001 |
| en | coffee |
| tr | kahve |
| pos | isim, fiil, sıfat |
| gorsel\_tip | emoji, renk veya yazi |
| gorsel | ☕, #F4A6C0 veya 7 |
| kategori | içecek (çeldirici şıklar buradan) |
| seviye | A1 |
| ornek\_en | I drink coffee every morning. |
| ornek\_tr | Her sabah kahve içerim. |
| ornek\_form | örnek cümlede geçen biçim, sadece farklıysa (go → went) |
| alt\_siralar | Every morning I drink coffee. (birden fazlaysa \| ile) |
| ses\_kelime | coffee.mp3 |
| ses\_ornek | coffee\_ex.mp3 |

- Her kelimeye tek örnek cümle.
- Renkler hex kodlu düz kutu olarak, sayılar rakamın kendisi büyük yazıyla gösterilir. Sayı sınırı v1'de 1-20 ve onluklar (30-100).
- Soyut kelimede gorsel boş bırakılır.
- Klasörler: ses/ ve gorsel/.
- **Kontrol kuralı:** ornek\_form doluysa onu, boşsa en alanını ornek\_en içinde ara (büyük/küçük harf fark etmez). Yoksa program hata verir.
- ornek\_form dolu kelimede cümlede boşluk egzersizi çıkmaz (çeldirici biçimleri uyuşmaz). Cümle kur ve örnek cümle tekrarı çıkar.
- Anlamı olan her kelime bu tabloya girer. Alfabe ayrı tablo, v1 dışı.

## 10. İçerik yükleme ve hacim

- Uygulama bittikten sonra toplu eklenebilir. Sen sadece kelime, görsel ve ses yüklersin, program geri kalanı yapar.
- Düz bir program tabloları ve klasörleri kontrol eder, content.db üretir.
- Yönetim paneli sonraya (sadece tasarım çizildi).
- **Deneme içeriği: 100 kelime.** Sadece uygulamayı test etmek için. Gerçek içerik uygulama bittikten sonra toplu yüklenir. Gerçek içerik hedefi 10.000 kelime (bölüm 23).
- ⚠ **Ses üretimi karar bekliyor.** Okunuş yazısı olmadığı için telaffuz sadece sesle verilir, bu yüzden ses sistem kelimelerinde zorunludur. Hangi motor, ticari kullanım ve uygulamada dağıtım lisansı yazılı olarak doğrulanmadan toplu ses üretilmez.

## 11. Hesap, yedek, reklam, saat

### Hesap ve yedek

- Hesap isteğe bağlıdır: kullanıcı Google ile giriş yapana kadar hesapsızdır, her şey telefonda durur (bölüm 22). Firebase anonim hesap yok.
- **Yedek = olay günlüğü.** Her cevap önce telefona, değiştirilmeyen bir tekrar olayı olarak yazılır (bölüm 16). Olaylar kuyrukla Firestore'a gider. Telefon değişince olaylar indirilir, sayaç ve FSRS durumu olaylardan yeniden hesaplanır. Kendi kelimeleri (İngilizce, Türkçe, örnek cümle ve listeler) ve ayarlar da yedeklenir.
- Olaylar için çakışma kuralı gerekmez, çünkü olaylar silinmez ve değişmez. Kendi kelimeleri, listeler ve ayarlar için bölüm 22 geçerlidir. İki cihaz serbesttir (bölüm 22).

### Ödüllü reklam

- google\_mobile\_ads, ödüllü reklam. Reklam izlenince +5 hak.
- Günde en çok 1 ödüllü reklam (karar verildi, bölüm 21).
- Reklam yüklenemezse (internet yok) düğme gizlenir, hata gösterilmez.

### Günlük sınır ve saat

- Gün = telefonun yerel takvim günü.
- Offline-first olduğu için saat geri alınarak hak yenilenmesin: uygulama gördüğü en büyük tarihi saklar, saat bundan geriye giderse yeni gün sayılmaz. İnternet gelince Firebase sunucu zamanıyla doğrulanır.

## 12. v1 dışı

- Gramer durakları (v1.1, bölüm 8)
- Diyalog tamamlama (ayrı içerik ister)
- Türkçe → İngilizce ses seçmeli (şıklar ses düğmesi)
- Alfabe ve harf okunuşu
- Benzer kelime tablosu (dict\_similar)
- Yazım hatası toleransı (“cofee” yakın sayılsın mı)
- Cümle kurda çeldirici kelime
- Türkçe cümleyi baştan İngilizce yazdırma (bir cümlenin birden fazla doğru çevirisi olur)
- Gramer sorularında FSRS
- Yönetim paneli

## 13. Kendi kelimeleri (v1)

Bu bölüm ilk sürümde var. Kelime elle yazılarak eklenir (İngilizce ve Türkçesi), sözlük yok. Metin, PDF ve fotoğraftan ekleme v1.1.

### Ayrı döngü

- Ana sayfadaki Tekrar kartında iki bölüm: Sistem ve Kendi kelimelerim. **Tekrar sırası ve oturum ayrıdır, karışmaz.**
- **Günlük yeni kelime hakkı ortaktır:** günde toplam 5 yeni kelime (+ reklamla 5), sistem ve kendi kelimeleri birlikte. Sistem kelimesine harcanan hak kendi grubunu küçültür.
- Aynı basamaklar (Yeni, Pekişiyor, Oturmuş) ve aynı FSRS. Zor kelime kuralı bu kelimelerde işlemez.
- Eklenen kelime “Yeni” basamağında başlar.

### Ekleme yolları

- **v1: elle yaz.** Kullanıcı İngilizce kelimeyi ve Türkçesini yazar. Sözlük ilk sürümde yok (v1.1 adayı).
- **Sonraki adım: metin yapıştırma ve dijital PDF,** premium (önerilen). Ayrıntı aşağıda.
- **Sonra: fotoğraf ve taranmış PDF (OCR),** premium (önerilen).
- ⚠ **Gizli zor iş (v1.1):** metindeki biçimleri köke çevirmek (running → run, went → go) ve Türkçesini bulmak. v1.1'den önce karar: hangi sözlük, offline mi, lisansı ne.

### PDF ve metinden ekleme (v1.1)

Kullanıcı bir PDF'ten parça ya da yapıştırdığı metinden kelime çıkarır. Akış:

1. Kullanıcı PDF seçer veya metin yapıştırır.
2. PDF'te sayfa aralığı seçer (örn. 12-15). ⚠ Bir seferde en çok 10 sayfa.
3. Telefon metni çıkarır, internet gerekmez.
4. Kelimeler köke çevrilir ve elenir.
5. Metinde en sık geçen 30-50 kelime listelenir. ⚠ Sayı önerilendir.
6. Mevcut kelime seçme ekranı (Biliyorum / Öğren) açılır.
7. Öğren denen kelimelerden dolu bir set oluşur.

**Metni okuma**

- Dijital PDF (metni seçilebilen): Flutter PDF paketi ile, offline. Paketin lisansını kontrol et; bazı paketlerin ücretsiz lisansı gelir sınırıyla gelir.
- Taranmış PDF ve fotoğraf: OCR gerekir. `google_mlkit_text_recognition` telefonda offline çalışır, Latin harflerde iyidir. Sayfa önce görsele çevrilir. İlk sürümde yok.

**Kelime listesi**

- **Köke çevirme:** biçim → kök tablosu uygulamada durur (birkaç MB). Tabloda olmayan kelime olduğu gibi kalır.
- **Türkçe karşılık:** offline İngilizce → Türkçe sözlük. Ticari kullanım lisansı şart. Sözlükte yoksa kullanıcı yazar.
- **Eleme:** çok yaygın kelimeler (the, is, a), özel isimler, sayılar, OCR'ın bozduğu kelimeler (rn → m görünür) ve sistemde zaten olan kelimeler.
- **Sıralama:** metinde en sık geçenden başlar.

**Karar kapısı:** lisansı net, offline bir İngilizce → Türkçe sözlük bulunamazsa bu özellik ertelenir. "Sözlükten ara" yolu da aynı sözlüğe bağlıdır.

### Biçim → kök tablosu (v1.1)

Uygulamada iki sütunlu bir arama tablosu durur. Telefonda kural çalışmaz: kelime tabloda varsa kökü alınır, yoksa olduğu gibi kalır. Metindeki go, went ve going aynı köke toplanır, sayaç 3 olur.

| biçim | kök |
| --- | --- |
| went | go |
| going | go |
| running | run |
| children | child |
| studies | study |

**Üretim (bilgisayarda, bir kere)**

1. Kök listesi hazırlanır: words.csv ve sözlükteki kelimeler.
2. Betik her kök için biçimleri üretir. Düzenli biçimler (-s, -es, -ed, -ing, -ies) kuralla, düzensizler (went, children) hazır bir istisna listesinden gelir.
3. Çıkan çiftler content.db içindeki tabloya yazılır.

Tablo sadece kök listesinin biçimlerini tutar, bu yüzden küçük kalır. Tüm İngilizce konursa 2-4 MB'a çıkar.

**Kaynak**

- ⚠ Düzensiz biçim kaynağı karar bekliyor. Adaylar: WordNet'in istisna listeleri, LemmInflect veya spaCy'nin lemma verisi.
- Ticari kullanıma izin şart. "Paylaşımda aynı lisans" şartı olan listeler (ODbL gibi) uygulamayı bağlayabilir, kullanmadan önce lisansı oku.

**Çözemediği durumlar**

- **Belirsiz biçimler:** saw (see mi testere mi), left, found. Kelime türü bilinmeden en sık kök seçilir, bazen yanlış olur. Seçme ekranında kökün yanında metindeki cümle gösterilir, kullanıcı yanlışı atlar.
- **Tabloda olmayan kelime:** olduğu gibi kalır. Sözlükte yoksa kullanıcı Türkçesini yazar.

### Eksik alanlar

- **Ses isteğe bağlı.** Varsayılan yok. Kartta “Ses ekle”: Kendi sesim (kısa kayıt, dinle, beğenmezsen tekrar kaydet) veya Telefon sesi (flutter\_tts ile dosyaya çevrilip kaydedilir). İkisi de sadece telefonda saklanır. Kartta ses türü yazar: “Kendi kaydın” veya “Telefon sesi”. Telefon sesinin kalitesi cihaza göre değişir. Cümle telaffuz kapalı kalır.
- **Görsel isteğe bağlı.** Galeriden veya kameradan. Sadece telefonda saklanır, R2'ye yüklenmez. Eklenmezse soyut kelime kuralı işler.
- **Örnek cümle genelde yok:** cümlede boşluk ve cümle kur çıkmaz. Kullanıcı kendi cümlesini yazarsa açılır.
- **Kategori yok:** çeldiriciler diğer kelimelerden rastgele seçilir.
- ⚠ Telefonda saklanan ses ve görsel yedeğe girmez. Telefon değişince kaybolur, kullanıcıya bir kez söylenir.
- Kartta bir satır: “Görsel ve ses eklersen daha çok egzersiz açılır.” Baskı yok, sadece bilgi.

### Setler

- Kullanıcı set açar, ad verir, istediği sayıda kelime ekler. 1 kelimeyle de kaydedilir.
- Çalış düğmesi sette en az 5 kelime olunca açılır. 5'in altında set kartında “3/5, çalışmak için 2 kelime daha ekle” yazar. Sistem kelimeleriyle otomatik tamamlanmaz.
- Fotoğraf ve PDF'ten ekleme doğrudan dolu bir set oluşturur.
- Kelime silinip set 5'in altına düşerse yeni kelime öğrenme kapanır, tekrarlar sürer.
- Set kartında öğrenilen sayısı görünür (5/12).
- Set kaydetmek ve kelime eklemek serbest, öğrenmek günlük sınıra bağlı. Sınıra takılan kelimeler ertesi günün grubuna girer.

### Günün grubu (kendi kelimeleri)

- Premium: grup 5-9 kelime, artan 1-4 son gruba katılır. Ücretsiz: grup günlük hakka göre (9 kelimelik sette 1. gün 5, 2. gün 4; reklamla 9 aynı gün).
- Grup 5'ten küçükse eşleştirme ve çeldiriciler sette daha önce öğrenilmiş kelimelerle tamamlanır. Puan vermez.
- Eşleştirme en fazla 5 çiftle çalışır.
- Tekrarlar gruba ve sete bağlı değildir. O gün zamanı gelen kelime 5'ten azsa eşleştirme atlanır, çeldiriciler tüm kendi kelimelerinden seçilir.
- Söyle: sadece ses eklenmiş kelimede, setin sonunda, isteğe bağlı, puansız.

### Egzersiz seçimi: zorunlu ve ipucu alanları

Her egzersiz neye ihtiyacı olduğunu bildirir, program kelimeye uyanları seçer. Kural sistem kelimeleri (soyut kelimede görsel yok) ve kendi kelimeleri için aynıdır.

| Egzersiz | Zorunlu | İpucu |
| --- | --- | --- |
| Seçmeli İngilizce ↔ Türkçe | yok | görsel, ses |
| Sesli seçmeli | ses | yok |
| Görselli seçmeli | görsel | ses |
| Harf sırala | yok | ses |
| Yazma | yok | görsel |
| Eşleştirme | yok | sesli hâli sadece 5 kelimenin hepsinde ses varsa |
| Cümlede boşluk, cümle kur | örnek cümle | ses |

- Havuz boşalırsa yazılı karşılığı kullanılır (ses kapalı kullanıcı için de).
- Havuzda tek egzersiz kalırsa “aynı egzersiz üst üste çıkmaz” kuralı askıya alınır.

### Kendi kelimelerinin havuzları

- **Yeni:** Türkçe → İngilizce seçmeli, İngilizce → Türkçe seçmeli, eşleştirme, Türkçe → karışık harfleri sırala.
- **İlk tekrar (sayaç 0):** Türkçe → İngilizce seçmeli, eşleştirme (puansız), Türkçe → İngilizce klavye.
- **Pekişiyor ve Oturmuş:** İngilizce → Türkçe seçmeli, Türkçe → İngilizce klavye.
- Ses, görsel veya örnek cümle eklenmişse yukarıdaki zorunlu/ipucu kuralı işler.

## 14. Çizilmiş ekranlar (mockup)

Koyu temada, tek tuvalde 47 ekran çizildi. Ana akış: Ana sayfa, Oyna, Kelime ekle, Listeler, Kelime seçme (liste), Flash kart (ön ve arka), Seçmeli (soru, yanlış cevap, 3 şık), Eşleştirme, Yazma, Harf sırala, Cümle kur, Cümlede boşluk, Söyle (dinleme, sonuç), Oturum özeti, Profil ve ayarlar, Günlük hak bitti, Premium. Listeler: Yeni liste, Liste içi, Kelime detayı. Başlangıç ve hesap: Karşılama, dil seçimi, hesap oluştur, Nasıl çalışır, Hatırlatma, Giriş (zaten hesabım var), Hesap zaten kayıtlı, Giriş kayıt bulunamadı, İlerlemen yükleniyor, Profil (hesapsız), Çıkış onayı, Çıkış eşitlenmemiş veri, Hesabı sil onayı, Ana sayfa yedekle kartı. Boş ve hata durumları: Ana sayfa boş, Listeler boş, İlk açılış internet yok, Hak bitti internet yok, Kelime seçme hak bitti, Hesap bağlama çevrimdışı, Oyna konuşma yok, Söyle mikrofon izni yok, Hata ekranı. Alt çubuk 3 sekme: Ana sayfa, Kelime ekle, Listeler. Tekrar ve Oyna ana sayfadaki kartlardır. Profil ve ayarlar ana sayfanın sağ üstünde.

Çizilmemiş: büyük ekran kalmadı. Bölüm 19'daki kısa mesajlar (Kaydedilemedi, Yeterli yer yok vb.) tuvalde ayrı çizilmedi.

## 15. Açık konular

- v1 kapsamı kesin: sistem ve kendi kelimeleri, gramer yok. Deneme içeriği 100 kelime (karar verildi).
- ⚠ İlk öğrenme sonrası FSRS kaydı: tamamlanınca bir kez Good (onay)
- ⚠ Oturum sonu “Yeni” tekrarının FSRS'e girmemesi (onay)
- ⚠ Gerçek içeriğin dağılımı (seviye, kategori). Miktar hedefi 10.000 kelime (bölüm 23)
- ⚠ Ses motoru ve lisansı
- Gramer içeriği (v1.1): kim ve hangi kaynakla yazıyor
- Çizim stili: v1'de emoji (somut kelime), soyut kelimede görsel yok, örnek cümle öne. İllüstrasyon kararı içerik hazırlanırken.
- Ses motoru önizlemede çalışmadı, gerçek uygulamada MP3.
- Yazım hatası toleransı: v1'de tam eşleşme (karar verildi).
- ⚠ v1.1 öncesi: İngilizce → Türkçe sözlük ve lisans kararı

## 16. Mimari ilkeleri ve backend kuralları

ChatGPT'yle hazırlanan Master Spec 1.2'den, Dillia'nın v1 kapsamına uyacak şekilde düzeltilerek alındı. Alınmayanlar ve nedenleri en altta.

### Katmanlar

- Özellik bazlı klasör yapısı. Akış: ekran → Riverpod → repository → Drift → SQLite.
- Ekran veritabanına doğrudan erişmez. İş kuralları ekrana yazılmaz.
- Öğrenme mantığı (basamak, egzersiz seçici, FSRS çağrısı, oturum) saf Dart olarak, ekrandan ve veritabanından bağımsız yazılır ve test edilir.
- Ayrı domain ve usecase katmanı v1'de yok. Tek kişilik proje için fazla.

### Offline-first

- SQLite tek gerçek kaynaktır. İnternet yokken öğrenme, tekrar ve kayıt çalışır.
- Firestore sadece yedek ve cihaz değişimi içindir. Firestore'un kendi offline önbelleği bu işin yerine geçmez.
- Akış: işlem önce SQLite'a yazılır, eşitleme kuyruğuna girer, hesap bağlıysa ve bağlantı varsa buluta gider (hesapsızken olaylar yerelde birikir, bölüm 22), başarılıysa kuyruktan silinir, hata olursa yeniden denenir. Uygulama kapanınca kuyruk kaybolmaz.

### Tekrar olayları

- tekrar\_olaylari tablosunun alanları bölüm 17'dedir (olay\_id uuid).
- Sadece eklenir. Güncellenmez, silinmez.
- Aynı olay iki kez gönderilse olay\_id sayesinde bir kez sayılır.
- Cihaz saati güvenilmez. Gün ve hak kuralı bölüm 11'deki gibi işler.
- Hesap silinince bulut ve yerel veri silinir. Hesap değişince yerel veri başka hesaba karışmaz (her hesabın yerel verisi ayrı user dosyasında durur, bölüm 17).
- **Bu hazırlık baştan yapılır.** Eşitlemenin kendisi geç (P15), ama tablo, olay\_id ve cihaz\_id veri modeliyle birlikte kurulur. Sonradan eklemek veri göçü ister.

### Güvenlik

- Firestore kuralları: kullanıcı sadece kendi users/{uid} altını okur ve yazar (olaylar sadece oluşturulur, güncelleme ve silme yasak, bölüm 20). Uygulamadan sistem içeriğine yazma yok.
- Premium durumu sadece RevenueCat'ten gelir. Test anahtarı sadece debug sürümde bulunur, yayın sürümüne derlenmez. Ayarlardan açılan bir premium anahtarı yoktur.
- Gizli anahtarlar (R2 yükleme anahtarı ve benzerleri) uygulamaya girmez. R2'ye yükleme sadece senin bilgisayarından yapılır.
- İçerik herkese aynı olduğu için R2'den okuma herkese açık, sürümlü dosyalarla yapılır. Süreli bağlantı v1'de gereksiz.

### İçerik veri modeli

- v1'de tek tablo: words.csv. Aynı kelimenin farklı anlamı ayrı satır ve ayrı id olur (book isim, book fiil).
- **Karar: Dillia sadece İngilizce öğretir.** Önce Türkçe bilenlere, sonra başka dilleri bilenlere. Değişen tek şey destek dilidir (çeviri ve açıklama dili). Öğrenilen dil hep İngilizce.
- **v1 hazırlığı:** arayüz metinleri koda gömülmez, dil dosyasından okunur (Flutter l10n, şimdilik sadece Türkçe). Türkçe alanlar adıyla ayrı durur (tr, ornek\_tr), İngilizce alanlara karışmaz.
- **İkinci destek dili eklenirken:** her destek dili için ayrı içerik paketi (örn. content\_tr.db), kullanıcı destek dilini seçer. İngilizce kısım (kelime, ses, görsel) ortak kalır, çeviri alanları dile göre değişir. Çok katmanlı tablo modeline o zaman geçilir, şimdi değil.
- **Okunuş yazısı yok** (karar). Telaffuz sadece sesle verilir. Böylece her destek dili için okunuş hazırlama işi çıkmaz.
- Kendi kelimeleri (bölüm 13) kullanıcının kendi dilinde yazılır, ayrı bir iş gerektirmez.

### Lisans

- Lisansı doğrulanmayan içerik yayına girmez. Her kaynak için: lisans türü, ticari kullanım, yeniden dağıtım, atıf.
- Tatoeba cümleleri çoğunlukla CC BY, atıf gerekir. WordNet için Princeton lisans metni uygulamada gösterilir.
- Oxford listeleri ve 4000 Essential Words telifli yayınlardır, kopyalanmaz. Kontrol et.

### Test

- Birim: basamak kuralları, FSRS çağrısı, egzersiz seçici, hak sayacı, premium kontrolü.
- Veri ve eşitleme: uygulama kapanıp açılınca veri durur. İnternet kesilince öğrenme sürer. Bağlantı gelince bekleyen olaylar gider. Aynı olay iki kez çift kayıt yapmaz. Yanlış cihaz saati sistemi bozmaz. Hesap değişince veri karışmaz. Drift sürüm geçişi veriyi kaybettirmez.

### Alınmayanlar

- **SM-2 ve algoritma seçimi:** v1'de yok. İki algoritma, geçiş kuralları ve iki kat test demek, kullanıcıya faydası yok. FSRS yeter, ileride eklenebilsin diye hesaplama ayrı bir sınıfta durur.
- **Rating Mapper** (süre ve ipucuna göre Again, Hard, Good, Easy): v1'de yok. Kural basit: doğru = Good, yanlış ve Bilmiyorum = Again. İpucu ve süre sinyalleri gerçek kullanıcı verisi gelince.
- **Ayrı mastery modeli:** gerek yok. Basamak (bölüm 4) mastery'dir.
- **Günlük tekrar limiti:** yok, zamanı gelen tekrar sorulur.
- **2.500-3.000 içerik, ifade, phrasal verb, collocation:** v1 dışı (bölüm 10).
- **800-1.000 ücretsiz içerik sınırı:** bizde günlük hak var (bölüm 3).
- **Kullanıcı içeriğinin ortak havuza eklenmesi:** yok. Kendi kelimeleri (bölüm 13) özeldir, paylaşılmaz.
- Root Tree, can, lig, çift yönlü dil: zaten yok.

## 17. Veritabanları, tekrar olayları ve zaman

ChatGPT'nin teknik denetim ve güvenlik belgelerinden, Dillia'ya uyanlar alındı. Bölüm 17-23, önceki bölümlerle çelişirse geçerlidir. 22 ve 23, 17-21'in aynı konudaki maddelerinin yerini alır.

### İki ayrı veritabanı

- **content.db** (salt okunur): sistem kelimeleri. İndirilen paketle değişir.
- **user.db** (yazılabilir), **her hesap için ayrı dosya** (user\_{uid}.db; ⚠ hesapsızken geçici user\_local.db, girişte bölüm 22'deki birleştirmeyle hesabın dosyasına aktarılır): kendi kelimeleri, listeler, kelime ilerlemesi, tekrar olayları, eşitleme kuyruğu, ayarlar. İçerik güncellemesi user.db'ye hiç dokunmaz. Hesap başına ayrı dosya, hesaplar arası veri sızıntısını ve çıkışta silmeyi basitleştirir.
- user.db sistem kelimesine **kelime\_id** ile bağlanır (w0001 gibi). kelime\_id kalıcıdır: silinmez, değiştirilmez, başka kelimeye verilmez. İçerikten kalkan kelime user.db'de ilerlemesiyle durur, artık sorulmaz.
- Kendi kelimelerinin id'si uuid'dir, sistem id'leriyle çakışmaz.
- Şema değişikliği sadece Drift migration ile yapılır. Her değişiklikte sürüm artar ve eski veritabanından açılışı deneyen migration testi yazılır.
- **Her cevap kaydı tek transaction:** tekrar olayı, kelime ilerlemesi ve eşitleme kuyruğu satırı birlikte yazılır, ya hepsi ya hiçbiri. Kayıt bitmeden sonraki soruya geçilmez.
- user.db açılamazsa dosya .bozuk uzantısıyla saklanır, boş user.db açılır. Hesap bağlıysa olaylar buluttan inip durum yeniden kurulur. Bağlı değilse kullanıcıya tek mesajla söylenir.
- Sorgular Drift'in parametreli sorgularıyla yazılır, SQL metni birleştirilerek kurulmaz.
- olay\_id uuid v4'tür. cihaz\_id donanım kimliği değil, uygulamanın ilk açılışta ürettiği uuid'dir. Hesap kimliği Firebase uid'dir, olaylarda alan olarak yoktur (bölüm 22).

### Tekrar olayı ve FSRS yeniden hesaplama

Olay alanları: olay\_id, cihaz\_id, cihaz\_sira (cihaz başına artan sayı), cihaz\_zamani, yerel\_gun (olayın yazıldığı yerel takvim günü), sunucu\_zamani, kelime\_id (reklam\_odulu olayında boş), kaynak (sistem veya kendi), tur (ilk\_ogrenme\_tamam, tekrar veya reklam\_odulu), egzersiz, sonuc (dogru, yanlis, bilmiyorum), fsrs\_notu (good veya again), fsrs\_surumu (kullanılan paket sürümü ve parametreler).

- Olay olarak sadece puanlı cevaplar, ilk\_ogrenme\_tamam ve reklam\_odulu yazılır. Eşleştirme, Söyle, cümle kur ve örnek cümle tekrarı olay üretmez.
- fsrs\_notu sonuçtan türetilir: dogru → good, yanlis ve bilmiyorum → again. Kullanıcıya not düğmesi gösterilmez.
- Olay sadece eklenir. Güncellenmez, silinmez. olay\_id benzersiz kısıttır, aynı olay iki kez işlenmez.
- **Yeniden hesaplama:** bir kelimenin olayları (cihaz\_zamani, cihaz\_sira, olay\_id) sırasıyla baştan işlenir. ilk\_ogrenme\_tamam FSRS'e Good, sonra her tekrar kendi notuyla gider. Çıkan sonuç dogru\_sayaci, basamak, yanlış sayısı, zor işareti ve FSRS durumudur.
- user.db'deki durum alanları önbellektir, gerçek kaynak olaylardır. FSRS durumu sadece sayaçlardan üretilmeye çalışılmaz.
- Test: canlı durum, olaylardan yeniden hesaplanan durumla aynı olmalı.
- FSRS paketi yükseltilirse eski olaylar yeni sürümle yeniden işlenir ve fark kontrol edilir. Bu yüzden fsrs\_surumu saklanır.
- ilk öğrenme ve normal tekrar ayrı akıştır. Tur alanı bunları ayırır, birbirinin yerine geçmez.

### Günlük hak ve zaman

- Gün = telefonun yerel takvim günü. Uygulama gördüğü en büyük tarihi saklar.
- Saat geri alınırsa yeni gün sayılmaz. Saat ileri alınırsa ileri günün hakkı kullanılır, geri alınınca o güne kadar hak yenilenmez. Yani kazanç yok, sadece kayma var.
- Saat dilimi değişirse yerel tarih esas alınır, en büyük tarih kuralı yine geçerli. Seyahatte erken yenileme küçük bir kayıp olarak kabul edilir.
- **Hak olaylardan hesaplanır:** bugünün hakkı = günlük hak (5) + bugünkü reklam bonusu (+5) − bugün tamamlanan ilk öğrenme olayı sayısı. Reklam izlenince tur=reklam\_odulu olayı yazılır (kelime\_id boş). Günde 1 reklam (karar verildi). Olaylar eşitlenince iki telefon aynı hakkı paylaşır. İkisi de çevrimdışıyken hak aşılabilir, bu küçük bir kayıp olarak kabul edilir. Sunucu hakkı doğrulamaz: kendi backend'imiz yok ve çevrimdışı çalışma şart.
- Hak birikmez. Uygulama 10 gün kapalı kalsa da ertesi gün hak 5'tir.
- Premium bitince o günün hakkı ücretsiz kurala göre hesaplanır. Zaten hakkı aşmışsa o gün yeni kelime olmaz, kuyruktaki kelimeler korunur.
- Hak, user.db'deki olaylardan hesaplandığı için uygulama yeniden başlayınca kaybolmaz.
- İnternet gelince Firebase sunucu zamanı bir kez karşılaştırılır. Fark 1 günden büyükse gün kuralı sunucu gününe göre kurulur (karar verildi).

## 18. Eşitleme, hesap ve içerik güncelleme

### Eşitleme

- Kuyruk satırı: olay\_id, deneme\_sayisi, son\_deneme, durum (bekliyor veya gonderildi). “gonderildi” sadece Firestore onayı gelince yazılır.
- Firestore'da olay belgesinin kimliği olay\_id'dir (users/{uid}/olaylar/{olay\_id}). Aynı olay iki kez yazılırsa tek belge kalır, yeniden gönderim güvenlidir.
- Gönderim hatasında artan bekleme ile yeniden denenir (30 saniye, 2 dakika, 10 dakika, en çok 1 saat). Uygulama öne gelince ve bağlantı gelince de denenir. Kullanıcıya mesaj gösterilmez.
- Eşitleme sırasında uygulama çökerse satır “bekliyor” kalır, tekrar gönderilir, çift kayıt olmaz.
- Sunucudan gelen olaylar tek transaction'da user.db'ye yazılır (olay\_id zaten varsa atlanır), sonra etkilenen kelimelerin durumu yeniden hesaplanır. Çökerse transaction geri alınır.
- sunucu\_zamani, eşitlenince Firestore sunucu zamanıyla yazılır.

### Hesap

- Hesap, giriş, çıkış, birleştirme ve iki cihaz kuralları **bölüm 22'dedir**. Bu başlıktaki eski anonim hesap ve birleştirme maddeleri kaldırıldı.
- **Hesap silme zorunlu** (Google Play'in hesap silme kuralı, güncel şartı Play Console'dan kontrol et). Profil'de “Hesabı sil”: Firestore'daki users/{uid} altı, Firebase hesabı ve yerel user dosyası silinir. Abonelik mağazadan iptal edilir, kullanıcıya söylenir. Geri alınamaz, onay ister.

### İçerik güncelleme (bölüm 10'daki yükleme sırasının yerini alır)

- **Manifest:** sürüm numarası, content.db'nin adı, boyutu ve sha256'sı, medya paketlerinin listesi (her paketin boyutu ve sha256'sı, bölüm 23).
- **Yükleme sırası (sen yaparsın):** medya paketleri sürümlü adlarla, sonra content.db, en son manifest.
- İndirme geçici klasöre yapılır, boyut ve sha256 doğrulanır. Yarıda kalırsa paket baştan iner (indirme birimi pakettir, bölüm 23). Aktif sürüm değişmez.
- Aktif sürüme geçiş atomiktir: tüm dosyalar doğrulanınca “aktif\_surum” tek yazımla yeni sürüme çevrilir. Çökerse eski sürüm çalışır.
- Eski sürüm, yenisi bir açılış boyunca sorunsuz çalışınca silinir (geri dönüş payı).
- İlk açılışta content.db ve ilk medya paketleri şart (bölüm 23). Sonraki açılışlarda güncelleme arka planda yapılır ve hatalar görünmez.
- Eksik veya bozuk ses ya da görsel tespit edilir, ilgili paket bir kez yeniden indirilir. Olmazsa o dosya yokmuş gibi davranılır (Dinle pasif, sesli egzersiz yazılı karşılığa düşer).
- İndirmeden önce boş yer kontrol edilir.
- Bozuk manifest yok sayılır, mevcut sürüm sürer. CSV kontrolü senin bilgisayarında (bölüm 10), bozuk içerik uygulamaya gitmez.

## 19. Hata yönetimi

İlke: kullanıcıya teknik detay yok, tek cümle Türkçe mesaj. Veri korunur. Öğrenme akışını durduran hata sadece kaçınılmazsa gösterilir.

| Durum | Davranış | Kullanıcı mesajı | Yeniden deneme |
| --- | --- | --- | --- |
| İnternet yok (öğrenirken) | Her şey çalışır, kuyruğa yazılır | Yok | Bağlantı gelince otomatik |
| İnternet yok (ilk açılış) | İnternet gerekli ekranı | İnternet gerekli. İlk açılışta kelime paketi indirilir. | Tekrar dene düğmesi |
| İndirme yarıda kaldı | Aktif sürüm değişmez | Yok | Otomatik, sonraki açılışta |
| Ses bulunamadı | Dinle pasif, yazılı karşılık | Yok | Bir kez yeniden indir |
| Görsel bulunamadı | Görselsiz kelime gibi | Yok | Bir kez yeniden indir |
| user.db açılamadı | .bozuk yap, boş aç, buluttan kur | Verilerin yeniden kuruluyor. (bağlı değilse: Verilerine ulaşılamadı.) | Yok |
| Cevap kaydı başarısız | Soru aynı kalır | Kaydedilemedi. Tekrar dene. | Bir otomatik, sonra kullanıcı |
| Firestore eşitleme başarısız | Kuyrukta kalır | Yok | Artan bekleme |
| Giriş veya bağlama hatası | Mevcut durum korunur | Giriş yapılamadı. Tekrar dene. | Kullanıcı |
| Mikrofon izni reddedildi | Söyle gösterilmez | Telaffuz için mikrofon izni gerekir. (Ayarlara git) | Kullanıcı |
| Konuşma tanıma yok | Söyle hiç çıkmaz | Yok (Oyna'da kısa not) | Her oturumda kontrol |
| Depolama yetersiz | İndirme veya kayıt başlamaz | Yeterli yer yok. | Kullanıcı |
| Reklam yüklenmedi | Düğme gizli | Yok | Sonraki ekran açılışı |
| Satın alma hatası | Premium durumu değişmez | Satın alma tamamlanamadı. (iptalde mesaj yok) | Kullanıcı |
| Premium durumu alınamıyor | Son bilinen durum kullanılır | Yok | Bağlantıda |
| Beklenmeyen hata | Hata yakalanır, uygulama çökmez | Bir şey ters gitti. (Ana sayfaya dön) | Yok |

- **Hata izleme:** Firebase Crashlytics (karar verildi, bölüm 21). Kelime içeriği, e-posta ve kullanıcı kimliği hata kayıtlarına girmez. Sadece hata türü, uygulama sürümü ve cihaz modeli.
- Yayın sürümünde detaylı hata ve yığın izi ekrana basılmaz, print kullanılmaz.
- Her kodlama promptu kendi hata senaryolarını bu tablodan alır.

## 20. Güvenlik ve gizlilik

### Alınanlar ve nasıl uygulanacağı

- **Gizli anahtarlar:** .env ve anahtar dosyaları .gitignore'da. R2 yükleme anahtarı sadece senin bilgisayarında durur. Sızarsa iptal edilip yenilenir. Uygulamada sadece açık olması tasarlanmış yapılandırma bulunur (Firebase yapılandırması, AdMob ve RevenueCat'in herkese açık SDK anahtarları). Test: yayın paketinde gizli anahtar taraması.
- **Firestore kuralları:** kullanıcı sadece kendi users/{uid} altını okur. Olaylar sadece oluşturulabilir (güncelleme ve silme yasak). Alan adları, tipleri ve boyut sınırı doğrulanır. Premium veya rol alanı yoktur. Kurallar request.auth.uid'ye güvenir, istemcinin gönderdiği herhangi bir kimlik alanına değil. Test: Firebase emulator ile kural testleri (başkasının verisi okunamaz, olay silinemez ve değiştirilemez, fazla alan reddedilir).
- **App Check** (Play Integrity): kotanın kötüye kullanılmasını azaltır. Yayından önce açılır (karar verildi, bölüm 21).
- **Premium:** durumu sadece RevenueCat'ten gelir. Firestore'da premium alanı yok.
- **Kullanıcı metni:** kendi kelimeleri ve örnek cümle düz yazı olarak gösterilir, HTML çalıştırılmaz. Uzunluk sınırı: kelime 60, cümle 200 karakter (karar verildi, bölüm 21).
- **Kullanıcı dosyaları:** ses ve görsel sadece telefonda, uygulamanın kendi klasöründe. Yüklenmez. Seçilen görsel küçültülür.
- **Bağımlılıklar:** pubspec.lock sürümlenir. Paket sürümlerini kodlama yapay zekâsı uydurmaz, pub.dev'den doğrulanır. Kullanılmayan paket kaldırılır. Yayın öncesi flutter pub outdated ve paketlerin güvenlik duyurularına bakılır.
- **Loglar:** kişisel veri ve token içermez.
- **KVKK ve gizlilik:** gizlilik politikası ve aydınlatma metni. İçinde: toplanan veri (hesap kimliği, öğrenme olayları, kendi kelimeleri, reklam kimliği), mikrofon kullanımı, silme hakkı ve hesap silme yolu. ⚠ speech\_to\_text telefonun konuşma tanıyıcısını kullanır, ses verisinin o servise gidip gitmediğini platform belgelerinden kontrol et. Reklam için kullanıcı onayı (Google UMP, karar verildi) ve Play Veri güvenliği formu.

### Alınmayanlar ve nedeni

- **Admin paneli, CORS:** panel ve web istemcisi yok (yönetim paneli v1 dışı).
- **E-posta doğrulama, parola politikası, parola sıfırlama:** e-posta ve parola girişi yok, sadece Google (Apple girişi v1'de yok).
- **Rate limiting:** kendi backend'imiz yok. Firestore kotası ve App Check yeter.
- **Webhook imzası:** RevenueCat SDK kullanılıyor, kendi webhook'umuz yok. İleride sunucu tarafı eklenirse imza doğrulanır.
- **HTML sanitization:** HTML gösterilmiyor.
- **Dosya yükleme doğrulaması:** kullanıcı dosyası yüklenmiyor. R2'ye yükleme sadece sende.
- **Gemini ve AI API anahtarı:** uygulamada AI servisi yok.
- **R2'de özel bucket ve signed URL:** içerik herkese aynı olduğu için okuma herkese açık (bölüm 16).
- **Kendi yedek prosedürü:** Firestore'u Google yönetir. İhtiyaç olursa sonra.

## 21. Onaylanan kararlar

1. “İlerlemeni yedekle” kartı (hesapsız kullanıcıya): ilk 20 kelimeden sonra, sonra haftada bir. **Karar: öneri onaylandı.**
2. Crashlytics kullanılsın: **evet.**
3. App Check yayından önce açılsın: **evet.**
4. Reklam için UMP onay ekranı: **eklenecek.**
5. Günde reklamla +5: **günde 1.**
6. Sunucu zamanıyla gün kuralı düzeltme eşiği: **1 gün.**
7. Kullanıcı metni uzunluk sınırları: **kelime 60, cümle 200 karakter.**

Bölüm 21'deki öneriler onaylandı, bu maddelerdeki ⚠ işaretleri artık kesin karar demektir. Başka kararlar: hesap oluşturma atlanabilir (“Şimdi değil”), Apple girişi v1'de yok, gerçek içerik hedefi 10.000 kelime (değişebilir, bölüm 23). **Ses motoru ve lisansı ertelendi:** sistem kelimelerinde ses zorunlu olduğundan, gerçek içerik hazırlığına başlamadan önce karar verilmeli.

## 22. Hesap ve çoklu cihaz kararları

Bu bölüm, bölüm 17-18'in aynı konudaki maddelerinin yerini alır. ChatGPT'nin önerisinden alınanlar: birleştirme tekrar çalıştırılabilir olacak, çıkışta eşitlenmemiş veri korunacak, iki cihaz serbest, çakışmayı olay günlüğü çözecek, testler zorunlu. Alınmayanlar en altta.

### Hesap

- **Firebase anonim hesap kullanılmaz.** Kullanıcı Google ile giriş yapana kadar hesapsızdır, her şey sadece telefonda durur. Olaylar yerelde birikir, buluta gitmez. Anonim hesapta bulut yedeği işe yaramaz (uygulama silinince hesap da gider) ve gereksiz veri saklamak olur. Giriş yapılınca yerel veri o hesaba yüklenir.
- RevenueCat, giriş yapılana kadar kendi anonim kimliğiyle çalışır. Girişten sonra Firebase uid ile eşlenir (RevenueCat'in logIn çağrısı, kullanmadan önce belgesinden doğrula). Satın alma hesapsız da çalışır, mağaza hesabıyla geri yüklenir.
- user.db aynı anda tek hesaba aittir. Olaylarda kullanici\_id alanı yoktur, hesap Firestore yolundan gelir (users/{uid}). Başka hesaba geçmeden önce yerel veri silinir, hesaplar karışmaz.

### Başlangıç ekranları

- **Karşılama:** iki giriş var: **Öğren** (yeni kullanıcı) ve **Zaten hesabım var** (kayıtlı kullanıcı).
- **Öğren akışı:** dil seçimi (destek dili, şimdilik Türkçe, diğerleri yakında) → hesap oluştur (Google ile devam et) → Nasıl çalışır → Hatırlatma → ana sayfa. Hesap açılırsa ilerleme hesaba kaydedilir. **Hesap oluşturma atlanabilir (“Şimdi değil”, karar verildi),** hesap sonra Profil'den açılır. Atlanırsa ilerleme sadece telefonda kalır, bu yüzden “İlerlemeni yedekle” kartı gösterilir.
- **Apple girişi v1'de yok** (v1.1).
- **Hesap zaten kayıtlıysa:** Öğren akışında seçilen hesabın kaydı varsa “Bu hesapla kayıt var” ekranı çıkar, Giriş yap düğmesi Zaten hesabım var girişine götürür.
- **Zaten hesabım var akışı:** Google ile giriş → buluttaki olaylar iner, ilerleme yüklenir (“İlerlemen yükleniyor”) → ana sayfa. Hesapta kayıt yoksa “Bu hesapla kayıt bulunamadı” ekranı çıkar (Öğren veya başka hesap dene). O girişte oluşan boş Firebase hesabı silinir.
- **Çıkış:** Karşılama ekranına döner (aşağıdaki Çıkış bölümü). Eşitlenmemiş olay varsa önce uyarı ekranı çıkar.
- **Profil:** hesapsızken “Hesap oluştur” ve “Zaten hesabım var”, hesaplıyken “Çıkış yap” ve “Hesabı sil”. Hesap silme ve çıkış ayrı onay ekranı ister.

### Giriş yapınca birleştirme

1. Kullanıcı Google ile giriş yapar. Hesap oluştururken seçilen hesap zaten kayıtlıysa “Bu hesapla kayıt var” ekranı çıkar ve kullanıcı Zaten hesabım var girişine yönlenir, yeni kayıt açılmaz. Telefonda hesapsız ilerleme varsa aşağıdaki birleştirme bu girişte çalışır.
2. Yerel olaylar hesabın olay günlüğüne yüklenir (olay\_id belge kimliği, yinelenenler ikinci kez yazılmaz).
3. Hesabın buluttaki olayları indirilir ve yerel olaylarla olay\_id'ye göre birleştirilir.
4. Etkilenen kelimelerin durumu yeniden hesaplanır.
5. Her adım tekrar çalıştırılabilir. Yarıda kesilirse aynı adım baştan çalışır, çift kayıt olmaz.
6. İstemci sadece kendi uid'sinin altına yazar. Sunucu tarafı birleştirme yoktur.

Yükleme bitip Firestore onayı gelmeden “giriş tamam” gösterilmez. Hata olursa yerel veri olduğu gibi kalır.

### Kendi kelimeleri, listeler ve ayarlar

- Olaylar gibi sadece eklenen kayıtlar değildir, değişir ve silinir. Her kayıtta guncelleme\_zamani ve silindi alanı olur. Silme gerçek silme değil, silindi işaretidir. Yoksa silinen kelime eşitlemede geri gelir.
- Çakışmada kayıt başına son yazan kazanır. Kayıtlar uuid ile birleşir, iki tarafın farklı kayıtları birlikte kalır. Aynı İngilizce kelime iki ayrı kayıt olabilir, v1'de kabul.
- Ayarlar: giriş yapılan hesabın ayarları korunur, telefondaki ayarlar onu ezmez.

### Çıkış

- Eşitlenmemiş olay yoksa: yerel veri silinir, çıkılır.
- Varsa: “Bazı cevapların henüz kaydedilmedi. Önce internete bağlan.” Kullanıcı yine de çıkmak isterse açık onay alınır ve verinin kaybolacağı söylenir.
- Çıkış bitince user.db temizlenir, uygulama hesapsız başlangıca döner.

### İki cihaz

- Serbest. Aynı hesap birden fazla telefonda kullanılabilir.
- Gerçek kaynak olay günlüğüdür. Firestore bu günlüğün bulut kopyası, SQLite her telefondaki çalışma kopyasıdır. Çakışmada “Firestore kazanır” yoktur, olayların birleşimi geçerlidir.
- Uygulama açılınca ve internet gelince yeni olaylar indirilir, durum yeniden hesaplanır.
- **Günlük hak olaylardan hesaplanır:** hak = 5 (artı her reklam\_odulu olayı için 5) eksi o günkü ilk\_ogrenme\_tamam sayısı. Olaylarda yerel\_gun alanı (olayın yazıldığı yerel takvim günü) bulunur. İki telefon eşitlenince aynı hakkı paylaşır. İkisi de çevrimdışıyken hak aşılabilir, bilinen sınırdır.
- Yeni olay türü: reklam\_odulu (kelime\_id yok). Hak bu olaylardan hesaplanır (bölüm 17 ile aynı kural).
- Hak sunucuda doğrulanmaz: kendi sunucumuz yok ve offline-first ile çelişir. Premium durumunu RevenueCat doğrular.

### Testler (zorunlu)

- Birleştirmeyi iki kez çalıştır: sonuç aynı, çift olay yok.
- Birleştirme ortasında uygulamayı kapat ve aç: tamamlanıyor, kayıp ve çift yok.
- Bekleyen olayla çıkış: uyarı çıkıyor, onaysız silinmiyor. Onayla çıkınca veri temizleniyor.
- Hesap A'dan çıkıp hesap B'ye girince A'nın verisi B'de görünmüyor.
- İki cihazdan gelen olaylar birleşiyor, durum olaylardan aynı hesaplanıyor.
- Bir cihazda silinen kendi kelimesi diğer cihazda geri gelmiyor.
- İki cihaz eşitlenince hak doğru azalıyor.

### Alınmayanlar ve düzeltmeler

- **Sunucu tarafı birleştirme:** kendi backend'imiz yok, gerekmiyor. İstemci sadece kendi uid'sinin altına yazar, Firestore kuralları bunu zorunlu kılar.
- **Sunucuda günlük hak doğrulaması:** yukarıda açıklandı.
- **“Firestore ana kaynak, SQLite önbellek”:** offline-first ilkesine ters. Olay günlüğü gerçek kaynaktır.
- **Firebase anonim hesap:** kaldırıldı.
- Firebase anonim hesabın kaldırılması ve hesap oluşturmanın atlanabilmesi onaylandı.

## 23. Gerçek içerik: 10.000 kelime (hedef, değişebilir)

Deneme içeriği 100 kelimedir. Gerçek hedef 10.000 kelime, sayı değişirse tasarım aynı kalır. Bu bölüm 10 ve 18'deki “ilk açılışta tam paket şart” kuralının yerine geçer.

- **Sorun:** 10.000 kelime ve örnek cümle için ses dosyaları muhtemelen yüzlerce MB tutar (kesin boyut ses motoruna ve kaydın kalitesine bağlı, motor seçilince hesapla). Hepsini ilk açılışta indirmek olmaz.
- **Paketleme:** content.db (metin, küçük) her zaman tam iner. Ses ve görsel, kelime id aralığına göre yaklaşık 100 kelimelik paketler (zip) olarak R2'de durur. Manifestte tek tek dosya değil, paket listesi vardır. Her paketin boyutu ve sha256'sı yazılır. İndirme birimi pakettir.
- **İlk açılış:** content.db ve ilk paket(ler) (ilk 100-200 kelime) inince uygulama kullanılabilir. Kalan paketler arka planda, Wi-Fi'de sırayla iner. ⚠ Ayarlarda “Tüm içeriği indir” seçeneği.
- **Öğren kuralı:** kullanıcı bir kelimeye Öğren deyince o kelimenin paketi cihazda olmalı. İnmemişse internet varsa indirilir, yoksa Öğren pasif olur ve kısa bir not çıkar. Böylece öğrenilen her kelimenin sesi offline çalışır.
- **Depolama:** öğrenilen kelimelerin paketleri cihazdan silinmez. Depolama dolarsa sadece hiç öğrenilmemiş kelimelerin paketleri silinir.
- **Kelime seçme listesi:** 10.000 satır tembel yüklenir. ⚠ Seviye ve sıklık sırası (A1'den başlar) ve seviye filtresi önerilir. Biliyorum veya Öğren denen kelimeler listeden kalkar. “Arama yok” kuralı değişmez.
- **Üretim hattı:** CSV → kontrol → ses üretimi → paketleme → R2'ye yükleme betikle otomatik olur. Ses motoru kararı bu hat için de gereklidir (bölüm 21).
- **Test:** 10.000 satırlık content.db ile liste akıcı kayıyor. Paket indirme kesilince sürüyor. Eksik paketli kelimede internet yokken Öğren pasif, ses yok diye çökme yok.
