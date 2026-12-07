# Oturum 4 | Çalışma Dosyası

Bugünün uygulamalarında boşluk doldurmuyorsunuz; ifadeleri kendiniz yazıyorsunuz. Her uygulama aynı beş adımla yapılır:

1. Dosyayı soldaki gezginde `oturumlar/04` klasöründen açıyorsunuz.
2. Numaralı yorumların (①, ②) altına istenen ifadeyi yazıyorsunuz. Yorum, `--` ile başlayan ve çalıştırılmayan not satırıdır; ifade, noktalı virgülle biten tek bir SQL komutudur. Yorumun altındaki satırlar ifadenin tablosunu ve kolonlarını, kalıbın da hangi örnekte durduğunu söyler.
3. Dosyayı Ctrl+S (Mac'te Cmd+S) ile kaydediyorsunuz.
4. Dosyayı DuckDB'de `.read` ve dosyanın yoluyla çalıştırıyorsunuz. Uygulama 1, 3 ve 4 iki kez çalıştırılır: ikinci çalıştırma, yüklemenin tekrarda tabloyu değiştirmediğini gösterir.
5. Çıktıyı okuyorsunuz.

Bir ifade hata verirse `.read` o ifadede durur ve dosyanın kalanı çalışmaz. İfade hata mesajına göre düzeltilir, dosya kaydedilir ve yeniden çalıştırılır. Uygulama 1'de ifadeler `BEGIN` ile `COMMIT` arasındadır ve bir hata işlemi açık bırakır. Dosyayı yeniden çalıştırmadan önce DuckDB'de `ROLLBACK;` yazıyorsunuz.

## Terminal Mi, DuckDB Mi?

| Satırın başı | Program | Buraya yazılanlar |
|---|---|---|
| `$` ile biter | Terminal | `make` ve `git` komutları |
| `calisma D` ile başlar | DuckDB | SQL sorguları, `.read` ve `.quit` |

- DuckDB terminalde `make sql` komutuyla açılır, `.quit` komutuyla kapanır.
- Uzun süren bir sorgu Ctrl+C ile durur.
- SQL sorgusu `;` ile biter. Enter'dan sonra imleç yeni satıra geçiyorsa sorgunun sonuna `;` yazıp Enter'a basıyorsunuz.

## Hazırlık

Terminalde:

```
make oturum N=04
make sql
```

DuckDB'de:

```
.read oturumlar/04/hazirlik.sql
```

Son satır `HAZIR: silver tablosu 16.779.679 satır, trafik bronze tablosunda Ocak 957.453 satır` yazar. Tablolar doğruysa dosya birkaç saniyede biter. Trafik bronze tablosu yoksa dosya onu Oturum 2 ödevindeki gibi Ocak dosyasından kurar; silver tablosu yoksa ya da sayıları farklıysa bronze tablosundan yeniden kurar. Bu durumda dosya bir iki dakika sürer. Dosya ödev dosyalarına dokunmaz. DuckDB `Terminated` yazıp kapanırsa Codespace'in belleği dolmuş olabilir: Codespace'i github.com/codespaces sayfasından durdurup tek sekmede açıyor ve hazırlık dosyasını yeniden çalıştırıyorsunuz. Son satırda `EKSİK` ya da bir hata görürseniz o satırı sohbete kopyalıyorsunuz.

`make oturum N=04` bu kez veri de getirir. `veri/api` klasörüne trafik API'sinin kayıtlı yanıtları, `veri/cdc` klasörüne hat kaydının değişiklik olayları gelir. İki klasörün `OKU-BENI.md` dosyası içeriği anlatır. `veri` klasörü depoya girmez.

## Blok 1 | Dosyadan Yükleme Ve Tekrar Çalıştırma

Amaç: bir dosyayı, ikinci kez çalıştığında tabloyu değiştirmeyecek biçimde yüklemek. Platform ELT ile çalışır: veri bronze katmanına olduğu gibi yüklenir, dönüşüm platformun içinde SQL ile yapılır. Aynı dosya `INSERT` ile ikinci kez yüklenince Ocak 957.453 satırdan 1.914.906 satıra çıkar ve hiçbir hata görünmez. Bir işlem bir kez de çalışsa birçok kez de çalışsa aynı sonucu veriyorsa idempotenttir. Sil ve yükle yöntemi önce dosyanın kendi satırlarını siler, sonra dosyayı yükler; silinecek satırları `_kaynak_dosya` kolonu gösterir. İki adım `BEGIN` ile `COMMIT` arasında tek işlemdir: ya ikisi birlikte kalıcı olur ya ikisi birlikte geri alınır.

Örnekler: `.read oturumlar/04/b1_ornekler.sql`

Örnekler trafik tablosunun Ocak satırlarından bir deneme kopyası kurar: `lake.bronze.trafik_deneme`. Asıl tabloya dokunulmaz.

**Uygulama 1: Şubat trafik dosyası (15 dakika)**

- Dosya: `oturumlar/04/u4_1_trafik_subat.sql`
- ① Eski Şubat satırlarını silen `DELETE` ifadesini yazıyorsunuz: `lake.bronze.trafik` tablosunda `_kaynak_dosya` değeri `trafik_2024_02.csv.gz` olan satırlar.
- ② Şubat dosyasını yükleyen `INSERT` ifadesini yazıyorsunuz. Kalıp Blok 1 örneklerinin 4. örneğinde; dosyanın ve tablonun adı değişir.
- Çalıştırma, iki kez: `.read oturumlar/04/u4_1_trafik_subat.sql`
- Kontrol: Şubat satırının sayısı Kontrol 2'nin yazdığı kaynak satır sayısıyla aynı, yükleme sayısı 1 olmalı.
- Hata verirse: DuckDB'de `ROLLBACK;` yazıyor, ifadeyi düzeltiyor ve dosyayı yeniden çalıştırıyorsunuz.
- Sohbete: ikinci çalıştırmadan sonra Şubat satırı.
- İleri görev: Mart dosyası için aynı işlem. `/*` ve `*/` satırlarını silip ③ ve ④'ün altına ifadeleri yazıyorsunuz.

## Blok 2 | API Ve JSON

Amaç: bir API'nin kayıtlı yanıtlarını okuyup her değeri doğru tipte bir görünüme çevirmek. Görünüm (VIEW) adı olan kayıtlı bir sorgudur: tablo gibi okunur ama veri tutmaz. API yanıtı JSON olarak ve sayfa sayfa gelir: bir sayfada en çok 32.000 kayıt, `total` toplam kayıt sayısı, `next` sonraki sayfanın adresi. `read_json` yanıtı okur, `unnest` kayıt listesini satırlara açar. Değerler yazı olarak gelir. Bilgisayar iki yazıyı sözlükteki gibi ilk harften karşılaştırır: yazı olarak "999", "1580"den büyük sayılır. Bu yüzden her alan doğru tipe çevrilir. `::BIGINT` değeri tam sayıya, `::DOUBLE` ondalık sayıya, `::TIMESTAMP` tarih ve saate çevirir. API "çok fazla istek" (429) ya da sunucu hatası (500, 502, 503) döndürürse istek bekleyerek yeniden denenir. Kaynak geç saatleri sonradan tamamlar: 1 Şubat'ın ilk çekiminde son üç saatin 738 ölçümü yoktu.

Örnekler: `.read oturumlar/04/b2_ornekler.sql`

**Uygulama 2: API yanıtından tipli görünüm (15 dakika)**

- Dosya: `oturumlar/04/u4_2_api_gorunumu.sql`
- ① Kalan altı alanın tip dönüşümünü yazıyorsunuz: `LATITUDE` ve `LONGITUDE` `DOUBLE`; `MINIMUM_SPEED`, `MAXIMUM_SPEED`, `AVERAGE_SPEED` ve `NUMBER_OF_VEHICLES` `BIGINT`. Her satır aynı kalıpta yazılır: `r.ALAN::TIP AS ALAN,`
- ② Çekim zamanına göre kayıt sayısını veren sorguyu yazıyorsunuz: `trafik_api` görünümünden `_cekim_zamani` ve `count(*)`.
- Çalıştırma: `.read oturumlar/04/u4_2_api_gorunumu.sql`
- Kontrol: Adım 2'deki `DESCRIBE` on kolon gösterir; hız ve araç sayıları `BIGINT`, koordinatlar `DOUBLE`, zamanlar `TIMESTAMP` olmalı.
- Sohbete: iki çekimin kayıt sayısı ve 21:00-23:00 arasındaki eksik ölçümlerin toplamı.
- İleri görev: ilk çekim 21:00-23:00 arasında kaç aracı eksik saydı? `sum(...) FILTER (WHERE ...)` toplamı yalnızca koşulu sağlayan satırlarla alır.

Oturumda aynı görünüm bir AI asistanına da yazdırıldı. Asistanın görünümü `oturumlar/04/ai_gorunum.sql` dosyasına yapıştırılır ve `.read oturumlar/04/b2_ai_testi.sql` ile sınanır. Prompt, prompt kütüphanesinin 1. promptudur.

## Blok 3 | Geç Gelen Veri Ve MERGE

Amaç: aynı ölçümün iki çekimle geldiği kaynağı tabloya, her ölçüm tek satır ve en doğru değeriyle olacak biçimde yüklemek. Raporlar olay zamanına, yani ölçümün zamanına göre toplanır; kaydın geldiği an varış zamanıdır. İkinci çekim `INSERT` ile eklenince 1 Şubat 63.611 satır olur, oysa 57.164 ölçüm vardır. `MERGE` kaynağı hedefle anahtardan eşleştirir: anahtar `DATE_TIME` ve `GEOHASH`. Eşleşen satır yalnızca daha yeni bir çekimle güncellenir, eşleşmeyen satır eklenir. Aynı veri ikinci kez geldiğinde hiçbir satır değişmez ve yeni snapshot yazılmaz. Kaynak `MERGE`'ten önce ölçüm başına tek satıra indirilir: `row_number()` her ölçümün kayıtlarını en yeni çekimden başlayarak 1, 2 diye numaralar, `QUALIFY` yalnızca 1 numarayı bırakır. Böylece en son çekim kazanır.

Örnekler: `.read oturumlar/04/b3_ornekler.sql`

Örnekler deneme tablosuyla çalışır: `lake.silver.trafik_deneme`. Örnek dosyası `yukleme_kontrol` makrosunu da tanımlar: `FROM yukleme_kontrol('tablo');` bir tabloyu 1 Şubat'ın kaynak dosyasıyla karşılaştırır.

**Uygulama 3: geç gelen kayıtlar MERGE ile (15 dakika)**

- Dosya: `oturumlar/04/u4_3_merge.sql`
- ① `MERGE` ifadesini yazıyorsunuz. Kaynak `trafik_api` görünümü, hedef `lake.silver.trafik` tablosu. `USING` içindeki sorgu her ölçümü tek satıra indirir ve en son çekim kazanır. Eşleşen satır yalnızca daha yeni bir çekimle güncellenir, eşleşmeyen satır eklenir. Kalıp Blok 3 örneklerinin 3. ve 5. örneğinde.
- Çalıştırma, iki kez: `.read oturumlar/04/u4_3_merge.sql`
- Kontrol: `satir` ile `anahtar` aynı, `eksik` ve `fazla` 0 olmalı; ikinci çalıştırmada `snapshot` artmamalı. Son satır, Adım 5'in anahtar kontrolü, TAMAM yazmalı. EKSİK yazıyorsa satırdaki açıklama düzeltilecek yeri söyler.
- Tablo bozulursa: DuckDB'de `DROP TABLE lake.silver.trafik;` yazıp dosyayı yeniden çalıştırıyorsunuz.
- Sohbete: ikinci çalıştırmanın satırı.
- İleri görev: kazanan satırlar hangi dosyadan geldi? `lake.silver.trafik` tablosunda `_kaynak_dosya` kolonuna göre satır sayısını veren sorgu.

Oturumda aynı `MERGE` bir AI asistanına da yazdırıldı. Asistanın `MERGE`'ü `oturumlar/04/ai_merge.sql` dosyasına yapıştırılır ve `.read oturumlar/04/b3_ai_testi.sql` ile boş bir tabloda iki kez çalıştırılır. Prompt, prompt kütüphanesinin 2. promptudur.

## Blok 4 | CDC Ve Şema Evrimi

Amaç: bir veritabanının değişikliklerini olay olarak alıp hat tablosuna doğru sırayla ve bir kez uygulamak. Log tabanlı CDC veritabanının işlem günlüğünü okur; ekleme, güncelleme ve silme oluş sırasıyla gelir. Her olay dört alan taşır: `lsn` olayın veritabanındaki sıra numarası, `op` türü (`c` ekleme, `u` güncelleme, `d` silme), `before` değişiklikten önceki satır, `after` sonraki satır. Olaylar dosyanın sırasıyla değil `lsn` sırasıyla uygulanır: 500T'nin iki güncellemesi dosyaya ters sırayla yazılmıştır. Aynı olay iki kez gelebilir; hat başına yalnızca son olay uygulanır. Silme fiziksel olabilir, satır tablodan çıkar; mantıksal olabilir, satır kalır ve işaretlenir. Olaylar yeni bir alan getirdiğinde tabloya kolon eklenir: `ALTER TABLE ... ADD COLUMN`.

Örnekler: `.read oturumlar/04/b4_ornekler.sql`

Şema evrimi örneği deneme tablosuyla çalışır: `lake.silver.hat_deneme`.

**Uygulama 4: CDC olaylarını uygulamak (20 dakika)**

- Dosya: `oturumlar/04/u4_4_cdc.sql`
- ① Her hat için son olayı bırakan sorguyu yazıyorsunuz: `hat_olay` görünümünden, hat başına `lsn`'i en büyük olay. Kalıp Blok 4 örneklerinin 5. örneğinde.
- ② `MERGE`'ün üç `WHEN` satırını yazıyorsunuz. Eşleşen hattın son olayı silmeyse satır silinir. Eşleşen hattın olayı satırdan yeniyse güzergah, açılış tarihi ve `_lsn` güncellenir. Tabloda olmayan hattın son olayı silme değilse satır eklenir.
- Çalıştırma, iki kez: `.read oturumlar/04/u4_4_cdc.sql`
- Kontrol: Adım 4'ün sorgusu 27 hat gösterir: 13 ekleme, 13 silme, 1 güncelleme. Adım 6'da `fark` 0 olmalı; ikinci çalıştırmada `snapshot` artmamalı.
- Tablo bozulursa: DuckDB'de `DROP TABLE lake.silver.hat;` yazıp dosyayı yeniden çalıştırıyorsunuz.
- Sohbete: ikinci çalıştırmanın kontrol satırı.
- İleri görev: mantıksal silme. Silinen hat tablodan çıkmaz, `silindi` kolonu `true` olur. `/*` ve `*/` satırlarını silip ③ numaralı yorumun altına `MERGE`'ü yazıyorsunuz.

## Ödev

Dosya `sql/silver/trafik.sql` silver trafik tablosunu iki kaynaktan doldurur: Ocak'ın backfill'i bronze tablosundan, 1 ve 2 Şubat API yanıtlarından. Dosyada beş adımın başlığı var; içini siz yazıyorsunuz. Adımların ayrıntısı, beklenen çıktı ve kontrolün HATA satırları ödev belgesinde: `Data-Engineering-Oturum-04-Odev.docx`.

- Çalıştırma, iki kez: `.read sql/silver/trafik.sql`. İkinci çalıştırma tabloyu değiştirmez.
- Kontrol: DuckDB'den `.quit` ile çıkıp terminalde `make odev-kontrol N=04`. Bütün adımlar TAMAM olduğunda son satır kanıt kodunu verir.
- Teslim: değişiklikler `git push` ile deponuza gönderilir; kanıt kodu ve deponuzun bağlantısı Airtable'a yüklenir.
- Son teslim: 7 Aralık 2026 Pazartesi, oturum başlamadan önce.

Pazartesi oturumu ödev kontrolüyle açılır; kontrol hazırlıktan önce yapılır.

## Ortam Çalışmazsa

Uygulamalar eğitmen ekranından izlenir ve aynı dosyalar oturumdan sonra çalıştırılır.
