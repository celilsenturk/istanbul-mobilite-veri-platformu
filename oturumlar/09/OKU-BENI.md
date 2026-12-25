# Oturum 9 | Çalışma Dosyası

Sekiz oturum boyunca zincirin adımlarını elle, sırayla çalıştırdık: veriyi indirdik, bronze'a yükledik, dbt ile silver'ı, Spark ile gold'u kurduk. Bugün bu adımları Apache Airflow 3 ile bir zincire bağlayacağız: zincir her gece kendiliğinden çalışacak, bir adım hata verirse duracak ve her çalıştırmanın kaydı arayüzde görünecek.

Bugünün hikayesi: köprü bakım ekibi, bakım çalışmalarını trafiğin az olduğu saatlere koymak için Oturum 6'da kurduğumuz köprü raporunu artık her sabah görmek istiyor. Rapor, trafik API'sinin önceki güne ait ölçümlerinden kurulur. API ölçümleri gece yarısından sonra, sayfa sayfa verir. Zincirin adımları bugüne kadar elle çalıştırıldı. Bir gece API'nin bir sayfası gelmedi; adımlar yine de çalıştı, rapor eksik kuruldu ve kimse fark etmedi. Bugün zinciri Airflow'a taşıyoruz.

Zincirin beş adımı:

| Adım | Ne yapar | Çalıştıran |
|---|---|---|
| indir | API'nin gecelik yanıtını sayfa sayfa `veri/trafik_gece` klasörüne indirir | `gece/indir.sh` |
| arsiv | Ham sayfaları `veri/arsiv` klasöründe tek bir sıkıştırılmış dosyada saklar | `gece/arsiv.sh` |
| bronze | Sayfalardaki kayıtları `lake.bronze.trafik_gece` tablosuna yazar | DuckDB, `gece/bronze.sql` |
| kalite | Bronze'daki satır sayısının API'nin bildirdiği toplamla aynı olduğunu sınar | DuckDB, `gece/kalite.sql` |
| silver | Her ölçümü tek satıra indiren `lake.silver.trafik_gece` tablosunu kurar | dbt, `gece/dbt` |

Köprü raporu (`lake.gold.kopru_rapor`) Spark'la kurulur ve son blokta zincire bağlanır.

Veri: trafik API'sinin köprü hücrelerine ait ölçümleri. Oturum 6'daki 26 hücre, 5-11 Şubat 2024 haftası. API'nin 6-12 Şubat gecelerine ait yanıtları `oturumlar/09/api` klasöründe kayıtlı. Yanıtlar Oturum 4'teki CKAN biçimini taşır; bir sayfada en çok 200 kayıt bulunur. Herkesin verisi aynıdır; sonuçlar herkeste aynı çıkar.

Uygulamayı bitiremezseniz: çözüm slaytından sonra eğitmen çözümü sohbete yapıştırır. Çözümü dosyaya yapıştırıp kaydedin ve sonraki uygulamaya geçin.

## İki Terminal Ve Airflow Arayüzü

| Nerede | Ne görünür | Ne yapılır |
|---|---|---|
| Komut terminali | Satırın sonunda `$` | `make`, `bash` ve `git` komutları yazılır |
| Airflow terminali | `HAZIR: Airflow arayüzü ...` satırı ve dakikada bir durum satırı | Komut yazılmaz; açık kaldıkça Airflow çalışır |
| Airflow arayüzü | Tarayıcıda ayrı bir sekme | DAG'lar tetiklenir, çalıştırmalar ve görev kayıtları izlenir |

- İkinci terminal, terminal panelinin sağ üstündeki `+` düğmesiyle açılır.
- DAG dosyaları VS Code'da düzenlenir ve kaydedilir (Ctrl+S). Airflow `dags` klasörünü 10 saniyede bir okur; kaydedilen değişiklik arayüze en geç 15 saniyede gelir. Beklemeden okutmak için DAG'ın sayfasında, yıldız ile çöp kutusu simgelerinin arasındaki belge simgesine basılır; üstüne gelince "Dag'ı Yeniden Ayrıştır" yazar.

## Hazırlık

Komut terminalinde, depo kökünde:

```
make oturum N=09
bash oturumlar/09/hazirlik.sh
```

Hazırlık dört adımda çalışır ve bir dakikadan kısa sürer:

- Lab servislerini sınar; kapalıysa başlatır.
- Köprü hücreleri tablosunu sınar: `lake.silver.kopru_hucre`, 26 satır. Tablo yoksa kurar.
- dbt'nin bağlantı dosyasını yazar ve dbt ile Spark'ın kataloğa bağlandığını sınar.
- Airflow'un veritabanını kurar: lab'ın PostgreSQL'inde `airflow` veritabanı.

Son iki satır şöyledir:

```
HAZIR: köprü hücreleri 26 satır, dbt ve Spark kataloğa bağlı, Airflow 3.4.0 veritabanı kuruldu
Sıradaki adım ikinci terminalde: bash oturumlar/09/airflow.sh
```

Son satırda `EKSİK` görürseniz o satırı sohbete kopyalayın.

Yeni klasörler: `oturumlar/09` bugünün betikleri ve API'nin kayıtlı yanıtları, `dags` DAG dosyaları, `gece` zincirin adımlarını çalıştıran dosyalar.

## Airflow'u Açmak

İkinci terminali açın ve Airflow'u başlatın:

```
bash oturumlar/09/airflow.sh
```

Airflow bir dakika içinde açılır ve terminal şu satırı yazar:

```
HAZIR: Airflow arayüzü https://<codespace-adı>-8080.app.github.dev/?lng=tr
```

- Bağlantıya Ctrl tuşu basılıyken tıklayın (Mac'te Cmd). Arayüz tarayıcıda yeni bir sekmede açılır. GitHub ilk açılışta bir uyarı sayfası gösterebilir; sayfadaki Continue düğmesine basılır.
- Bağlantının sonundaki `?lng=tr` arayüzü Türkçe açar. Arayüz İngilizce açılırsa adres satırındaki adresin sonuna `?lng=tr` eklenir.
- Airflow terminali açık kaldıkça Airflow çalışır ve her dakika bir durum satırı yazar. Bu terminale komut yazılmaz. Airflow'u kapatmak için bu terminalde Ctrl+C'ye basılır.

Arayüzün solundaki menüden Dag'ler sayfası açılır. Listede beş DAG görünür: dört uygulamanın DAG'ı (`u9_1_zincir`, `u9_2_zamanlama`, `u9_3_sayfalar`, `u9_4_kopru`) ve ödevin DAG'ı (`odev_toplu_gece`).

## Blok 1 | Zinciri DAG Olarak Yazmak

Amaç: gece zincirinin beş adımını sıralı görevlerden oluşan bir DAG olarak yazmak ve Airflow'da çalıştırmak.

- Orkestrasyon: birbirine bağlı işleri doğru sırayla ve doğru zamanda çalıştırmak, her çalıştırmanın sonucunu kaydetmek, bir adım hata verince sonraki adımları durdurmak. Cron bir komutu saati gelince başlatır; komutların sırasını ve sonucunu bilmez.
- Apache Airflow: Python'la yazılan iş akışlarını zamanlayan ve çalıştıran açık kaynak orkestratör. Airbnb'de 2014'te yazıldı; 2019'dan beri Apache Software Foundation'ın üst düzey projesi. Airflow 3 Nisan 2025'te çıktı; lab'daki sürüm 3.4.0.
- DAG (Directed Acyclic Graph, yönlü döngüsüz çizge): görevler ve aralarındaki sıra. Sıra ileri doğru akar, geri dönmez: bir görev kendinden önceki bir göreve bağlanamaz.
- Görev (task): DAG'ın bir adımı. Bugünkü görevlerin çoğu bir kabuk komutu çalıştırır.
- Operatör: görevin kalıbı. `BashOperator` bir kabuk komutu çalıştırır; `bash_command` komutu, `task_id` görevin arayüzdeki adını verir.
- Bağımlılık: `a >> b` yazılırsa b, a başarıyla bittikten sonra başlar. `a >> [b, c]` yazılırsa a bitince b ve c birlikte başlar. Bağımlılığı olmayan görevler aynı anda başlar.
- Task SDK: Airflow 3'te DAG yazmanın arayüzü. DAG dosyaları `from airflow.sdk import ...` ile başlar.

Airflow'un parçaları:

| Parça | Görevi |
|---|---|
| DAG işleyici (dag-processor) | `dags` klasöründeki dosyaları okur, DAG'ları veritabanına yazar |
| Zamanlayıcı (scheduler) | Zamanı gelen çalıştırmayı açar, sırası gelen görevi yürütücüye verir |
| Yürütücü (executor) | Görevi çalıştırır. Lab'da yerel yürütücü (LocalExecutor): görevler bu makinede çalışır |
| API sunucusu (api-server) | Arayüzü sunar; görevler durumlarını ona bildirir. Airflow 3'te görevler veritabanına doğrudan bağlanmaz |
| Tetikleyici (triggerer) | Uzun süre bir şeyi bekleyen görevleri izler; bugün kullanılmıyor |
| Meta veritabanı | DAG'ların, çalıştırmaların ve görevlerin durumu. Lab'da PostgreSQL'deki `airflow` veritabanı |

DAG dosyası bir Python dosyasıdır ama işi kendisi yapmaz: işi tarif eder. Dosya on saniyede bir okunduğu için dosyanın üst seviyesinde veri okunmaz, ağır bir iş yapılmaz; iş görevlerin içinde yapılır.

**Uygulama 1: Zinciri DAG Olarak Yazmak (15 Dakika)**

Dosya: `dags/u9_1_zincir.py`. Dosyada beş görev tanımlı; aralarındaki sıra yazılmamış.

- `GECE = "2024-02-06"`: bu uygulamada yalnızca 6 Şubat gecesi çalışır. O gece API, 5 Şubat'ın ölçümlerini verir.
- `schedule=None`: DAG'ın zamanlaması yok; yalnızca elle tetiklenir.
- `default_args={"cwd": KOK}`: bütün görevlerin ortak ayarı. Komutlar deponun kökünde çalışır.
- Beş görevin her biri bir komut çalıştırır. `f"bash gece/indir.sh {GECE}"` bir Python f-dizesidir: `{GECE}` yerine `2024-02-06` yazılır.

Adımlar:

- Önce hangi görevin hangisini beklemesi gerektiğine karar verin: `arsiv` ve `bronze` indirilen sayfaları kullanır, `kalite` bronze'u okur, `silver` yalnızca `kalite` onaylarsa kurulur. Birbirini beklemesi gerekmeyen görevler aynı anda başlamalı.
- ① yorumunun altına `indir`'in ardından başlayacak görevleri, ② yorumunun altına `bronze`'un ardından çalışacak görevleri yazın.
- Yazdığınız satırlar yorum satırlarıyla aynı girintide, dört boşlukla başlar. Dosyayı kaydedin (Ctrl+S).
- Arayüzde `u9_1_zincir` DAG'ını açın. Soldaki panelin üstündeki Grafik düğmesi görevleri oklarla gösterir. Oklar görünmüyorsa 15 saniye bekleyin ya da "Dag'ı Yeniden Ayrıştır" düğmesine basın.
- Sağ üstteki Tetikle düğmesine basın. Açılan pencerede Tek Çalıştırma seçili gelir; penceredeki Tetikle düğmesine basın.
- Izgara görünümünde görevler sırayla yeşile döner. Çalıştırma 20 saniye kadar sürer.
- `kalite` görevinin karesine tıklayın; Günlükler sekmesinde kalite satırı görünür:

```
kalite: 2024-02-06 gecesi, API 589 kayıt bildirdi, bronze'da 589 satır var. TAMAM
```

Sohbete: kalite satırındaki iki sayı.

İleri görev: çalıştırmanın Görev Örnekleri listesinde `arsiv` ve `bronze` görevlerinin başlangıç saatlerine bakın. İkisi aynı anda mı başladı?

## Blok 2 | Her Gece 03.10: Zamanlama Ve Geriye Dönük Çalıştırma

Amaç: zinciri her gece 03.10'da kendiliğinden çalışır hale getirmek ve geçmiş haftanın yedi gecesini birer kez çalıştırmak.

- Zamanlama: `schedule` DAG'ın ne zaman çalışacağını söyler. Cron ifadesi beş alandan oluşur: dakika, saat, ayın günü, ay, haftanın günü. `*` her değer demektir. `"45 2 * * *"` her gün 02.45, `"0 * * * *"` her saat başı, `"30 6 * * 1-5"` hafta içi her gün 06.30. İfade DAG'ın saat diliminde okunur: bugünkü DAG'larda İstanbul saati.
- Çalıştırma (DAG run): DAG'ın bir kez çalışması. Zamanlanmış her çalıştırmanın bir mantıksal tarihi (logical date) vardır: 6 Şubat 03.10 çalıştırmasının mantıksal tarihi 2024-02-06 03:10.
- Jinja şablonu: çift süslü parantez içindeki ifade. Airflow görevi çalıştırmadan hemen önce ifadenin yerine değerini yazar. `{{ ds }}` mantıksal tarihi `YYYY-AA-GG` biçiminde verir. Komutun doldurulmuş hali görevin İşlenmiş Şablonlar sekmesinde görünür.
- Dosyada iki doldurma üst üste çalışır: `GECE = "{{ ds }}"` yazılınca Python f-dizesi komuta `{{ ds }}` metnini koyar; Airflow görevi çalıştırırken bu metnin yerine gecenin tarihini yazar.
- Airflow tarihleri UTC olarak saklar ve `{{ ds }}` UTC tarihini verir. İstanbul UTC+3'tedir: 03.10, UTC'de 00.10'dur ve tarih aynı kalır. Zincir 01.10'da çalışsaydı `{{ ds }}` bir önceki günü verirdi.
- `start_date` ve `end_date`: zincirin ilk ve son gecesi. API'nin kaydı 12 Şubat'ta biter.
- `catchup=False`: DAG açıldığında başlangıçtan bugüne kadar kaçırılan geceler kendiliğinden çalıştırılmaz. `True` olsaydı Airflow aradaki her gece için bir çalıştırma açardı.
- `max_active_runs=1`: aynı anda en çok bir gece çalışır; geceler sırayla işlenir.
- İdempotent görev: aynı girdiyle kaç kez çalışırsa çalışsın aynı sonucu bırakan görev. Bronze önce gecenin satırlarını siler, sonra yeniden yazar; görev kaydı bunu `önce silinen ... satır, yazılan ... satır` diye yazar. Silver tabloyu her seferinde bronze'un bütününden baştan kurar. Yeniden deneme ve geriye dönük çalıştırma görevleri ikinci kez çalıştırır; görevler idempotent olmazsa satırlar ikiye katlanır.
- Geriye dönük çalıştırma (backfill): geçmiş bir tarih aralığının çalıştırmalarını açmak. Aralık iki ucuyla birlikte sayılır.
- Yeniden deneme: `retries=2` hata veren görevin en çok iki kez daha denenmesini, `retry_delay` denemeler arasındaki beklemeyi söyler. `kalite` görevi yeniden denenmez (`retries=0`): veri hatası yeniden denemeyle düzelmez. Ayrıntısı üçüncü blokta.

**Uygulama 2: Her Gece 03.10 (15 Dakika)**

Dosya: `dags/u9_2_zamanlama.py`. Zincir Uygulama 1'in zinciri; görevlerin sırası yazılmış. Dosyada iki boşluk var.

- ① `schedule=None` satırına zinciri her gece 03.10'da çalıştıran cron ifadesini yazın. İfade tırnak içinde yazılır.
- ② `GECE = "2024-02-06"` satırındaki sabit tarihi çalıştırmanın mantıksal tarihini veren şablonla değiştirin. Şablon da tırnak içinde yazılır. Dosyayı kaydedin.
- Arayüzde `u9_2_zamanlama` DAG'ını açın. Üstteki bilgilerde Zamanlama alanı cron ifadesini gösterir.
- Tetikle düğmesine basın ve Geriye Dönük Çalıştırma'yı seçin. Başlangıç kutusuna tıklayın ve açılan pencerenin Date kutusuna `2024/02/06` yazın; Time kutusu kendiliğinden `00:00` olur. Bitiş kutusuna tıklayın ve Date kutusuna `2024/02/12` yazın; bitişin saati kendiliğinden `23:59` olur. Saat kutularına bir şey yazılmaz. Kutuların altında `7 çalıştırma tetiklenecek.` yazar.
- Yeniden İşleme Davranışı: Eksik Dag Çalıştırmaları. Maksimum Aktif Çalıştırma: 1. Formdaki "Geriye Dönük Çalıştır" kutusu boş kalır: işaretlenirse geceler sondan başa çalışır. Pencerenin sağ altındaki Geriye Dönük Çalıştır düğmesine basın.
- Izgara görünümünde geceler sırayla çalışır; yedi gece üç dakika kadar sürer.
  - 9 Şubat gecesinde `indir` görevi bir kez Yeniden Denenecek durumuna geçer, 15 saniye sonra yeniden çalışır ve yeşile döner.
  - 12 Şubat gecesi kırmızı biter: API o gece 4. sayfayı vermiyor. `indir` üç denemede de başarısız olur; sonraki görevler Yukarı Akış Başarısız durumunda kalır. Bu geceyi üçüncü blokta düzelteceğiz.
- Aynı geceyi ikinci kez çalıştırın: Izgara'da 8 Şubat sütununun üstündeki çubuğa tıklayın. Sağ üstteki Temizle düğmesine basın. Düğmenin üzerinde yazı yok, dönen ok simgesi var; üstüne gelince "Temizlemek için shift+c tuşuna basın" yazar. Açılan pencerede Mevcut görevleri temizle seçili gelir. Onayla düğmesine basın. Gece baştan çalışır.
- `bronze` görevinin karesine tıklayın. Görev Denemeleri'nde 2'yi seçin; kayıt şu satırı yazar:

```
bronze: 2024-02-08 gecesi, önce silinen 672 satır, yazılan 672 satır; tabloda 6 gece, 3956 satır
```

Sohbete: 8 Şubat'ın bronze satırındaki iki sayı ve 12 Şubat'ı durduran hata.

İleri görev: 9 Şubat gecesinin `indir` görevinde iki deneme var. İki denemenin kaydını karşılaştırın: birinci deneme hangi sayfada durdu, ikinci denemede kaç sayfa indi? `indir` görevinin İşlenmiş Şablonlar sekmesinde `{{ ds }}` yerine hangi tarih yazılmış?

## Blok 3 | Değişen Sayfa Sayısı Ve Hatalar

Amaç: her sayfayı ayrı bir görevin indirdiği dinamik bir zincir yazmak. Geçici hatayı yeniden deneme düzeltir; kalıcı bir arızadan sonra gece temizlenip tamamlanır.

Görevin durumları:

| Durum | Anlamı |
|---|---|
| Kuyrukta | Görev çalışmaya hazır, yürütücüyü bekliyor |
| Çalışıyor | Komut çalışıyor |
| Başarılı | Komut sıfır kodla bitti |
| Başarısız | Komut hata verdi ve deneme hakkı kalmadı |
| Yeniden Denenecek | Komut hata verdi; `retry_delay` kadar beklendikten sonra görev yeniden çalışacak |
| Yukarı Akış Başarısız | Kendinden önceki bir görev başarısız oldu; görev hiç çalışmadı |

- Geçici hata: ağ kesintisi, zaman aşımı, API'nin 503 yanıtı. Yeniden deneme düzeltir.
- Veri hatası: kalitenin yakaladığı eksik ya da hatalı veri. Aynı veriyle yeniden denemek aynı sonucu verir; `kalite` bu yüzden yeniden denenmez.
- Kalıcı arıza: API saatlerce kapalı. Denemeler biter, görev başarısız olur ve zincir durur; eksik rapor kurulmaz. Arıza geçince görev temizlenir.
- Temizlemek (clear): görevin durumunu silmek. Zamanlayıcı temizlenen görevi yeniden çalıştırır. Çalıştırmanın Temizle penceresinde "Sadece başarısız görevleri temizle" seçilirse yalnızca başarısız olan ve onun yüzünden çalışmayan görevler yeniden çalışır; başarılı görevlere dokunulmaz.
- Bir görevi "başarılı" olarak işaretlemek zinciri ilerletir ama veriyi düzeltmez. Eksik sayfayla devam eden zinciri `kalite` görevi durdurur.

Dinamik görevler:

- Sayfa sayısı geceden geceye değişiyor: 6 Şubat gecesi 3 sayfa, sonraki geceler 4 sayfa. Her sayfayı ayrı bir görev indirirse görev sayısı da geceye göre değişir.
- `expand`: bir görevi bir listenin her öğesi için bir kez çalıştırır. Liste, DAG çalışırken başka bir görevden gelir. Bu görevlere haritalanmış görev örnekleri denir. Izgara'da `sayfa_indir [ ]` diye görünür; Grafik'te köşeli parantezin içinde seçili gecenin örnek sayısı yazar, örneğin `sayfa_indir [4]`. Görev açılınca her örneğin harita indeksi ve durumu listelenir. Harita indeksi 0'dan sayar: 3. sayfanın örneği 2 numaralıdır.
- `@task`: bir Python fonksiyonunu göreve çevirir. Fonksiyonun döndürdüğü değer sonraki göreve geçer; görevler arasında geçen bu küçük veriye XCom denir.
- `@task.bash`: fonksiyonun döndürdüğü komutu çalıştırır.
- Python fonksiyonunun içinde tarih Jinja'yla değil, `ds` parametresiyle gelir: Airflow fonksiyonu çalıştırırken `ds`'yi doldurur.

**Uygulama 3: Sayfa Sayfa İndirme (15 Dakika)**

Dosya: `dags/u9_3_sayfalar.py`. Zincir Uygulama 2'nin çözümü; tek fark indirmede. Dosyada iki fonksiyon tanımlı:

- `sayfalar`: gecenin ilk sayfasındaki `total` (toplam kayıt) ve `limit` (sayfa sınırı) alanlarından sayfa listesini çıkarır. 674 kayıt ve 200'lük sayfalar: `[1, 2, 3, 4]`.
- `sayfa_indir`: tek bir sayfayı indiren komutu döndürür: `bash gece/indir.sh 2024-02-09 3`.
- `silver` görevinde `outlets=[SILVER]` satırı var; dördüncü blokta kullanılacak.

Adımlar:

- ① satırındaki `BashOperator(...)` yerine, `sayfa_indir` görevini `sayfalar()` listesinin her sayfası için çalıştıran ifadeyi yazın. Dosyayı kaydedin.
- Grafik görünümü: `sayfalar`, `sayfa_indir [0]`, ardından `arsiv` ve `bronze`, `kalite`, `silver`. Henüz çalıştırma olmadığı için köşeli parantezde 0 yazar.
- Tetikle, Geriye Dönük Çalıştırma: Başlangıç `2024/02/09`, Bitiş `2024/02/12`; saatler kendiliğinden gelir. Kutuların altında `4 çalıştırma tetiklenecek.` yazar. Sağ alttaki Geriye Dönük Çalıştır düğmesine basın. Dört gece iki dakika kadar sürer.
- 9 Şubat gecesinde `sayfa_indir` karesine tıklayın. Görev Örnekleri listesinde yalnızca 2 numaralı örneğin deneme sayısı 2'dir; öteki sayfalar ilk denemede iner.
- 12 Şubat gecesinde 3 numaralı örnek (4. sayfa) üç denemede de başarısız olur. `arsiv`, `bronze`, `kalite` ve `silver` Yukarı Akış Başarısız durumunda kalır.
- API'nin düzeldiğini varsayalım: 12 Şubat sütununun çubuğuna tıklayın, Temizle düğmesine basın ve Sadece başarısız görevleri temizle'yi seçin. Etkilenen Görevler listesinde beş görev görünür. Onayla düğmesine basın; gece yeşil biter.

Sohbete: 12 Şubat gecesi temizlendikten sonra kaç sayfa yeniden indi?

İleri görev: Uygulama 2'nin 12 Şubat gecesini de Sadece başarısız görevleri temizle ile temizleyin. `indir` görevinin dördüncü denemesinde kaç sayfa indi? Uygulama 3'teki sayıdan neden farklı?

## Blok 4 | Tek Zincir: Varlıklar, Spark Ve Diğer Orkestratörler

Amaç: köprü raporunu silver güncellenince kendiliğinden kurulan ikinci bir DAG'a bağlamak ve Airflow'un orkestratörler arasındaki yerini görmek.

- Varlık (asset): Airflow'un izlediği bir veri, örneğin bir tablo. Adıyla tanımlanır: `Asset("lake.silver.trafik_gece")`.
- Üretici görev: `outlets=[SILVER]` yazılan görev başarıyla bitince Airflow varlığın güncellendiğini kaydeder. Bu kayda varlık etkinliği denir.
- Veriye bağlı zamanlama: `schedule=[SILVER]` yazılan DAG, varlığın her etkinliğinde bir kez çalışır. Saat beklemez; silver hangi gece, hangi saatte güncellenirse rapor o zaman kurulur.
- Varlığın tetiklediği çalıştırmanın mantıksal tarihi yoktur; tüketici DAG `{{ ds }}` kullanmaz. Köprü raporu silver'ın bütününden kurulur.
- dbt ve Spark adımları bugün `BashOperator` ile, komut satırından çalıştı. Başka yollar da var:
  - Astronomer Cosmos, dbt projesindeki her modeli ayrı bir Airflow görevine çevirir.
  - apache-spark sağlayıcısının operatörleri Spark işini Airflow'un bağlantı ayarlarıyla gönderir.
  - OpenLineage, hangi görevin hangi tabloyu okuyup yazdığını kaydeder.
  - apache-spark ve OpenLineage sağlayıcıları lab'daki Airflow'da kurulu.

**Uygulama 4: Köprü Raporu Veriye Bağlı (10 Dakika)**

Dosya: `dags/u9_4_kopru.py`. DAG'ın tek görevi var: `kopru`, `gece/kopru.sql` dosyasını Spark'ta çalıştırır. Dosya `lake.gold.kopru_rapor` tablosunu silver'dan baştan kurar ve son gün için her köprünün en yoğun saatini yazar.

- ① `schedule=None` satırını, DAG'ın SILVER varlığı güncellenince çalışacağı biçimde değiştirin. Dosyayı kaydedin.
- Arayüzün solundaki menüden Varlıklar sayfasını açın. `lake.silver.trafik_gece` satırında Üreten görevler sütunu 1 görev, Planlanan Dag'ler sütunu 1 Dag gösterir.
- `u9_3_sayfalar` DAG'ında 10 Şubat sütununun çubuğuna tıklayın. Temizle, Mevcut görevleri temizle, Onayla. Gece baştan çalışır.
- `silver` bittiğinde `u9_4_kopru` DAG'ında yeni bir çalıştırma açılır. `kopru` görevi Spark'ı açar ve bir dakikadan kısa sürer.
- `kopru` görevinin Günlükler sekmesinde son günün tablosu görünür: her köprünün en yoğun saati, ortalama araç sayısı ve ortalama hız.

`u9_3_sayfalar` DAG'ında 10 Şubat çalıştırması yoksa: Tetikle, Geriye Dönük Çalıştırma, Başlangıç `2024/02/10`, Bitiş `2024/02/10`.

Sohbete: son günün en yoğun köprüsü ve saati.

İleri görev: Uygulama 2'nin bir gecesini temizleseydiniz köprü raporu yeniden kurulur muydu? `dags/u9_2_zamanlama.py` dosyasında `silver` görevinin satırına bakın.

Orkestratörler:

| Araç | Yaklaşımı |
|---|---|
| Apache Airflow | Python'la yazılan DAG'lar; en yaygın açık kaynak orkestratör, geniş sağlayıcı ekosistemi |
| Dagster | Varlık merkezli: akış tablolar ve modellerle tanımlanır; dbt ile sıkı çalışır |
| Prefect | Python fonksiyonlarını dekoratörlerle akışa çevirir; dinamik akışlar |
| Kestra | Akışlar YAML ile tanımlanır; olaylarla tetiklenir |
| Yönetilen Airflow | Amazon MWAA, Google Cloud Managed Service for Apache Airflow (eski adı Cloud Composer), Astronomer Astro: sunucuları sağlayıcı işletir |
| Platform içi | Databricks Lakeflow Jobs: Databricks'teki işler aynı platformun içinde sıralanır |

AI ile DAG yazarken:

- AI asistanları Airflow 2'nin alışkanlıklarıyla yazabilir: `schedule_interval`, `execution_date`, `days_ago`. Bu adlar Airflow 3'te kaldırıldı; DAG okunamaz ya da görev çalışırken hata verir.
- Prompta sürüm yazılır: Airflow 3.4, Task SDK (`from airflow.sdk import ...`), `BashOperator` için `airflow.providers.standard.operators.bash`.
- AI'nın yazdığı DAG `dags` klasörüne konur ve Airflow'un okuyup okumadığına bakılır. Okunamayan dosya arayüzde Dag İçe Aktarma Hataları olarak görünür.
- Denetim listesi: sabit bir `start_date`, `catchup`, idempotent görevler, yeniden deneme ayarları, dosyanın üst seviyesinde ağır iş olmaması.

Prompt kütüphanesindeki promptlar AI asistanına verilmek için yazıldı.

## Sık Görülen Hatalar

| Görülen | Nedeni | Ne yapılır |
|---|---|---|
| Arayüzde kırmızı ünlem ya da Dag İçe Aktarma Hataları | DAG dosyasında Python hatası | Mesajın son satırı hatayı ve satırı söyler; dosya düzeltilip kaydedilir |
| `IndentationError` | Satırın girintisi bloğun girintisinden farklı | `with` bloğundaki satırlar dört boşlukla başlar |
| `NameError: name '...' is not defined` | Adı yanlış yazılmış görev ya da değişken | Görevin değişken adı kontrol edilir: `indir`, `arsiv`, `bronze`, `kalite`, `silver` |
| Değişiklik arayüzde görünmüyor | Dosya kaydedilmedi ya da henüz okunmadı | Ctrl+S; 15 saniye beklenir ya da Dag'ı Yeniden Ayrıştır |
| Geriye Dönük Çalıştırma seçilemiyor | DAG'ın zamanlaması yok | `schedule` satırı kaydedildikten sonra pencere yeniden açılır |
| `6 çalıştırma tetiklenecek` | Bitiş saati 03.10'dan önce | Bitişin saat kutusunda Ctrl+A (Mac'te Cmd+A), ardından `23:59` yazılır |
| Saat kutusunun altında `Yanlış saat formatı.` | Saat, kutudaki saatin yanına yazıldı | Saat kutusunda Ctrl+A (Mac'te Cmd+A), ardından başlangıçta `00:00`, bitişte `23:59` yazılır |
| indir: `HATA: API'de '...' gecesi yok` | Gecenin tarihi yanlış geldi: şablon hatalı ya da DAG Tek Çalıştırma ile bugünün tarihiyle tetiklendi | ② satırındaki şablon kontrol edilir: `"{{ ds }}"`; geceler geriye dönük çalıştırmayla açılır |
| Arayüz açılmıyor | Airflow terminali kapandı ya da Airflow henüz açılmadı | Airflow terminalinde `HAZIR` satırı beklenir; terminal kapandıysa `bash oturumlar/09/airflow.sh` |
| `Terminated` ya da `Killed` | Codespace'in 8 GB belleği doldu | Fazladan açılan terminaller kapatılır; Airflow terminalinde Ctrl+C, sonra `bash oturumlar/09/airflow.sh` |

Baştan almak için: Airflow terminalinde Ctrl+C ile Airflow kapatılır, komut terminalinde `bash oturumlar/09/hazirlik.sh sifirla` çalışır. Komut oturumun tablolarını, indirilen sayfaları ve Airflow'un geçmişini siler; DAG dosyalarına dokunmaz. Sonra Airflow terminalinde Airflow yeniden açılır.

## Ödev

Eğitimin son ödevi: toplu ulaşımın gece zinciri. Dosya: `dags/odev_toplu_gece.py`. Açık veri portalı önceki günün yolculuklarını her gece yayımlıyor: her ulaşım türü (raylı, karayolu, deniz) için ayrı bir dosya ve gecenin dosyalarını sayan bir liste. DAG'ı bugünün dört uygulamasının kalıplarıyla yazacaksınız. DAG her gece 03.30'da çalışır ve dosyaları türe göre ayrı görevlerle indirir. Bronze, kalite ve silver adımları sırayla çalışır; silver bir varlık olarak bildirilir. Sonra 6-12 Şubat haftasını geriye dönük çalıştıracak ve üç soruluk notu yazacaksınız.

Son teslim Oturum 10 başlamadan önce. Adımlar ödev belgesinde. Kontrol, Airflow açıkken komut terminalinde:

```
make odev-kontrol N=09
```

Kanıt kodu ve deponuzun adresi Airtable'a yüklenir; form bir kez gönderilir.

## Kapanış

Airflow terminalinde Ctrl+C'ye basın; terminal `Airflow kapandı.` yazar. Komut terminalinde bugünkü dosyalarınızı deponuza gönderin:

```
git add -A
git commit -m "Airflow ile gece zinciri"
git push
```

Son olarak Codespace'i durdurun: github.com/codespaces sayfasında Codespace'in yanındaki `...` menüsünden "Stop codespace".

Ödevde Airflow yeniden açılır: komut terminalinde `bash oturumlar/09/hazirlik.sh`, ikinci terminalde `bash oturumlar/09/airflow.sh`. Hazırlığı ikinci kez çalıştırmak zarar vermez: tablolara ve Airflow'un geçmişine dokunmaz.
