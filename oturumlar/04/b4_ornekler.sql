.pager off
-- Oturum 4 | Blok 4 örnekleri: CDC olayları ve şema evrimi
-- DuckDB'de çalışır: .read oturumlar/04/b4_ornekler.sql
-- veri/cdc/hat_olaylari.json dosyası hat listesinin Şubat 2024'teki değişiklik olaylarıdır. Her satır bir olaydır.
-- 6. örnek deneme tablosuyla çalışır: lake.silver.hat_deneme.

-- Örnek 1: olay dosyasının kolonları ve olay türleri. before değişiklikten önceki satır, after sonraki satır;
-- op olayın türü: c ekleme, u güncelleme, d silme.
DESCRIBE SELECT * FROM read_json('veri/cdc/hat_olaylari.json');

SELECT op, count(*) AS olay
FROM read_json('veri/cdc/hat_olaylari.json')
GROUP BY ALL
ORDER BY op;

-- Örnek 2: 500T'nin olayları. sira olayın dosyadaki yeri, lsn veritabanındaki sırası.
SELECT sira, lsn, op, before.guzergah AS onceki, after.guzergah AS sonraki
FROM (SELECT row_number() OVER () AS sira, *
      FROM read_json('veri/cdc/hat_olaylari.json'))
WHERE coalesce(after.hat, before.hat) = '500T'
ORDER BY sira;

-- Örnek 3: dosyada iki kez bulunan olay
SELECT lsn, op, before.hat AS hat, count(*) AS kez
FROM read_json('veri/cdc/hat_olaylari.json')
GROUP BY ALL
HAVING count(*) > 1;

-- Örnek 4: olay görünümü. Silme olayında after boştur; hat kodu before alanından gelir.
CREATE OR REPLACE VIEW hat_olay AS
SELECT lsn, op,
       coalesce(after.hat, before.hat) AS hat,
       after.guzergah AS guzergah,
       after.acilis_tarihi AS acilis_tarihi
FROM read_json('veri/cdc/hat_olaylari.json');

SELECT lsn, op, hat, guzergah
FROM hat_olay
WHERE hat IN ('500T', '500TK', '131C')
ORDER BY hat, lsn;

-- Örnek 5: hat başına son olay. Her hat için lsn'i en büyük olay kalır.
SELECT op, count(*) AS hat
FROM (SELECT * FROM hat_olay
      QUALIFY row_number() OVER (PARTITION BY hat ORDER BY lsn DESC) = 1)
GROUP BY ALL
ORDER BY op;

-- Örnek 6: şema evrimi. Deneme tablosuna yeni kolon eklenir; eski satırda değer boş kalır.
DROP TABLE IF EXISTS lake.silver.hat_deneme;
CREATE TABLE lake.silver.hat_deneme AS
SELECT * FROM (VALUES ('500T', 'TUZLA-TOPKAPI', 0::BIGINT)) AS t(hat, guzergah, _lsn);

ALTER TABLE lake.silver.hat_deneme ADD COLUMN acilis_tarihi DATE;

INSERT INTO lake.silver.hat_deneme
SELECT hat, guzergah, lsn, acilis_tarihi
FROM hat_olay
WHERE hat = '131C';

SELECT * FROM lake.silver.hat_deneme ORDER BY hat;

SELECT sequence_number, operation
FROM iceberg_snapshots('lake.silver.hat_deneme')
ORDER BY sequence_number;
