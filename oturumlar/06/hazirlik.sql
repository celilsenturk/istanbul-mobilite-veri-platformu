.pager off
-- Oturum 6 | Hazırlık
-- Bu dosyayı oturumlar/06/hazirlik.sh çalıştırır; DuckDB'de elle çalıştırılmaz.
-- Bugün Spark, trafik bronze tablosunun 12 ayını ve köprü hücreleri tablosunu okur. Tablolar doğruysa dosya hiçbir
-- şeyi değiştirmez ve birkaç saniyede biter. Eksik ayları dosyalardan ekler; bu durumda bir iki dakika sürer.

-- 1. Trafik bronze tablosu: yoksa ay partition'ıyla ve Ocak dosyasıyla kurulur
CREATE TABLE IF NOT EXISTS lake.bronze.trafik
PARTITIONED BY (month(DATE_TIME)) AS
SELECT * EXCLUDE (filename),
       parse_filename(filename) AS _kaynak_dosya,
       now() AS _yukleme_zamani
FROM read_csv('veri/trafik_2024_01.csv.gz', filename = true);

-- 2. Tabloda 12 aylık dosyanın dışından gelen satır kalmaz (denemelerde eklenen satırlar)
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya IS NULL
   OR _kaynak_dosya NOT IN ('trafik_2024_01.csv.gz', 'trafik_2024_02.csv.gz', 'trafik_2024_03.csv.gz',
                            'trafik_2024_04.csv.gz', 'trafik_2024_05.csv.gz', 'trafik_2024_06.csv.gz',
                            'trafik_2024_07.csv.gz', 'trafik_2024_08.csv.gz', 'trafik_2024_09.csv.gz',
                            'trafik_2024_10.csv.gz', 'trafik_2024_11.csv.gz', 'trafik_2024_12.csv.gz');

-- 3. trafik_2024_01.csv.gz tabloda tam bir kez bulunur: 957.453 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz') <> 957453;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_01.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz');
COMMIT;

-- 4. trafik_2024_02.csv.gz tabloda tam bir kez bulunur: 1.597.848 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_02.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_02.csv.gz') <> 1597848;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_02.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_02.csv.gz');
COMMIT;

-- 5. trafik_2024_03.csv.gz tabloda tam bir kez bulunur: 1.745.209 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_03.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_03.csv.gz') <> 1745209;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_03.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_03.csv.gz');
COMMIT;

-- 6. trafik_2024_04.csv.gz tabloda tam bir kez bulunur: 1.613.448 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_04.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_04.csv.gz') <> 1613448;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_04.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_04.csv.gz');
COMMIT;

-- 7. trafik_2024_05.csv.gz tabloda tam bir kez bulunur: 1.659.879 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_05.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_05.csv.gz') <> 1659879;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_05.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_05.csv.gz');
COMMIT;

-- 8. trafik_2024_06.csv.gz tabloda tam bir kez bulunur: 1.546.301 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_06.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_06.csv.gz') <> 1546301;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_06.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_06.csv.gz');
COMMIT;

-- 9. trafik_2024_07.csv.gz tabloda tam bir kez bulunur: 1.777.494 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_07.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_07.csv.gz') <> 1777494;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_07.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_07.csv.gz');
COMMIT;

-- 10. trafik_2024_08.csv.gz tabloda tam bir kez bulunur: 1.720.457 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_08.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_08.csv.gz') <> 1720457;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_08.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_08.csv.gz');
COMMIT;

-- 11. trafik_2024_09.csv.gz tabloda tam bir kez bulunur: 1.716.507 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_09.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_09.csv.gz') <> 1716507;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_09.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_09.csv.gz');
COMMIT;

-- 12. trafik_2024_10.csv.gz tabloda tam bir kez bulunur: 1.769.643 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_10.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_10.csv.gz') <> 1769643;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_10.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_10.csv.gz');
COMMIT;

-- 13. trafik_2024_11.csv.gz tabloda tam bir kez bulunur: 1.710.138 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_11.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_11.csv.gz') <> 1710138;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_11.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_11.csv.gz');
COMMIT;

-- 14. trafik_2024_12.csv.gz tabloda tam bir kez bulunur: 1.266.396 satır
BEGIN TRANSACTION;
DELETE FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_12.csv.gz'
  AND (SELECT count(*) FROM lake.bronze.trafik
       WHERE _kaynak_dosya = 'trafik_2024_12.csv.gz') <> 1266396;
INSERT INTO lake.bronze.trafik
SELECT * EXCLUDE (filename), parse_filename(filename), now()
FROM read_csv('veri/trafik_2024_12.csv.gz', filename = true)
WHERE NOT EXISTS (SELECT 1 FROM lake.bronze.trafik
                  WHERE _kaynak_dosya = 'trafik_2024_12.csv.gz');
COMMIT;

-- 15. Köprü hücreleri: her köprünün orta noktasına 1 km'den yakın trafik hücreleri (26 satır)
CREATE TABLE IF NOT EXISTS lake.silver.kopru_hucre AS
SELECT * FROM read_csv('oturumlar/06/kopru_hucre.csv');
BEGIN TRANSACTION;
DELETE FROM lake.silver.kopru_hucre
WHERE (SELECT count(*) FROM lake.silver.kopru_hucre) <> 26;
INSERT INTO lake.silver.kopru_hucre
SELECT * FROM read_csv('oturumlar/06/kopru_hucre.csv')
WHERE NOT EXISTS (SELECT 1 FROM lake.silver.kopru_hucre);
COMMIT;

-- 16. Sonuç: tek satır
SELECT CASE
         WHEN (SELECT count(*) FROM lake.bronze.trafik) = 19080773
          AND (SELECT count(DISTINCT _kaynak_dosya) FROM lake.bronze.trafik) = 12
          AND (SELECT count(*) FROM lake.silver.kopru_hucre) = 26
         THEN 'TAMAM'
         ELSE 'EKSİK'
       END AS durum;
