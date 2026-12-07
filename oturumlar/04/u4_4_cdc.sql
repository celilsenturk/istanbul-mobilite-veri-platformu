.pager off
-- Oturum 4 | Uygulama 4: CDC olaylarını hat tablosuna uygulamak
-- 1. ① numaralı yorumun altına olayları hat başına tek satıra indiren sorguyu yazın. Kalıp Blok 4 örneklerinin 5. örneğinde.
-- 2. ② numaralı yorumun altına MERGE'ün üç WHEN satırını yazın.
-- 3. Dosyayı kaydedin (Ctrl+S) ve DuckDB'de iki kez çalıştırın: .read oturumlar/04/u4_4_cdc.sql
-- Sonuç hat tablosunun satır sayısını, açılış tarihi olan hatları, 500T'nin güzergahını ve Şubat listesiyle farkı
-- gösterir. İkinci çalıştırmanın satırını sohbete yazın.
-- Tablo bozulursa DuckDB'de DROP TABLE lake.silver.hat; yazın ve dosyayı yeniden çalıştırın.

-- Adım 1: hat tablosu. Yoksa Ocak sonundaki listeyle kurulur: her hat bir satır. _lsn satıra uygulanan son olayın
-- sıra numarasıdır; ilk yüklemede 0.
CREATE TABLE IF NOT EXISTS lake.silver.hat AS
SELECT DISTINCT line_name AS hat,
       trim(replace(line, '"', '')) AS guzergah,
       0::BIGINT AS _lsn
FROM lake.silver.toplu_ulasim
WHERE transition_date < DATE '2024-02-01';

-- Adım 2: şema evrimi. Şubat olayları yeni bir alan taşır: acilis_tarihi. Kolon tabloda yoksa eklenir.
ALTER TABLE lake.silver.hat ADD COLUMN IF NOT EXISTS acilis_tarihi DATE;

-- Adım 3: olay görünümü (Blok 4 örneklerindeki görünüm)
CREATE OR REPLACE VIEW hat_olay AS
SELECT lsn, op,
       coalesce(after.hat, before.hat) AS hat,
       after.guzergah AS guzergah,
       after.acilis_tarihi AS acilis_tarihi
FROM read_json('veri/cdc/hat_olaylari.json');

-- Adım 4: hat başına son olay
CREATE OR REPLACE VIEW hat_son_olay AS
-- ① Her hat için son olayı bırakan sorguyu yazın.
--   hat_olay görünümünden lsn'i en büyük olay: SELECT * FROM ... QUALIFY row_number() OVER (PARTITION BY ... ORDER BY ...) = 1

;

SELECT op, count(*) AS hat
FROM hat_son_olay
GROUP BY ALL
ORDER BY op;

-- Adım 5: olayların tabloya uygulanması
MERGE INTO lake.silver.hat AS h
USING hat_son_olay AS o
ON h.hat = o.hat
-- ② Üç WHEN satırını yazın.
--   - Eşleşen hattın son olayı silmeyse (o.op = 'd') satır silinir: THEN DELETE
--   - Eşleşen hattın son olayı tablodaki satırdan yeniyse (o.lsn > h._lsn) guzergah, acilis_tarihi ve _lsn güncellenir:
--     THEN UPDATE SET guzergah = o.guzergah, ...
--   - Tabloda olmayan hattın son olayı silme değilse satır eklenir:
--     THEN INSERT (hat, guzergah, _lsn, acilis_tarihi) VALUES (...)

;

-- Adım 6: kontrol. fark, tablodaki hat kodlarıyla Şubat'ta yolculuk taşıyan hat kodları arasındaki farktır: yalnızca
-- birinde bulunan kod sayısı.
SELECT count(*) AS satir,
       count(acilis_tarihi) AS acilis_tarihli,
       (SELECT guzergah FROM lake.silver.hat WHERE hat = '500T') AS guzergah_500t,
       (SELECT count(*) FROM iceberg_snapshots('lake.silver.hat')) AS snapshot,
       (SELECT count(*) FROM (
            (SELECT hat FROM lake.silver.hat
             EXCEPT
             SELECT line_name FROM lake.silver.toplu_ulasim
             WHERE transition_date >= DATE '2024-02-01')
            UNION ALL
            (SELECT line_name FROM lake.silver.toplu_ulasim
             WHERE transition_date >= DATE '2024-02-01'
             EXCEPT
             SELECT hat FROM lake.silver.hat))) AS fark
FROM lake.silver.hat;

-- İleri görev: mantıksal silme. Silinen hat tablodan çıkmaz, silindi kolonu true olur. /* ve */ satırlarını silin,
-- ③ numaralı yorumun altına MERGE'ü yazın. Silme satırı da yalnızca daha yeni bir olayla güncellenir.
/*
DROP TABLE IF EXISTS lake.silver.hat_mantiksal;
CREATE TABLE lake.silver.hat_mantiksal AS
SELECT DISTINCT line_name AS hat,
       trim(replace(line, '"', '')) AS guzergah,
       0::BIGINT AS _lsn,
       NULL::DATE AS acilis_tarihi,
       false AS silindi
FROM lake.silver.toplu_ulasim
WHERE transition_date < DATE '2024-02-01';

-- ③ MERGE ifadesini yazın.
--   Kaynak hat_son_olay görünümü, hedef lake.silver.hat_mantiksal tablosu.


SELECT count(*) AS satir, count(*) FILTER (WHERE silindi) AS silinen
FROM lake.silver.hat_mantiksal;
*/
