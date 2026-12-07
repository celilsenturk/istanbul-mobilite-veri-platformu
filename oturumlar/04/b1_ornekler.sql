.pager off
-- Oturum 4 | Blok 1 örnekleri: dosyadan yükleme ve tekrar çalıştırma
-- DuckDB'de çalışır: .read oturumlar/04/b1_ornekler.sql
-- Örnekler trafik bronze tablosunun bir kopyasıyla çalışır: lake.bronze.trafik_deneme. Asıl tabloya dokunulmaz.

-- Örnek 1: trafik bronze tablosunda hangi dosyadan kaç satır var?
SELECT _kaynak_dosya, count(*) AS satir
FROM lake.bronze.trafik
GROUP BY ALL
ORDER BY _kaynak_dosya;

-- Örnek 2: deneme kopyası; Ocak dosyası bir kez daha INSERT edilir
DROP TABLE IF EXISTS lake.bronze.trafik_deneme;
CREATE TABLE lake.bronze.trafik_deneme AS
SELECT * FROM lake.bronze.trafik
WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz';

INSERT INTO lake.bronze.trafik_deneme
SELECT * EXCLUDE (filename),
       parse_filename(filename) AS _kaynak_dosya,
       now() AS _yukleme_zamani
FROM read_csv('veri/trafik_2024_01.csv.gz', filename = true);

SELECT _kaynak_dosya, count(*) AS satir,
       count(DISTINCT _yukleme_zamani) AS yukleme,
       sum(NUMBER_OF_VEHICLES) AS arac
FROM lake.bronze.trafik_deneme
GROUP BY ALL;

-- Örnek 3: transaction ve ROLLBACK. BEGIN ile açılan işlemdeki DELETE yalnızca bu oturumda görünür;
-- ROLLBACK işlemi geri alır.
BEGIN;
DELETE FROM lake.bronze.trafik_deneme
WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz';
SELECT count(*) AS islem_icinde FROM lake.bronze.trafik_deneme;
ROLLBACK;
SELECT count(*) AS rollback_sonrasi FROM lake.bronze.trafik_deneme;

-- Örnek 4: sil ve yükle. Dosyanın eski satırları silinir, dosya yeniden yüklenir; ikisi tek işlemde.
BEGIN;
DELETE FROM lake.bronze.trafik_deneme
WHERE _kaynak_dosya = 'trafik_2024_01.csv.gz';
INSERT INTO lake.bronze.trafik_deneme
SELECT * EXCLUDE (filename),
       parse_filename(filename) AS _kaynak_dosya,
       now() AS _yukleme_zamani
FROM read_csv('veri/trafik_2024_01.csv.gz', filename = true);
COMMIT;

SELECT _kaynak_dosya, count(*) AS satir, count(DISTINCT _yukleme_zamani) AS yukleme
FROM lake.bronze.trafik_deneme
GROUP BY ALL;

-- Örnek 5: tablonun snapshot'ları. Her INSERT ve DELETE yeni bir snapshot yazar.
SELECT sequence_number, operation
FROM iceberg_snapshots('lake.bronze.trafik_deneme')
ORDER BY sequence_number;
