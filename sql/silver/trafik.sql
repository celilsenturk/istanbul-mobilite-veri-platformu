.pager off
-- Oturum 4 ödevi | Trafik silver tablosu: Ocak'ın backfill'i ve API'nin iki günü
-- Çalıştırma: DuckDB'de .read sql/silver/trafik.sql
-- Dosya kendi başına çalışır: kullandığı görünümü ve tabloyu kendisi tanımlar.
-- Dosya ikinci kez çalıştığında tablo değişmez: satır sayısı, araç toplamı ve snapshot sayısı aynı kalır.
-- Dosya lake.silver.trafik tablosunu silmez; tablo yoksa kurar.
-- Ödevin adımları ödev belgesinde ve oturumlar/04/OKU-BENI.md dosyasının "Ödev" bölümündedir.

-- Adım 1: API yanıtlarının tipli görünümü. veri/api/trafik_1_subat ve veri/api/trafik_2_subat klasörlerinin
-- bütün dosyalarını okur.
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
      FROM read_json('veri/api/trafik_*_subat/*.json', filename = true));


-- Adım 2: silver trafik tablosu. Yoksa kurulur.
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


-- Adım 3: Ocak'ın backfill'i. lake.bronze.trafik tablosunun Ocak satırları MERGE ile gelir.
MERGE INTO lake.silver.trafik AS h
USING (SELECT * EXCLUDE (_yukleme_zamani),
              _yukleme_zamani::TIMESTAMP AS _cekim_zamani
       FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz'
       QUALIFY row_number() OVER (PARTITION BY DATE_TIME, GEOHASH
                                  ORDER BY _yukleme_zamani DESC) = 1) AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;


-- Adım 4: API kayıtları MERGE ile gelir.
MERGE INTO lake.silver.trafik AS h
USING (SELECT * FROM trafik_api
       QUALIFY row_number() OVER (PARTITION BY DATE_TIME, GEOHASH
                                  ORDER BY _cekim_zamani DESC) = 1) AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;


-- Adım 5: kontrol. Güne göre satır ve araç sayısı.
SELECT CASE
         WHEN DATE_TIME < TIMESTAMP '2024-02-01' THEN 'Ocak'
         ELSE day(DATE_TIME) || ' Şubat'
       END AS donem,
       count(*) AS satir,
       sum(NUMBER_OF_VEHICLES) AS arac
FROM lake.silver.trafik
GROUP BY ALL
ORDER BY min(DATE_TIME);

SELECT count(*) AS snapshot
FROM iceberg_snapshots('lake.silver.trafik');


-- İleri görev: 2 Şubat'ın ilk çekiminde iki sayfada birden duran kayıtlar
SELECT DATE_TIME, GEOHASH, _cekim_zamani, count(*) AS adet
FROM trafik_api
GROUP BY ALL
HAVING count(*) > 1
ORDER BY DATE_TIME, GEOHASH;

SELECT _kaynak_dosya, count(*) AS kayit
FROM trafik_api
WHERE (DATE_TIME, GEOHASH, _cekim_zamani) IN (
    SELECT DATE_TIME, GEOHASH, _cekim_zamani
    FROM trafik_api
    GROUP BY ALL
    HAVING count(*) > 1)
GROUP BY ALL
ORDER BY _kaynak_dosya;
