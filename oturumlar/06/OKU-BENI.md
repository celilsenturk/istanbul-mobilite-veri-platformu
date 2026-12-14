# Oturum 6 | Çalışma Dosyası

Bugün aynı tabloları Apache Spark ile işleyeceksiniz. Spark'a da DuckDB'de yazdığınız gibi SQL yazılır; değişen, sorguyu çalıştıran motordur. Uygulamalarda sorguları terminale yazacaksınız. Her sorgu bu dosyada; satırların ne yaptığı sorgunun hemen altında anlatılır. Sorguyu buradan kopyalayıp terminale yapıştırabilirsiniz.

Bugünün hikayesi: İstanbul Mobilite Veri Platformu'nun veri ekibindesiniz. Köprü bakım ekibi beş köprüde gece çalışması planlıyor ve trafiğin en az olduğu saati soruyor. Cevap 12 aylık trafik verisinde: 19.080.773 ölçüm.

Uygulamayı bitiremezseniz: çözüm slaytından sonra eğitmen çözümü sohbete yapıştırır. Sorguyu terminale yapıştırıp sonraki uygulamaya geçin.

## Üç Terminal

| Terminal | Nasıl açılır | Buraya yazılanlar |
|---|---|---|
| Komut terminali | Codespace'in açtığı terminal; satır `$` ile biter | `make`, `bash` ve `git` komutları |
| Spark terminali | Yeni bir terminalde `bash oturumlar/06/spark.sh`; satırın başında `spark-sql ()>` görünür | Spark SQL sorguları, `SET`, `source` ve `exit;` |
| DuckDB terminali | Yeni bir terminalde `make sql`; satırın başında `calisma D` görünür | DuckDB SQL sorguları, `.timer on` ve `.quit` |

- Yeni terminal, terminal panelinin sağ üstündeki `+` işaretiyle açılır. Terminaller panelin sağındaki listede durur.
- Spark terminali açılırken birkaç satır yazar; `WARN` ile başlayan satırlar hata değildir. Terminal hazır olduğunda `Spark master: local[2]` satırı ve `spark-sql ()>` görünür. Açılış yarım dakika kadar sürer.
- Spark terminalinde her sorgu noktalı virgülle biter. Sorgu birden çok satırsa Enter alt satıra geçer ve satırın başında `>` görünür; Spark sorguyu noktalı virgülü görünce çalıştırır.
- Spark sonucu kolonları sekmeyle ayırarak yazar ve altına süreyi ekler: `Time taken: 3.794 seconds, Fetched 3 row(s)`. Süre saniyedir; sizin ekranınızdaki sayı birkaç saniye farklı olabilir.
- Spark terminali açık kaldığı sürece bütün bloklarda aynı terminal kullanılır; molada da kapatılmaz. Spark terminalinden `exit;` ile, DuckDB terminalinden `.quit` ile çıkılır.

## Hazırlık

Komut terminalinde, depo kökünde:

```
make oturum N=06
bash oturumlar/06/hazirlik.sh
```

Son satır `HAZIR: trafik bronze tablosu 12 ay 19.080.773 satır, köprü hücreleri 26 satır, Spark kataloğa bağlı` yazar. Hazırlık üç adımda çalışır:

- Lab servislerine bakar.
- Trafik bronze tablosunu 12 aya tamamlar. Tabloda şimdiye kadar yalnızca Ocak vardı; Şubat'tan Aralık'a kadar 11 ay `veri` klasöründeki dosyalardan eklenir ve her aylık dosya tabloda tam bir kez bulunur. Aynı adım köprü hücreleri tablosunu da kurar: `lake.silver.kopru_hucre`. Tablo `oturumlar/06/kopru_hucre.csv` dosyasından gelir. Bu adım bir iki dakika sürebilir.
- Spark'ın kataloğa bağlandığını, köprü hücrelerini okuyarak dener.

Son satırda `EKSİK` görürseniz o satırı sohbete kopyalayın.

## Blok 1 | Spark'a Giriş: Aynı SQL, Dağıtık Motor

Amaç: aynı sorguyu tek makinede çalışan DuckDB'de ve işi parçalara bölen Spark'ta çalıştırmak ve Spark'ın hangi durumda gerektiğini ölçerek söylemek.

- DuckDB tek bir bilgisayarda çalışır. Veri o bilgisayarın belleğine ve diskine sığdığı sürece çok hızlıdır.
- Spark işi parçalara böler ve parçaları birden çok bilgisayarda aynı anda çalıştırır. Bu yönteme dağıtık işleme denir. Spark'ın gücü, veri tek bir bilgisayara sığmadığında ortaya çıkar.
- Driver: Spark'ın planı yapan parçası. Sorguyu okur, işi küçük görevlere böler ve görevleri dağıtır.
- Executor: görevleri çalıştıran parça. İşyerindeki bir Spark kümesinde her executor ayrı bir bilgisayarda çalışır.
- Görev (task): verinin bir parçası üzerinde yapılan iş. Her görev tablonun bir bölümünü okur; aynı anda çalışan görev sayısı çekirdek sayısı kadardır.
- Lab'da Spark tek bir bilgisayarda çalışır: `local[2]`. Driver ve executor aynı programdadır ve aynı anda iki görev çalışır, çünkü Codespace'in iki çekirdeği var.
- Spark tablolara DuckDB'yle aynı katalogdan ulaşır. DuckDB'de okuduğunuz `lake.bronze.trafik` tablosu Spark'ta da aynı adla okunur; veri kopyalanmaz.

**Spark terminalini açmak: eğitmenle birlikte**

Yeni bir terminal açın ve yazın:

```
bash oturumlar/06/spark.sh
```

- Betik Spark'ın SQL terminalini, yani `spark-sql` programını açar. Spark'ın ayarları lab'ın ayar dosyasından gelir: iki çekirdek, sürücüye 1 GB bellek ve `lake` kataloğu.
- Betik üç ayar ekler: Spark'ın bilgi satırlarını gizler, Spark'ın kendi yerel kataloğunu kurmaz ve sonuçların üstüne kolon adlarını yazar. Ayarların açıklaması betiğin ilk satırlarında.

Terminal hazır olunca ilk sorgu:

```
SELECT count(*) AS satir FROM lake.bronze.trafik;
```

Sonuç `19080773`. Spark, hazırlığın 12 aya tamamladığı tabloyu okudu.

**Uygulama 1: gecenin en sakin saati (15 dakika)**

Köprü bakım ekibi gece çalışmasının saatini belirleyecek. Önce bütün şehirde trafiğin en az olduğu saati soruyor. Cevabı aynı sorguyla iki motorda bulacak ve süreleri karşılaştıracaksınız.

Sorgu:

```
SELECT hour(DATE_TIME) AS saat,
       round(avg(NUMBER_OF_VEHICLES), 1) AS ort_arac
FROM lake.bronze.trafik
GROUP BY saat
ORDER BY ort_arac
LIMIT 3;
```

- `hour(DATE_TIME)`: ölçümün saati, 0 ile 23 arasında.
- `avg(NUMBER_OF_VEHICLES)`: ölçülen araç sayısının ortalaması. `round(..., 1)` sonucu bir ondalığa yuvarlar.
- `GROUP BY saat`: 19 milyon ölçüm 24 saate toplanır.
- `ORDER BY ort_arac` ve `LIMIT 3`: en az araçlı üç saat.

- ① Sorguyu Spark terminalinde çalıştırın. Sonucu ve `Time taken` satırındaki süreyi not edin.
- ② Yeni bir terminal açın, `make sql` ile DuckDB'yi açın ve süre ölçümünü açın:

```
.timer on
```

- ③ Aynı sorguyu DuckDB terminalinde çalıştırın. Süre sonucun altındaki `Run Time (s): real` satırında.
- ④ İki sonucu ve iki süreyi karşılaştırın. Hangisi hızlı? Neden?
- Sohbete: en sakin saat, Spark'ın süresi ve DuckDB'nin süresi.
- İleri görev: Bakım ekibi hafta sonu gecelerinde de çalışabilir. Hafta sonu en sakin saat aynı mı? Spark'ta sorgunun `FROM` satırının altına `WHERE dayofweek(DATE_TIME) IN (1, 7)` ekleyin; Spark'ta 1 pazar, 7 cumartesi demektir.

## Blok 2 | Spark'ın Planı: İş, Aşama, Görev Ve Shuffle

Amaç: Spark'ın bir sorguyu nasıl parçalara böldüğünü planda ve arayüzde görmek.

- Spark bir sorguyu hemen çalıştırmaz; önce bir plan kurar. Plan, verinin hangi sırayla okunacağını, süzüleceğini ve toplanacağını anlatır. `EXPLAIN` planı terminale yazar.
- Tembel değerlendirme: Spark'a sonucu isteyen bir komut gelene kadar hiçbir veri okunmaz. Görünüm tanımlamak plana bir adım ekler; görünümden `SELECT` ile sonuç istemek planı çalıştırır.
- İş (job): sonucu isteyen her komutun başlattığı çalışma. Bir sorgu birden çok iş başlatabilir.
- Aşama (stage): işin, veri taşınmadan çalışan bölümü. Veri taşınması gerektiğinde yeni bir aşama başlar.
- Shuffle: verinin görevler arasında taşınması. `GROUP BY` aynı saatin satırlarını tek bir görevde toplamak için shuffle yapar. Planda adı `Exchange`. İşyerindeki bir kümede shuffle verinin ağ üzerinden bilgisayardan bilgisayara gitmesi demektir ve Spark'ta en pahalı işlerden biridir.
- Kısmi toplama: Spark shuffle'dan önce her görevde kendi parçasını toplar. Taşınan, 19 milyon satır değil, her görevin 24 satırlık özetidir.

**Spark arayüzü**

Spark terminali açıkken Spark bir web arayüzü de açar: 4040 numaralı bağlantı noktası. Terminal panelinin üstündeki sekmelerden PORTS'a tıklayın; listede `Spark arayüzü (4040)` satırı var. Satırın üzerine gelince görünen küre simgesi arayüzü tarayıcıda yeni bir sekmede açar.

- Jobs sekmesi: her işin aşamaları ve görev sayıları.
- SQL / DataFrame sekmesi: her sorgu bir satır. Satırdaki sorguya tıklanınca planın şeması açılır; her kutunun altında o adımın kaç satır işlediği yazar.
- Arayüz yalnızca Spark terminali açıkken çalışır. Terminal kapanınca sayfa da kapanır.

**Uygulama 2: 19 milyon satırdan 24 satıra (15 dakika)**

Bakım ekibinin yazılımcısı soruyor: Spark bu sorguda neden birkaç saniye bekledi, o sürede ne yaptı? Cevabı Spark arayüzünde bulacaksınız.

- ① Uygulama 1'in sorgusunu bu dosyadan kopyalayıp Spark terminalinde bir kez daha çalıştırın.
- ② Spark arayüzünü açın ve SQL / DataFrame sekmesinde en son sorguya tıklayın. Şemada üç sayıyı bulun: tablodan okunan satır sayısı (`BatchScan`), shuffle'a giren satır sayısı (`Exchange` kutusundaki `shuffle records written`) ve sonuçtaki satır sayısı (en üstteki `HashAggregate`).
- ③ Jobs sekmesinde en üstteki iki iş bu sorgunundur. Tasks sütununda görev sayısı büyük olan iş, tablonun tarandığı iştir; kaç görev çalıştı? Shuffle'a giren satır sayısını görev sayısı ve 24 saat ile açıklayın.
- ④ Tembel değerlendirmeyi deneyin. Gece saatlerinin görünümünü tanımlayın:

```
CREATE OR REPLACE TEMPORARY VIEW gece AS
SELECT * FROM lake.bronze.trafik WHERE hour(DATE_TIME) < 6;
```

- `TEMPORARY VIEW`: yalnızca bu Spark terminalinde yaşayan, adı olan bir sorgu. Veri yazmaz; terminal kapanınca silinir.
- `hour(DATE_TIME) < 6`: gece 00.00 ile 05.59 arasındaki ölçümler.

Jobs sekmesini yenileyin: yeni bir iş var mı? Sonra görünümden sonuç isteyin ve Jobs sekmesine yeniden bakın:

```
SELECT count(*) AS gece_olcumu FROM gece;
```

- Sohbete: okunan satır, shuffle'a giren satır ve sonuçtaki satır sayısı; görünüm tanımlanınca iş başladı mı?
- İleri görev: Planı terminalde okuyun. Uygulama 1'in sorgusunun başına `EXPLAIN` yazıp çalıştırın. Çıktıyı aşağıdan yukarı okuyun ve her satırı arayüzdeki bir kutuyla eşleştirin.

## Blok 3 | Join Stratejileri: Broadcast Ve Sort-Merge

Amaç: büyük bir tabloyu küçük bir tabloyla birleştirirken Spark'ın seçtiği yöntemi planda görmek ve ölçmek.

- Köprü hücreleri tablosu, `lake.silver.kopru_hucre`: her köprünün orta noktasına 1 km'den yakın trafik hücreleri. Beş köprü, 26 hücre. Avrasya Tüneli listede yok: tünelin orta noktası denizin altında; 1 km içindeki üç hücre kıyıdaki yolların trafiğini ölçer ve tünelin trafiğini ayıramaz.
- Join'de aynı anahtarlı satırların aynı görevde buluşması gerekir. Spark bunun için iki yoldan birini seçer.
- Broadcast join: küçük tablonun bir kopyası her göreve gönderilir. Büyük tablo yerinden kıpırdamaz; her görev kendi parçasını kopyayla birleştirir. Planda adı `BroadcastHashJoin`.
- Sort-merge join: iki tablo da anahtara göre shuffle edilir ve sıralanır; aynı anahtar aynı göreve düşer. İki tablo da büyük olduğunda kullanılır. Planda adı `SortMergeJoin`.
- Spark seçimi tablonun boyutuna bakarak yapar: tablolardan biri 10 MB'tan küçükse broadcast. Eşiğin ayarı `spark.sql.autoBroadcastJoinThreshold`.

**Uygulama 3: en sakin köprü saatleri (15 dakika)**

Bakım ekibi şehrin geneliyle değil, köprüleriyle ilgileniyor. Gece çalışması için en sakin beş köprü-saat ikilisini istiyor. 19 milyon ölçümü 26 satırlık köprü hücreleri tablosuyla birleştireceksiniz ve Spark'ın yöntemini ölçeceksiniz.

Sorgu:

```
SELECT k.kopru, hour(t.DATE_TIME) AS saat,
       round(avg(t.NUMBER_OF_VEHICLES), 1) AS ort_arac
FROM lake.bronze.trafik t
JOIN lake.silver.kopru_hucre k ON t.GEOHASH = k.geohash
GROUP BY k.kopru, saat
ORDER BY ort_arac
LIMIT 5;
```

- `t` ve `k`: tabloların kısa adları. `t.DATE_TIME` trafik tablosunun, `k.kopru` köprü hücreleri tablosunun kolonudur.
- `JOIN ... ON t.GEOHASH = k.geohash`: ölçümün hücresi köprü hücreleri tablosunda varsa ölçüm sonuca girer ve yanına köprünün adı gelir. Köprülerden uzaktaki ölçümler elenir.
- `GROUP BY k.kopru, saat`: her köprünün her saati bir satır.

- ① Sorguyu Spark terminalinde çalıştırın ve süreyi not edin.
- ② Spark arayüzünün SQL / DataFrame sekmesinde sorgunun şemasını açın. Join kutusunun adı ne? Köprü hücreleri tablosundan kaç satır geldi?
- ③ Broadcast'i kapatın:

```
SET spark.sql.autoBroadcastJoinThreshold = -1;
```

- `SET`: bu Spark terminalinin bir ayarını değiştirir. `-1` eşiği kapatır: Spark hiçbir tabloyu kopyalayarak birleştiremez. Ayar yalnızca bu terminalde geçerlidir.

- ④ Aynı sorguyu yeniden çalıştırın ve süreyi not edin. Arayüzde yeni şemayı açın: join kutusunun adı ne oldu? Trafik tablosundan gelen `Exchange` kutusu kaç satır taşıdı?
- ⑤ Eşiği varsayılan değerine, 10 MB'a geri döndürün:

```
RESET spark.sql.autoBroadcastJoinThreshold;
```

- Sohbete: en sakin köprü-saat, iki süre ve broadcast kapalıyken shuffle'a giren satır sayısı.
- İleri görev: her köprünün kendi en sakin saati. `min_by(saat, ort_arac)`: `ort_arac`'ın en küçük olduğu satırın saati.

```
WITH saatlik AS (
  SELECT k.kopru, hour(t.DATE_TIME) AS saat,
         round(avg(t.NUMBER_OF_VEHICLES), 1) AS ort_arac
  FROM lake.bronze.trafik t
  JOIN lake.silver.kopru_hucre k ON t.GEOHASH = k.geohash
  GROUP BY k.kopru, saat
)
SELECT kopru, min_by(saat, ort_arac) AS en_sakin_saat, min(ort_arac) AS en_az_arac
FROM saatlik
GROUP BY kopru
ORDER BY en_az_arac;
```

## Blok 4 | Sonucu Iceberg'e Yazmak: Dosya, Partition Ve Bakım

Amaç: Spark'ın sonucunu Iceberg tablosuna yazmak ve tablonun dosya düzenine ölçerek karar vermek.

- Spark Iceberg tablosuna `CREATE TABLE ... AS SELECT` ile yazar. `CREATE OR REPLACE` tablo varsa yeniden yazar; dosya ikinci kez çalıştığında satırlar ikiye katlanmaz.
- Her Iceberg tablosunun yanında metadata tabloları vardır. `lake.gold.kopru_saatlik.files` tablonun veri dosyalarını, `.snapshots` tablonun sürümlerini listeler.
- Partition: tablonun dosyalarını bir kolonun değerine göre ayrı klasörlere bölmek. Sorgu yalnızca ilgili klasörleri okur. Bu, her klasörde yüzlerce MB veri olduğunda kazandırır.
- Küçük dosya sorunu: her dosyayı açmanın sabit bir maliyeti vardır. Veri binlerce küçük dosyaya bölünürse okuma, verinin kendisinden çok dosya açmaya zaman harcar.
- Compaction: küçük dosyaları büyük dosyalarda birleştiren bakım işi. Iceberg'de `rewrite_data_files`.
- Snapshot temizliği: eski sürümleri ve artık okunmayan dosyaları silen bakım işi. Iceberg'de `expire_snapshots`.

**Gold tablosu: eğitmenle birlikte**

Bakım ekibinin her sabah açacağı tablo: her köprünün her gününün her saati bir satır. Tabloyu kuran SQL `spark/kopru_saatlik.sql` dosyasında. Dosyayı soldaki gezginde açın ve satırları eğitmenle birlikte okuyun. Spark terminalinde çalıştırın:

```
source spark/kopru_saatlik.sql;
```

- `source`: bir SQL dosyasını Spark terminalinde baştan sona çalıştırır.
- Dosyanın ikinci sorgusu tablonun satır sayısını ve tarih aralığını yazar: 40083 satır, 5 köprü, 2024-01-01 ile 2024-12-31 arası.

Tablonun dosyaları:

```
SELECT count(*) AS dosya, round(avg(file_size_in_bytes) / 1024, 1) AS ort_kb
FROM lake.gold.kopru_saatlik.files;
```

- `file_size_in_bytes`: dosyanın bayt cinsinden boyutu. 1024'e bölmek KB'a çevirir.

**Eğitmenin gösterimi: her gece bir dosya**

`oturumlar/06/kucuk_dosyalar.sql` dosyası aynı tablonun Aralık'ın ilk haftasını yedi ayrı yazmayla, her gece bir gün olarak yeni bir tabloya ekler. Ardından dosya ve snapshot sayısını sayar, compaction ve snapshot temizliği yapar ve tabloyu siler. Gösterimi eğitmenin ekranında izleyin; oturumdan sonra kendi terminalinizde `source oturumlar/06/kucuk_dosyalar.sql;` ile tekrarlayabilirsiniz.

**Uygulama 4: AI'ın partition önerisi (15 dakika)**

Ekipten biri gold tablosunu bir AI asistanına sordu. Asistanın önerisi: "Tabloyu tarihe göre partition'layın; sorgular yalnızca ilgili günün dosyalarını okur ve hızlanır." Öneriyi ölçerek kabul ya da reddedeceksiniz.

- ① AI'ın önerdiği tabloyu kurun: gold tablosunun günlük partition'lı kopyası.

```
CREATE OR REPLACE TABLE lake.gold.kopru_saatlik_gunluk
USING iceberg
PARTITIONED BY (tarih)
AS SELECT * FROM lake.gold.kopru_saatlik;
```

- `USING iceberg`: tablonun biçimi Iceberg.
- `PARTITIONED BY (tarih)`: her gün ayrı bir klasör ve en az bir ayrı dosya.
- `AS SELECT * FROM lake.gold.kopru_saatlik`: satırlar gold tablosundan aynen kopyalanır; değişen yalnızca dosya düzeni.

- ② İki tablonun dosya sayısını ve ortalama dosya boyutunu karşılaştırın. Gold tablosunun sorgusu yukarıda; günlük tablo için tablo adını değiştirin:

```
SELECT count(*) AS dosya, round(avg(file_size_in_bytes) / 1024, 1) AS ort_kb
FROM lake.gold.kopru_saatlik_gunluk.files;
```

- ③ Bakım ekibinin sorusunu iki tabloda çalıştırın ve süreleri karşılaştırın: Galata Köprüsü'nde gece 03.00'te trafik yıl boyunca ortalama kaç araç?

```
SELECT count(*) AS gun, round(avg(ort_arac), 1) AS ort_arac
FROM lake.gold.kopru_saatlik
WHERE kopru = 'Galata Köprüsü' AND saat = 3;
```

Aynı sorguyu `lake.gold.kopru_saatlik_gunluk` tablosunda çalıştırın.

- ④ Karar verin: bakım ekibi hangi tabloyu kullanmalı? Neden?
- Sohbete: iki tablonun dosya sayısı, iki süre ve kararınız.
- İleri görev: AI'ın önerisinin kazandırdığı tek sorgu türünü deneyin, tek günlük sorgu: `WHERE kopru = 'Galata Köprüsü' AND tarih = DATE '2024-12-31' AND saat < 6`. İki tabloda süreleri karşılaştırın. Ardından günlük tabloda compaction çalıştırın: `CALL lake.system.rewrite_data_files(table => 'gold.kopru_saatlik_gunluk');` Kaç dosya birleşti? Neden?

## Sık Görülen Hatalar

| Görülen hata | Nedeni | Ne yapılır |
|---|---|---|
| Terminal sonuç vermeden yeni satırda bekliyor | Sorgunun sonunda noktalı virgül yok | `;` yazılır, Enter |
| `[PARSE_SYNTAX_ERROR] Syntax error at or near ...` | Yazım hatası ya da sorgunun bir satırı eksik kopyalandı | Sorgu bu dosyadan yeniden kopyalanır |
| `[TABLE_OR_VIEW_NOT_FOUND] The table or view ... cannot be found` | Tablo adı eksik ya da hazırlık çalışmadı | Ad `lake.` ile başlar; tablo yoksa komut terminalinde `bash oturumlar/06/hazirlik.sh` |
| `[TABLE_OR_VIEW_ALREADY_EXISTS]` | Tablo `CREATE TABLE` ile ikinci kez kuruldu | `CREATE OR REPLACE TABLE` |
| `Parser Error: syntax error at or near "."` ya da `at or near "spark"` | `SET spark...` ya da `source spark/...` DuckDB terminaline yazıldı | Komut Spark terminaline yazılır |
| `Catalog Error: Table with name "silver.kopru_hucre.files" does not exist` | `.files` tablosu Spark'ta okunur; sorgu DuckDB terminaline yazıldı | Sorgu Spark terminaline yazılır |
| `bash: syntax error near unexpected token` | Sorgu komut terminaline yazıldı | Önce Spark terminali açılır: `bash oturumlar/06/spark.sh` |
| `RESTException: Error occurred while processing POST request` | Lab kataloğu (Polaris) kapalı | Spark terminalinden `exit;` ile çıkılır ve `bash oturumlar/06/spark.sh` yeniden çalışır; betik kataloğu başlatır |
| Arayüz açılmıyor ya da PORTS'ta 4041 görünüyor | İkinci bir Spark terminali açık; ikincisi 4041'i kullanır | Fazla Spark terminali `exit;` ile kapatılır |
| `Terminated` ya da `Killed` | Codespace'in belleği doldu | Codespace github.com/codespaces sayfasından durdurulup yeniden açılır; hazırlık yeniden çalıştırılır |

## Kapanış

Bugünkü dosyalarınızı deponuza gönderin. Komut terminalinde, depo kökünde:

```
git add -A
git commit -m "Spark ile köprü tabloları"
git push
```

Oturumdan sonra Spark terminalini `exit;` ile kapatın ve Codespace'i github.com/codespaces sayfasından durdurun.
