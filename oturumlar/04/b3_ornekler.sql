.pager off
-- Oturum 4 | Blok 3 örnekleri: geç gelen kayıtlar ve MERGE
-- DuckDB'de çalışır: .read oturumlar/04/b3_ornekler.sql
-- Örnekler deneme tablosuyla çalışır: lake.silver.trafik_deneme. Uygulamanın tablosuna dokunulmaz.

-- Tipli görünüm: Uygulama 2'nin görünümü. Kaynakta 1 Şubat'ın iki çekimi birlikte durur.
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

-- Kontrol makrosu: FROM yukleme_kontrol('tablo'); bir satır yazar.
-- satir: tablodaki satır; anahtar: farklı (DATE_TIME, GEOHASH) sayısı; arac: araç toplamı; snapshot: tablonun snapshot sayısı;
-- eksik: kaynak dosyada olup tabloda birebir bulunmayan 1 Şubat satırı; fazla: tabloda olup kaynak dosyada birebir bulunmayan satır.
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

-- Örnek 1: ilk çekim deneme tablosuna yazılır
DROP TABLE IF EXISTS lake.silver.trafik_deneme;
CREATE TABLE lake.silver.trafik_deneme AS
SELECT * FROM trafik_api
WHERE _cekim_zamani = TIMESTAMP '2024-02-02 01:10';

FROM yukleme_kontrol('lake.silver.trafik_deneme');

-- Örnek 2: ikinci çekim INSERT ile eklenir
INSERT INTO lake.silver.trafik_deneme
SELECT * FROM trafik_api
WHERE _cekim_zamani = TIMESTAMP '2024-02-03 01:10';

FROM yukleme_kontrol('lake.silver.trafik_deneme');

-- Örnek 3: aynı iş MERGE ile. Tablo ilk çekimle yeniden kurulur; ikinci çekim MERGE ile gelir.
DROP TABLE lake.silver.trafik_deneme;
CREATE TABLE lake.silver.trafik_deneme AS
SELECT * FROM trafik_api
WHERE _cekim_zamani = TIMESTAMP '2024-02-02 01:10';

MERGE INTO lake.silver.trafik_deneme AS h
USING (SELECT * FROM trafik_api
       WHERE _cekim_zamani = TIMESTAMP '2024-02-03 01:10') AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;

FROM yukleme_kontrol('lake.silver.trafik_deneme');

-- Örnek 4: aynı MERGE ikinci kez
MERGE INTO lake.silver.trafik_deneme AS h
USING (SELECT * FROM trafik_api
       WHERE _cekim_zamani = TIMESTAMP '2024-02-03 01:10') AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;

FROM yukleme_kontrol('lake.silver.trafik_deneme');

-- Örnek 5: kaynağı tekilleştirmek. Her ölçüm tek satır kalır; en son çekim kazanır.
SELECT count(*) AS kayit,
       count(DISTINCT (DATE_TIME, GEOHASH)) AS olcum
FROM trafik_api;

SELECT _kaynak_dosya, count(*) AS kalan
FROM (SELECT * FROM trafik_api
      QUALIFY row_number() OVER (PARTITION BY DATE_TIME, GEOHASH
                                 ORDER BY _cekim_zamani DESC) = 1)
GROUP BY ALL
ORDER BY _kaynak_dosya;
