.pager off
-- Oturum 4 | Uygulama 2: kayıtlı API yanıtlarından tipli görünüm
-- 1. ① numaralı yorumun altına altı satır yazın: kalan altı alanın tip dönüşümü.
-- 2. ② numaralı yorumun altına çekim zamanına göre kayıt sayısını veren sorguyu yazın.
-- 3. Dosyayı kaydedin (Ctrl+S) ve DuckDB'de çalıştırın: .read oturumlar/04/u4_2_api_gorunumu.sql
-- Sonuç iki çekimin kayıt sayısını ve ilk çekimin son saatlerdeki eksiklerini gösterir. İki çekimin kayıt sayısını ve
-- 21:00-23:00 arasındaki eksik ölçümlerin toplamını sohbete yazın.

-- Adım 1: tipli görünüm. Her kayıt bir satır olur; değerler metinden doğru tipe çevrilir.
CREATE OR REPLACE VIEW trafik_api AS
SELECT r.DATE_TIME::TIMESTAMP AS DATE_TIME,
       r.GEOHASH,
       -- ① Kalan altı alanın tip dönüşümünü yazın.
       --   LATITUDE ve LONGITUDE DOUBLE; MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED ve NUMBER_OF_VEHICLES BIGINT olur.
       --   Her satır aynı kalıpta yazılır: r.ALAN::TIP AS ALAN,

       parse_filename(filename) AS _kaynak_dosya,
       -- Çekim zamanı dosya adının ilk 16 karakterinden okunur: 2024-02-02T01-10, 2 Şubat 01:10 olur.
       strptime(left(parse_filename(filename), 16), '%Y-%m-%dT%H-%M') AS _cekim_zamani
FROM (SELECT unnest(result.records) AS r, filename
      FROM read_json('veri/api/trafik_1_subat/*.json', filename = true));

-- Adım 2: görünümün kolonları ve tipleri
DESCRIBE trafik_api;

-- Adım 3: çekim başına kayıt sayısı
-- ② Çekim zamanına göre kayıt sayısını veren sorguyu yazın.
--   trafik_api görünümünden _cekim_zamani ve count(*): SELECT ... GROUP BY ...


-- Adım 4: ilk çekimin son saatleri kaynak dosyayla karşılaştırılır
SELECT c.saat, c.kaynak, a.ilk_cekim, c.kaynak - a.ilk_cekim AS eksik
FROM (SELECT hour(DATE_TIME) AS saat, count(*) AS kaynak
      FROM read_csv('veri/trafik_2024_02.csv.gz')
      WHERE DATE_TIME < TIMESTAMP '2024-02-02'
      GROUP BY ALL) AS c
JOIN (SELECT hour(DATE_TIME) AS saat, count(*) AS ilk_cekim
      FROM trafik_api
      WHERE _cekim_zamani = TIMESTAMP '2024-02-02 01:10'
      GROUP BY ALL) AS a
  USING (saat)
WHERE c.saat >= 19
ORDER BY c.saat;

-- İleri görev: ilk çekim 21:00-23:00 arasında kaç aracı eksik saydı? İkinci çekimin araç toplamından ilk çekiminkini
-- çıkaran sorguyu yazın. sum(...) FILTER (WHERE ...) toplamı yalnızca koşulu sağlayan satırlarla alır.
