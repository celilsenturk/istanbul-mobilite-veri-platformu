.pager off
-- Oturum 4 | Uygulama 3: geç gelen kayıtları MERGE ile yüklemek
-- 1. ① numaralı yorumun altına MERGE ifadesini yazın. Kalıp Blok 3 örneklerinin 3. ve 5. örneğinde.
-- 2. Dosyayı kaydedin: Ctrl+S
-- 3. DuckDB'de iki kez çalıştırın: .read oturumlar/04/u4_3_merge.sql
-- Sonuç tablonun satır, anahtar, araç ve snapshot sayısını ve kaynak dosyayla farkını gösterir. İkinci çalıştırmanın
-- satırını sohbete yazın.
-- Son satır yazdığınız MERGE'ün anahtarını sınar ve TAMAM yazmalı. EKSİK yazıyorsa satırdaki açıklamaya göre düzeltin.
-- Tablo bozulursa DuckDB'de DROP TABLE lake.silver.trafik; yazın ve dosyayı yeniden çalıştırın.

-- Adım 1: tipli görünüm. Kaynakta 1 Şubat'ın iki çekimi birlikte durur.
CREATE OR REPLACE VIEW trafik_api AS
SELECT r.DATE_TIME::TIMESTAMP AS DATE_TIME,
       r.GEOHASH,
       r.LATITUDE::DOUBLE AS LATITUDE,
       r.LONGITUDE::DOUBLE AS LONGITUDE,
       r.MINIMUM_SPEED::BIGINT AS MINIMUM_SPEED,
       r.MAXIMUM_SPEED::BIGINT AS MAXIMUM_SPEED,
       r.AVERAGE_SPEED::BIGINT AS AVERAGE_SPEED,
       r.NUMBER_OF_VEHICLES::BIGINT AS NUMBER_OF_VEHICLES,
       parse_filename(filename) AS _kaynak_dosya,
       strptime(left(parse_filename(filename), 16), '%Y-%m-%dT%H-%M') AS _cekim_zamani
FROM (SELECT unnest(result.records) AS r, filename
      FROM read_json('veri/api/trafik_1_subat/*.json', filename = true));

-- Adım 2: silver trafik tablosu. Tablo yoksa kurulur, varsa olduğu gibi kalır.
CREATE TABLE IF NOT EXISTS lake.silver.trafik (
    DATE_TIME TIMESTAMP,
    GEOHASH VARCHAR,
    LATITUDE DOUBLE,
    LONGITUDE DOUBLE,
    MINIMUM_SPEED BIGINT,
    MAXIMUM_SPEED BIGINT,
    AVERAGE_SPEED BIGINT,
    NUMBER_OF_VEHICLES BIGINT,
    _kaynak_dosya VARCHAR,
    _cekim_zamani TIMESTAMP)
PARTITIONED BY (month(DATE_TIME));

-- Adım 3: MERGE
-- ① MERGE ifadesini yazın.
--   - Kaynak trafik_api görünümü, hedef lake.silver.trafik tablosu.
--   - Kaynakta aynı ölçüm iki çekimle gelir. USING içindeki sorgu her ölçümü tek satıra indirir; en son çekim kazanır.
--   - Anahtar DATE_TIME ve GEOHASH.
--   - Eşleşen satır yalnızca daha yeni bir çekimle güncellenir; eşleşmeyen satır eklenir.



-- Adım 4: kontrol. Blok 3 örneklerindeki makro; bu dosya da tanımlar.
CREATE OR REPLACE MACRO yukleme_kontrol(tablo) AS TABLE
WITH t AS (SELECT DATE_TIME, LATITUDE, LONGITUDE, GEOHASH, MINIMUM_SPEED, MAXIMUM_SPEED, AVERAGE_SPEED,
                  NUMBER_OF_VEHICLES
           FROM query_table(tablo)
           WHERE DATE_TIME >= TIMESTAMP '2024-02-01' AND DATE_TIME < TIMESTAMP '2024-02-02'),
     c AS (SELECT * FROM read_csv('veri/trafik_2024_02.csv.gz')
           WHERE DATE_TIME < TIMESTAMP '2024-02-02')
SELECT (SELECT count(*) FROM t) AS satir,
       (SELECT count(DISTINCT (DATE_TIME, GEOHASH)) FROM t) AS anahtar,
       (SELECT sum(NUMBER_OF_VEHICLES) FROM t) AS arac,
       (SELECT count(*) FROM iceberg_snapshots(tablo)) AS snapshot,
       (SELECT count(*) FROM (FROM c EXCEPT FROM t)) AS eksik,
       (SELECT count(*) FROM (FROM t EXCEPT FROM c)) AS fazla;

FROM yukleme_kontrol('lake.silver.trafik');

-- Adım 5: anahtar kontrolü. Dosya kendi metnini okur ve yazdığınız MERGE'e bakar: ON satırı ve tekilleştirme
-- DATE_TIME ile GEOHASH'i birlikte taşımalı. ON satırında GEOHASH eksikse sayılar bugünkü veride yine doğru görünür;
-- hata, geç saatler ayrı bir çalıştırmada geldiğinde ortaya çıkar.
WITH dosya AS (
    SELECT regexp_replace(content, '--[^\n]*', '', 'g') AS metin
    FROM read_text('oturumlar/04/u4_3_merge.sql')),
bolge AS (
    SELECT split_part(lower(metin), 'create or replace macro yukleme_kontrol', 1) AS b
    FROM dosya),
parca AS (
    SELECT regexp_extract(b, '(?s)merge\s+into\s+lake\.silver\.trafik\b(.*?)\bwhen\b', 1) AS bas,
           coalesce(nullif(regexp_extract(b, '(?s)partition\s+by(.*?)order\s+by', 1), ''),
                    regexp_extract(b, '(?s)distinct\s+on\s*\((.*?)\)', 1)) AS tekil
    FROM bolge),
on_parca AS (
    SELECT bas, tekil, regexp_extract(bas, '(?s).*\bon\b(.*)$', 1) AS on_satiri
    FROM parca)
SELECT CASE
         WHEN bas = '' THEN 'EKSİK: dosyada lake.silver.trafik tablosuna MERGE yok'
         WHEN NOT (on_satiri LIKE '%date_time%' AND on_satiri LIKE '%geohash%')
           THEN 'EKSİK: ON satırında DATE_TIME ve GEOHASH birlikte olmalı: ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH'
         WHEN tekil = ''
           THEN 'EKSİK: MERGE''ün kaynağı tekilleştirilmemiş; kalıp Blok 3 örneklerinin 5. örneğinde'
         WHEN NOT (tekil LIKE '%date_time%' AND tekil LIKE '%geohash%')
           THEN 'EKSİK: tekilleştirmede DATE_TIME ve GEOHASH birlikte olmalı: PARTITION BY DATE_TIME, GEOHASH'
         ELSE 'TAMAM: ON satırında ve tekilleştirmede DATE_TIME ve GEOHASH birlikte var'
       END AS anahtar_kontrolu
FROM on_parca;

-- İleri görev: kazanan satırlar hangi dosyadan geldi? lake.silver.trafik tablosunda _kaynak_dosya kolonuna göre satır
-- sayısını veren sorguyu yazın.
